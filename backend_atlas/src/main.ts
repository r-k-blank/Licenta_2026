import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { ValidationPipe } from '@nestjs/common';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  
  // Activăm CORS pentru a permite request-uri de la aplicația Flutter
  app.enableCors({
    origin: true, // Permite toate originile (pentru dezvoltare)
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    credentials: true,
  });

  app.useGlobalPipes(new ValidationPipe({
    whitelist: true, 
  }));
  
  console.log('🚀 [Backend ATLAS] Server starting on http://0.0.0.0:3000');
  await app.listen(3000, '0.0.0.0');
}
bootstrap();