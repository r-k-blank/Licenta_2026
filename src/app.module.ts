import { Module } from '@nestjs/common';
import { AuthModule } from './auth/auth.module';
import { PrismaModule } from './prisma/prisma.module';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { UserModule } from './user/user.module';
import { PostModule } from './post/post.module';
import { UploadModule } from './upload/upload.module';
import { PlacesModule } from './places/places.module';
import { TripModule } from './trip/trip.module';
import { NotificationModule } from './notification/notification.module';
import { CommentModule } from './comment/comment.module';
import { ChatModule } from './chat/chat.module';
import { AiModule } from './ai/ai.module';
import { EmailModule } from './email/email.module';
import { CacheModule } from '@nestjs/cache-manager';
import { redisStore } from 'cache-manager-redis-store';

@Module({
  imports: [
    // 1. Configurare pentru a citi .env (ne trebuie pentru JWT secret mai tarziu)
    ConfigModule.forRoot({
      isGlobal: true,
    }),
    // Configurare Redis Cache
    CacheModule.registerAsync({
      isGlobal: true,
      imports: [ConfigModule],
      useFactory: async (configService: ConfigService) => ({
        store: await redisStore({
          socket: {
            host: configService.get('REDIS_HOST') || 'localhost',
            port: 6379,
          },
          ttl: 60 * 60, // 1 oră default TTL
        }),
      }),
      inject: [ConfigService],
    }),
    // 2. Modulul bazei de date
    // 2. Modulul bazei de date
    PrismaModule,
    // 3. Modulul de autentificare
    AuthModule,
    UserModule,
    PostModule,
    UploadModule,
    PlacesModule,
    TripModule,
    NotificationModule,
    CommentModule,
    ChatModule,
    AiModule,
    EmailModule,
  ],
})
export class AppModule {}