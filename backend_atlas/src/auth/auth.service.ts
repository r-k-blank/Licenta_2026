import { ForbiddenException, Injectable, UnauthorizedException, BadRequestException, ConflictException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { AuthDto } from './dto/auth.dto';
import { SigninDto } from './dto/signin.dto';
import * as argon from 'argon2';
import { PrismaClientKnownRequestError } from '@prisma/client/runtime/library';
import { JwtService } from '@nestjs/jwt';    
import { ConfigService } from '@nestjs/config';
import { EmailService } from '../email/email.service';
import { v4 as uuidv4 } from 'uuid';

@Injectable()
export class AuthService {
  constructor(
    private prisma: PrismaService,
    private jwt: JwtService,
    private config: ConfigService,
    private emailService: EmailService,
  ) {}

  // ===== SIGNUP =====
  async signup(dto: AuthDto) {
    // Check if username is already taken
    const existingUsername = await this.prisma.user.findUnique({
      where: { username: dto.username },
    });

    if (existingUsername) {
      throw new ConflictException('Username already taken');
    }

    const hash = await argon.hash(dto.password);
    const verificationToken = uuidv4();
    const verificationTokenExpiry = new Date(Date.now() + 24 * 60 * 60 * 1000); // 24 hours

    try {
      const user = await this.prisma.user.create({
        data: {
          email: dto.email,
          password: hash,
          username: dto.username,
          emailVerified: false,
          verificationToken,
          verificationTokenExpiry,
        },
      });

      // Send verification email (non-blocking)
      this.emailService.sendVerificationEmail(dto.email, verificationToken, dto.username);

      // Return token - user can still use app but with limited features
      return {
        ...(await this.signToken(user.id, user.email)),
        emailVerified: false,
        message: 'Account created. Please verify your email.',
      };
    } catch (error) {
      if (error instanceof PrismaClientKnownRequestError) {
        if (error.code === 'P2002') {
          const target = (error.meta?.target as string[]) || [];
          if (target.includes('email')) {
            throw new ForbiddenException('Email already taken');
          }
          if (target.includes('username')) {
            throw new ConflictException('Username already taken');
          }
        }
      }
      throw error;
    }
  }

  // ===== VERIFY EMAIL =====
  async verifyEmail(token: string) {
    const user = await this.prisma.user.findFirst({
      where: {
        verificationToken: token,
        verificationTokenExpiry: { gt: new Date() },
      },
    });

    if (!user) {
      throw new BadRequestException('Invalid or expired verification token');
    }

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        emailVerified: true,
        verificationToken: null,
        verificationTokenExpiry: null,
      },
    });

    return { message: 'Email verified successfully' };
  }

  // ===== RESEND VERIFICATION EMAIL =====
  async resendVerificationEmail(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
    });

    if (!user) {
      throw new BadRequestException('User not found');
    }

    if (user.emailVerified) {
      throw new BadRequestException('Email already verified');
    }

    const verificationToken = uuidv4();
    const verificationTokenExpiry = new Date(Date.now() + 24 * 60 * 60 * 1000);

    await this.prisma.user.update({
      where: { id: userId },
      data: {
        verificationToken,
        verificationTokenExpiry,
      },
    });

    // Try to send email, but don't fail if SMTP is not configured
    try {
      await this.emailService.sendVerificationEmail(
        user.email,
        verificationToken,
        user.username || user.email.split('@')[0],
      );
    } catch (e) {
      console.log(`⚠️ [Auth] Email not sent (SMTP not configured): ${e.message}`);
      console.log(`🔑 [Auth] Verification token for ${user.email}: ${verificationToken}`);
    }

    return { message: 'Verification email sent' };
  }

  // ===== FORGOT PASSWORD =====
  async forgotPassword(email: string) {
    const user = await this.prisma.user.findUnique({
      where: { email },
    });

    // Always return success to prevent email enumeration
    if (!user) {
      return { message: 'If an account exists with this email, a reset link has been sent.' };
    }

    const resetToken = uuidv4();
    const resetTokenExpiry = new Date(Date.now() + 60 * 60 * 1000); // 1 hour

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        passwordResetToken: resetToken,
        passwordResetTokenExpiry: resetTokenExpiry,
      },
    });

    // Try to send email, but don't fail if SMTP is not configured
    try {
      await this.emailService.sendPasswordResetEmail(
        user.email,
        resetToken,
        user.username || user.email.split('@')[0],
      );
    } catch (e) {
      console.log(`⚠️ [Auth] Email not sent (SMTP not configured): ${e.message}`);
      // In development, log the reset token for manual testing
      console.log(`🔑 [Auth] Reset token for ${email}: ${resetToken}`);
    }

    return { message: 'If an account exists with this email, a reset link has been sent.' };
  }

  // ===== RESET PASSWORD =====
  async resetPassword(token: string, newPassword: string) {
    const user = await this.prisma.user.findFirst({
      where: {
        passwordResetToken: token,
        passwordResetTokenExpiry: { gt: new Date() },
      },
    });

    if (!user) {
      throw new BadRequestException('Invalid or expired reset token');
    }

    if (newPassword.length < 6) {
      throw new BadRequestException('Password must be at least 6 characters long');
    }

    const hash = await argon.hash(newPassword);

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        password: hash,
        passwordResetToken: null,
        passwordResetTokenExpiry: null,
      },
    });

    return { message: 'Password reset successfully' };
  }

  // ===== CHANGE PASSWORD =====
  async changePassword(userId: string, currentPassword: string, newPassword: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
    });

    if (!user) {
      throw new BadRequestException('User not found');
    }

    // Verify current password
    const pwMatches = await argon.verify(user.password, currentPassword);
    if (!pwMatches) {
      throw new ForbiddenException('Current password is incorrect');
    }

    if (newPassword.length < 6) {
      throw new BadRequestException('New password must be at least 6 characters long');
    }

    // Check if new password is same as current
    const samePassword = await argon.verify(user.password, newPassword);
    if (samePassword) {
      throw new BadRequestException('New password must be different from current password');
    }

    const hash = await argon.hash(newPassword);

    await this.prisma.user.update({
      where: { id: userId },
      data: { password: hash },
    });

    return { message: 'Password changed successfully' };
  }

  // ===== CHECK USERNAME AVAILABILITY =====
  async checkUsernameAvailability(username: string) {
    const existingUser = await this.prisma.user.findUnique({
      where: { username },
    });

    return { available: !existingUser };
  }

  async signin(dto: SigninDto) {
    console.log(`🔐 [Auth] Signin attempt for: ${dto.email}`);
    
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email },
    });

    if (!user) {
      console.log(`❌ [Auth] User not found: ${dto.email}`);
      throw new ForbiddenException('Credentials incorrect');
    }
    
    console.log(`✅ [Auth] User found: ${user.email}, checking password...`);

    const pwMatches = await argon.verify(user.password, dto.password);

    if (!pwMatches) {
      console.log(`❌ [Auth] Password mismatch for: ${dto.email}`);
      throw new ForbiddenException('Credentials incorrect');
    }

    console.log(`✅ [Auth] Login successful for: ${user.email}`);
    return {
      ...(await this.signToken(user.id, user.email)),
      emailVerified: user.emailVerified,
    };
  }

  async signToken(userId: string, email: string): Promise<{ access_token: string; refresh_token: string }> {
    const payload = {
      sub: userId,
      email: email,
    };
    
    const secret = this.config.get('JWT_SECRET');
    const refreshSecret = this.config.get('JWT_REFRESH_SECRET') || secret + '_refresh';

    const accessToken = await this.jwt.signAsync(payload, {
      expiresIn: '1h',
      secret: secret,
    });

    const refreshToken = await this.jwt.signAsync(
      { sub: userId, type: 'refresh' },
      {
        expiresIn: '7d',
        secret: refreshSecret,
      },
    );

    return {
      access_token: accessToken,
      refresh_token: refreshToken,
    };
  }

  async refreshTokens(refreshToken: string): Promise<{ access_token: string; refresh_token: string }> {
    try {
      const secret = this.config.get('JWT_SECRET');
      const refreshSecret = this.config.get('JWT_REFRESH_SECRET') || secret + '_refresh';

      const payload = await this.jwt.verifyAsync(refreshToken, {
        secret: refreshSecret,
      });

      if (payload.type !== 'refresh') {
        throw new UnauthorizedException('Invalid token type');
      }

      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });

      if (!user) {
        throw new UnauthorizedException('User not found');
      }

      return this.signToken(user.id, user.email);
    } catch (error) {
      throw new UnauthorizedException('Invalid or expired refresh token');
    }
  }
}