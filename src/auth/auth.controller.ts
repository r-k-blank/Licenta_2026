import { Body, Controller, Post, Get, Query, HttpCode, HttpStatus, UseGuards, Req, Res } from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { Request, Response } from 'express';
import { AuthService } from './auth.service';
import { AuthDto } from './dto/auth.dto';
import { SigninDto } from './dto/signin.dto';

@Controller('auth')
export class AuthController {
  constructor(private authService: AuthService) {}

  @Post('signup')
  signup(@Body() dto: AuthDto) {
    return this.authService.signup(dto);
  }

  @HttpCode(HttpStatus.OK) 
  @Post('signin')
  signin(@Body() dto: SigninDto) { 
    return this.authService.signin(dto); 
  }

  @HttpCode(HttpStatus.OK)
  @Post('refresh')
  refresh(@Body() body: { refresh_token: string }) {
    return this.authService.refreshTokens(body.refresh_token);
  }

  // ===== EMAIL VERIFICATION =====
  @Get('verify-email')
  async verifyEmail(@Query('token') token: string, @Res() res: Response) {
    try {
      await this.authService.verifyEmail(token);
      const html = `
<!DOCTYPE html>
<html lang="ro">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Email Verificat - ATLAS</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 20px; }
    .card { background: white; border-radius: 16px; padding: 40px; max-width: 400px; width: 100%; box-shadow: 0 20px 60px rgba(0,0,0,0.3); text-align: center; }
    h1 { color: #333; margin-bottom: 8px; font-size: 24px; }
    p { color: #666; font-size: 14px; }
    .icon { font-size: 64px; margin-bottom: 16px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">✅</div>
    <h1>Email Verificat!</h1>
    <p>Contul tău ATLAS este acum activ. Poți închide această pagină și te poți autentifica în aplicație.</p>
  </div>
</body>
</html>`;
      res.type('text/html').send(html);
    } catch (error) {
      const html = `
<!DOCTYPE html>
<html lang="ro">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Eroare Verificare - ATLAS</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background: linear-gradient(135deg, #e53935 0%, #c62828 100%); min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 20px; }
    .card { background: white; border-radius: 16px; padding: 40px; max-width: 400px; width: 100%; box-shadow: 0 20px 60px rgba(0,0,0,0.3); text-align: center; }
    h1 { color: #333; margin-bottom: 8px; font-size: 24px; }
    p { color: #666; font-size: 14px; }
    .icon { font-size: 64px; margin-bottom: 16px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">❌</div>
    <h1>Link Invalid sau Expirat</h1>
    <p>Acest link de verificare nu mai este valid. Încearcă să soliciți un nou email de verificare din aplicație.</p>
  </div>
</body>
</html>`;
      res.status(400).type('text/html').send(html);
    }
  }

  @UseGuards(AuthGuard('jwt'))
  @Post('resend-verification')
  resendVerification(@Req() req: Request) {
    const user = req.user as any;
    return this.authService.resendVerificationEmail(user.id);
  }

  // ===== PASSWORD MANAGEMENT =====
  @HttpCode(HttpStatus.OK)
  @Post('forgot-password')
  forgotPassword(@Body() body: { email: string }) {
    return this.authService.forgotPassword(body.email);
  }

  // GET endpoint - shows HTML form for password reset
  @Get('reset-password')
  getResetPasswordPage(@Query('token') token: string, @Res() res: Response) {
    const html = `
<!DOCTYPE html>
<html lang="ro">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Resetare Parolă - ATLAS</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 20px; }
    .card { background: white; border-radius: 16px; padding: 40px; max-width: 400px; width: 100%; box-shadow: 0 20px 60px rgba(0,0,0,0.3); }
    h1 { color: #333; margin-bottom: 8px; font-size: 24px; }
    p { color: #666; margin-bottom: 24px; font-size: 14px; }
    .form-group { margin-bottom: 16px; }
    label { display: block; margin-bottom: 6px; color: #333; font-weight: 500; font-size: 14px; }
    input { width: 100%; padding: 12px 16px; border: 2px solid #e0e0e0; border-radius: 8px; font-size: 16px; transition: border-color 0.2s; }
    input:focus { outline: none; border-color: #667eea; }
    button { width: 100%; padding: 14px; background: #667eea; color: white; border: none; border-radius: 8px; font-size: 16px; font-weight: 600; cursor: pointer; transition: background 0.2s; }
    button:hover { background: #5a6fd6; }
    button:disabled { background: #ccc; cursor: not-allowed; }
    .error { color: #e53935; font-size: 14px; margin-top: 8px; display: none; }
    .success { text-align: center; }
    .success-icon { font-size: 64px; margin-bottom: 16px; }
  </style>
</head>
<body>
  <div class="card" id="form-card">
    <h1>🔐 Resetare Parolă</h1>
    <p>Introdu noua ta parolă pentru contul ATLAS.</p>
    <form id="reset-form">
      <input type="hidden" name="token" value="${token || ''}">
      <div class="form-group">
        <label for="password">Parolă nouă</label>
        <input type="password" id="password" name="password" placeholder="Minimum 6 caractere" required minlength="6">
      </div>
      <div class="form-group">
        <label for="confirm">Confirmă parola</label>
        <input type="password" id="confirm" placeholder="Repetă parola" required>
      </div>
      <div class="error" id="error"></div>
      <button type="submit" id="submit-btn">Resetează Parola</button>
    </form>
  </div>
  <div class="card success" id="success-card" style="display: none;">
    <div class="success-icon">✅</div>
    <h1>Parolă schimbată!</h1>
    <p>Acum te poți autentifica în aplicația ATLAS cu noua parolă.</p>
  </div>
  <script>
    document.getElementById('reset-form').addEventListener('submit', async (e) => {
      e.preventDefault();
      const password = document.getElementById('password').value;
      const confirm = document.getElementById('confirm').value;
      const token = e.target.token.value;
      const errorEl = document.getElementById('error');
      const btn = document.getElementById('submit-btn');
      
      if (password !== confirm) {
        errorEl.textContent = 'Parolele nu coincid!';
        errorEl.style.display = 'block';
        return;
      }
      if (password.length < 6) {
        errorEl.textContent = 'Parola trebuie să aibă minim 6 caractere!';
        errorEl.style.display = 'block';
        return;
      }
      
      btn.disabled = true;
      btn.textContent = 'Se procesează...';
      errorEl.style.display = 'none';
      
      try {
        const res = await fetch('/auth/reset-password', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ token, password })
        });
        const data = await res.json();
        
        if (res.ok) {
          document.getElementById('form-card').style.display = 'none';
          document.getElementById('success-card').style.display = 'block';
        } else {
          errorEl.textContent = data.message || 'Token invalid sau expirat!';
          errorEl.style.display = 'block';
          btn.disabled = false;
          btn.textContent = 'Resetează Parola';
        }
      } catch (err) {
        errorEl.textContent = 'Eroare de conexiune!';
        errorEl.style.display = 'block';
        btn.disabled = false;
        btn.textContent = 'Resetează Parola';
      }
    });
  </script>
</body>
</html>`;
    res.type('text/html').send(html);
  }

  @HttpCode(HttpStatus.OK)
  @Post('reset-password')
  resetPassword(@Body() body: { token: string; password: string }) {
    return this.authService.resetPassword(body.token, body.password);
  }

  @UseGuards(AuthGuard('jwt'))
  @HttpCode(HttpStatus.OK)
  @Post('change-password')
  changePassword(
    @Req() req: Request,
    @Body() body: { currentPassword: string; newPassword: string }
  ) {
    const user = req.user as any;
    return this.authService.changePassword(user.id, body.currentPassword, body.newPassword);
  }

  // ===== USERNAME CHECK =====
  @Get('check-username')
  checkUsername(@Query('username') username: string) {
    return this.authService.checkUsernameAvailability(username);
  }
}