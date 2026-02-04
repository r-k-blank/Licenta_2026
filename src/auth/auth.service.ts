import { ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { AuthDto } from './dto/auth.dto';
import { SigninDto } from './dto/signin.dto';
import * as argon from 'argon2';
import { PrismaClientKnownRequestError } from '@prisma/client/runtime/library';
import { JwtService } from '@nestjs/jwt';    
import { ConfigService } from '@nestjs/config';

@Injectable()
export class AuthService {
  constructor(
    private prisma: PrismaService,
    private jwt: JwtService,        // 👈 Injectăm JWT
    private config: ConfigService,  // 👈 Injectăm Config (pt .env)
  ) {}

  async signup(dto: AuthDto) {
    const hash = await argon.hash(dto.password);
    try {
      const user = await this.prisma.user.create({
        data: {
          email: dto.email,
          password: hash,
          username: dto.username,
        },
      });
      // Returnăm token direct la înregistrare
      return this.signToken(user.id, user.email);
    } catch (error) {
      if (error instanceof PrismaClientKnownRequestError) {
        if (error.code === 'P2002') {
          throw new ForbiddenException('Email already taken');
        }
      }
      throw error;
    }
  }

  async signin(dto: SigninDto) {
    console.log(`🔐 [Auth] Signin attempt for: ${dto.email}`);
    
    // 1. Căutăm userul după email
    const user = await this.prisma.user.findUnique({
      where: {
        email: dto.email,
      },
    });

    // Dacă nu există userul -> Eroare
    if (!user) {
      console.log(`❌ [Auth] User not found: ${dto.email}`);
      throw new ForbiddenException('Credentials incorrect');
    }
    
    console.log(`✅ [Auth] User found: ${user.email}, checking password...`);
    console.log(`🔑 [Auth] Password hash starts with: ${user.password.substring(0, 20)}...`);

    // 2. Verificăm parola (Hash vs Text)
    const pwMatches = await argon.verify(user.password, dto.password);

    // Dacă parola e greșită -> Eroare
    if (!pwMatches) {
      console.log(`❌ [Auth] Password mismatch for: ${dto.email}`);
      throw new ForbiddenException('Credentials incorrect');
    }

    console.log(`✅ [Auth] Login successful for: ${dto.email}`);
    // 3. Totul e ok -> Generăm Token
    return this.signToken(user.id, user.email);
  }

  // Funcție ajutătoare care creează access_token și refresh_token
  async signToken(userId: string, email: string): Promise<{ access_token: string; refresh_token: string }> {
    const payload = {
      sub: userId,
      email: email,
    };
    
    const secret = this.config.get('JWT_SECRET');
    const refreshSecret = this.config.get('JWT_REFRESH_SECRET') || secret + '_refresh';

    // Access token - expiră în 1 oră
    const accessToken = await this.jwt.signAsync(payload, {
      expiresIn: '1h',
      secret: secret,
    });

    // Refresh token - expiră în 7 zile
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

  // Refresh token - generează un nou access_token folosind refresh_token
  async refreshTokens(refreshToken: string): Promise<{ access_token: string; refresh_token: string }> {
    try {
      const secret = this.config.get('JWT_SECRET');
      const refreshSecret = this.config.get('JWT_REFRESH_SECRET') || secret + '_refresh';

      // Verificăm refresh token-ul
      const payload = await this.jwt.verifyAsync(refreshToken, {
        secret: refreshSecret,
      });

      // Verificăm că e un refresh token valid
      if (payload.type !== 'refresh') {
        throw new UnauthorizedException('Invalid token type');
      }

      // Căutăm userul
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });

      if (!user) {
        throw new UnauthorizedException('User not found');
      }

      // Generăm token-uri noi
      return this.signToken(user.id, user.email);
    } catch (error) {
      throw new UnauthorizedException('Invalid or expired refresh token');
    }
  }
}