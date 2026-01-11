import { ForbiddenException, Injectable } from '@nestjs/common';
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
    // 1. Căutăm userul după email
    const user = await this.prisma.user.findUnique({
      where: {
        email: dto.email,
      },
    });

    // Dacă nu există userul -> Eroare
    if (!user) throw new ForbiddenException('Credentials incorrect');

    // 2. Verificăm parola (Hash vs Text)
    const pwMatches = await argon.verify(user.password, dto.password);

    // Dacă parola e greșită -> Eroare
    if (!pwMatches) throw new ForbiddenException('Credentials incorrect');

    // 3. Totul e ok -> Generăm Token
    return this.signToken(user.id, user.email);
  }

  // Funcție ajutătoare care creează token-ul
  async signToken(userId: string, email: string): Promise<{ access_token: string }> {
    const payload = {
      sub: userId,
      email: email,
    };
    
    const secret = this.config.get('JWT_SECRET');

    const token = await this.jwt.signAsync(payload, {
      expiresIn: '15m', // Expiră în 15 minute
      secret: secret,
    });

    return {
      access_token: token,
    };
  }
}