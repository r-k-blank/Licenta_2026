import { Injectable } from '@nestjs/common';
import { S3Client, PutObjectCommand } from '@aws-sdk/client-s3';
import { ConfigService } from '@nestjs/config';
import { v4 as uuidv4 } from 'uuid'; // Pentru nume unice de fișiere

@Injectable()
export class UploadService {
  private s3Client: S3Client;
  private bucketName = 'atlas-photos';

  constructor(private config: ConfigService) {
    // Configurăm clientul să vorbească cu MinIO local
    this.s3Client = new S3Client({
      region: 'us-east-1', // Nu contează la MinIO, dar e obligatoriu
      endpoint: 'http://127.0.0.1:9000', // Adresa containerului MinIO (API port)
      forcePathStyle: true, // Critic pentru MinIO
      credentials: {
        accessKeyId: 'minioadmin',     // Ce e în docker-compose
        secretAccessKey: 'minioadmin', // Ce e în docker-compose
      },
    });
  }

  async uploadFile(file: Express.Multer.File) {
    // 1. Generăm un nume unic (ex: a23-bf1.jpg) ca să nu suprascriem poze
    const fileName = `${uuidv4()}-${file.originalname}`;

    // 2. Trimitem la MinIO
    await this.s3Client.send(
      new PutObjectCommand({
        Bucket: this.bucketName,
        Key: fileName,
        Body: file.buffer,
        ContentType: file.mimetype,
        // ACL: 'public-read', // Nu e nevoie dacă bucket-ul e public din consolă
      }),
    );

    // 3. Returnăm URL-ul complet unde poate fi găsită poza
    // Folosim IP-ul real pentru ca telefonul să poată accesa imaginile
    const minioHost = this.config.get('MINIO_PUBLIC_URL') || 'http://192.168.1.59:9000';
    return {
      url: `${minioHost}/${this.bucketName}/${fileName}`,
    };
  }
}