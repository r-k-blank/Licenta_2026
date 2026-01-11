import { Module } from '@nestjs/common';
import { AuthModule } from './auth/auth.module';
import { PrismaModule } from './prisma/prisma.module';
import { ConfigModule } from '@nestjs/config';
import { UserModule } from './user/user.module';
import { PostModule } from './post/post.module';
import { UploadModule } from './upload/upload.module';
import { PlacesModule } from './places/places.module';
import { TripModule } from './trip/trip.module';
import { NotificationModule } from './notification/notification.module';

@Module({
  imports: [
    // 1. Configurare pentru a citi .env (ne trebuie pentru JWT secret mai tarziu)
    ConfigModule.forRoot({
      isGlobal: true,
    }),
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
  ],
})
export class AppModule {}