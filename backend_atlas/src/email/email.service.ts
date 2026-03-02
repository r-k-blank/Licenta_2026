import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';

@Injectable()
export class EmailService {
  private transporter: nodemailer.Transporter;

  constructor(private config: ConfigService) {
    const smtpHost = this.config.get('SMTP_HOST');
    const smtpUser = this.config.get('SMTP_USER');
    
    console.log(`📧 [Email] Initializing with SMTP_HOST: ${smtpHost || '(not set)'}`);
    console.log(`📧 [Email] SMTP_USER: ${smtpUser ? smtpUser.substring(0, 5) + '***' : '(not set)'}`);
    
    // Configure email transporter
    this.transporter = nodemailer.createTransport({
      host: smtpHost || 'smtp.ethereal.email',
      port: parseInt(this.config.get('SMTP_PORT') || '587'),
      secure: this.config.get('SMTP_SECURE') === 'true',
      auth: {
        user: smtpUser,
        pass: this.config.get('SMTP_PASS'),
      },
    });
  }

  async sendVerificationEmail(email: string, token: string, username: string): Promise<void> {
    const baseUrl = this.config.get('APP_URL') || 'http://localhost:3000';
    const verificationUrl = `${baseUrl}/auth/verify-email?token=${token}`;

    try {
      await this.transporter.sendMail({
        from: this.config.get('SMTP_FROM') || '"ATLAS App" <noreply@atlas.md>',
        to: email,
        subject: 'Verifică-ți adresa de email - ATLAS',
        html: `
          <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
            <h1 style="color: #2563eb;">Bine ai venit în ATLAS, ${username}!</h1>
            <p>Mulțumim pentru înregistrare. Te rugăm să-ți verifici adresa de email făcând click pe butonul de mai jos:</p>
            <a href="${verificationUrl}" 
               style="display: inline-block; background-color: #2563eb; color: white; padding: 12px 24px; text-decoration: none; border-radius: 8px; margin: 16px 0;">
              Verifică Email
            </a>
            <p style="color: #666;">Sau copiază acest link în browser:</p>
            <p style="word-break: break-all; color: #2563eb;">${verificationUrl}</p>
            <p style="color: #666; font-size: 12px; margin-top: 32px;">
              Acest link expiră în 24 de ore.<br>
              Dacă nu ai creat un cont ATLAS, ignoră acest email.
            </p>
          </div>
        `,
      });
      console.log(`📧 [Email] Verification email sent to: ${email}`);
    } catch (error) {
      console.error(`❌ [Email] Failed to send verification email:`, error);
      // Don't throw - email sending shouldn't block registration
    }
  }

  async sendPasswordResetEmail(email: string, token: string, username: string): Promise<void> {
    const baseUrl = this.config.get('APP_URL') || 'http://localhost:3000';
    const resetUrl = `${baseUrl}/auth/reset-password?token=${token}`;

    try {
      await this.transporter.sendMail({
        from: this.config.get('SMTP_FROM') || '"ATLAS App" <noreply@atlas.md>',
        to: email,
        subject: 'Resetare parolă - ATLAS',
        html: `
          <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
            <h1 style="color: #2563eb;">Resetare parolă</h1>
            <p>Salut ${username},</p>
            <p>Am primit o cerere de resetare a parolei pentru contul tău ATLAS. Click pe butonul de mai jos pentru a-ți seta o parolă nouă:</p>
            <a href="${resetUrl}" 
               style="display: inline-block; background-color: #2563eb; color: white; padding: 12px 24px; text-decoration: none; border-radius: 8px; margin: 16px 0;">
              Resetează Parola
            </a>
            <p style="color: #666;">Sau copiază acest link în browser:</p>
            <p style="word-break: break-all; color: #2563eb;">${resetUrl}</p>
            <p style="color: #666; font-size: 12px; margin-top: 32px;">
              Acest link expiră în 1 oră.<br>
              Dacă nu ai solicitat resetarea parolei, ignoră acest email - contul tău este în siguranță.
            </p>
          </div>
        `,
      });
      console.log(`📧 [Email] Password reset email sent to: ${email}`);
    } catch (error) {
      console.error(`❌ [Email] Failed to send password reset email:`, error);
      throw new Error('Failed to send password reset email');
    }
  }
}
