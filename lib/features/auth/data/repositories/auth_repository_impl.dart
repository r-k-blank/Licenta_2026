import 'dart:io';

import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_api_service.dart';
import '../../../../core/services/upload_api_service.dart';
import '../../../../core/services/api_service.dart';

/// Implementare AuthRepository folosind backend-ul NestJS self-hosted
/// Înlocuiește complet Firebase Auth și Firestore
class AuthRepositoryImpl implements AuthRepository {
  final AuthApiService _authService;
  final UploadApiService _uploadService;
  final ApiService _apiService;

  // Cache pentru utilizatorul curent
  AuthUser _cachedUser = AuthUser.empty;

  AuthRepositoryImpl({
    AuthApiService? authService,
    UploadApiService? uploadService,
    ApiService? apiService,
  })  : _authService = authService ?? authApiService, // Folosim singleton-ul global
        _uploadService = uploadService ?? UploadApiService(),
        _apiService = apiService ?? ApiService();

  @override
  Stream<AuthUser> get user {
    // Stream care ascultă schimbările de autentificare
    // AuthApiService returnează direct AuthUser
    return _authService.authStateChanges.map((authUser) {
      _cachedUser = authUser;
      return _cachedUser;
    });
  }

  @override
  AuthUser get currentUser {
    return _cachedUser;
  }

  // --- GOOGLE SIGN IN ---
  // Notă: Pentru licență, Google Sign In nu mai e necesar
  // Backend-ul folosește doar email/password cu JWT
  @override
  Future<AuthUser> signInWithGoogle() async {
    // Google Sign In nu mai e suportat în versiunea self-hosted
    // Aruncăm eroare cu mesaj clar
    throw Exception(
      'Google Sign In nu este disponibil. '
      'Te rugăm să folosești email și parolă.',
    );
  }

  // --- EMAIL SIGN UP ---
  @override
  Future<AuthUser> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      print("LOG: 📝 Încep înregistrarea pentru $email...");

      // AuthApiService.signUp returnează direct AuthUser
      final user = await _authService.signUp(
        email: email,
        password: password,
        username: name,
      );

      _cachedUser = user;
      print("LOG: ✅ Înregistrare reușită pentru ${_cachedUser.name}");
      return _cachedUser;
    } catch (e) {
      print("LOG: ❌ Eroare la signUp: $e");
      throw Exception('Înregistrare eșuată: ${e.toString()}');
    }
  }

  // --- EMAIL LOGIN ---
  @override
  Future<AuthUser> logIn({
    required String email,
    required String password,
  }) async {
    try {
      print("LOG: 🔐 Încep autentificarea pentru $email...");

      // AuthApiService.signIn returnează direct AuthUser
      final user = await _authService.signIn(
        email: email,
        password: password,
      );

      _cachedUser = user;
      print("LOG: ✅ Login reușit pentru ${_cachedUser.name}");
      return _cachedUser;
    } catch (e) {
      print("LOG: ❌ Eroare la logIn: $e");
      throw Exception('Login eșuat: ${e.toString()}');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      print("LOG: 🚪 Deconectare...");
      await _authService.logout();
      _cachedUser = AuthUser.empty;
      print("LOG: ✅ Deconectare reușită");
    } catch (e) {
      print("LOG: ❌ Eroare la signOut: $e");
      // Chiar dacă backend-ul eșuează, ștergem token-ul local
      _cachedUser = AuthUser.empty;
    }
  }

  @override
  Future<void> updateProfile({String? name, String? photoPath}) async {
    if (_cachedUser.isEmpty) {
      print("LOG: ⚠️ Nu există utilizator autentificat");
      return;
    }

    try {
      String? finalPhotoUrl;

      // 1. Dacă avem un path local, urcăm imaginea pe MinIO
      if (photoPath != null && !photoPath.startsWith('http')) {
        print("LOG: ☁️ Încep upload-ul pe MinIO...");
        finalPhotoUrl = await _uploadService.uploadImage(
          File(photoPath),
          folder: 'avatars',
        );
        print("LOG: ✅ Imagine urcată: $finalPhotoUrl");
      } else {
        finalPhotoUrl = photoPath;
      }

      // 2. Actualizăm profilul în backend
      final updateData = <String, dynamic>{};
      if (name != null) updateData['username'] = name;
      if (finalPhotoUrl != null) updateData['avatar'] = finalPhotoUrl;

      if (updateData.isNotEmpty) {
        final response = await _apiService.patch(
          '/users/me',
          data: updateData,
        );

        if (response.statusCode == 200) {
          // Actualizăm cache-ul local
          _cachedUser = AuthUser(
            id: _cachedUser.id,
            email: _cachedUser.email,
            name: name ?? _cachedUser.name,
            photoUrl: finalPhotoUrl ?? _cachedUser.photoUrl,
          );
          print("LOG: ✅ Profil actualizat cu succes");
        }
      }
    } catch (e) {
      print("LOG: ❌ Eroare la updateProfile: $e");
      rethrow;
    }
  }

  /// Setează modul privat pentru utilizator și toate postările sale
  Future<void> setPrivacy(bool isPrivate) async {
    if (_cachedUser.isEmpty) {
      print("LOG: ⚠️ Nu există utilizator autentificat");
      return;
    }

    try {
      final response = await _apiService.patch(
        '/user/privacy',
        data: {'isPrivate': isPrivate},
      );

      if (response.statusCode == 200) {
        print("LOG: ✅ Privacy actualizat: isPrivate=$isPrivate");
      }
    } catch (e) {
      print("LOG: ❌ Eroare la setPrivacy: $e");
      rethrow;
    }
  }

  /// Verifică dacă utilizatorul este autentificat și încarcă datele
  Future<void> checkAuthStatus() async {
    try {
      final userData = await _authService.getCurrentUserFromApi();
      _cachedUser = userData;
      print("LOG: ✅ Utilizator restaurat: ${_cachedUser.name}");
    } catch (e) {
      print("LOG: ⚠️ Nu s-a putut verifica statusul auth: $e");
      _cachedUser = AuthUser.empty;
    }
  }

  // ===== PASSWORD MANAGEMENT =====
  
  @override
  Future<void> forgotPassword(String email) async {
    try {
      print("LOG: 📧 Trimit email de resetare parolă pentru $email...");
      await _authService.forgotPassword(email);
      print("LOG: ✅ Email de resetare trimis");
    } catch (e) {
      print("LOG: ❌ Eroare la forgotPassword: $e");
      rethrow;
    }
  }

  @override
  Future<void> resetPassword({required String token, required String newPassword}) async {
    try {
      print("LOG: 🔐 Resetez parola...");
      await _authService.resetPassword(token: token, newPassword: newPassword);
      print("LOG: ✅ Parola resetată cu succes");
    } catch (e) {
      print("LOG: ❌ Eroare la resetPassword: $e");
      rethrow;
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword, 
    required String newPassword
  }) async {
    try {
      print("LOG: 🔐 Schimb parola...");
      await _authService.changePassword(
        currentPassword: currentPassword, 
        newPassword: newPassword,
      );
      print("LOG: ✅ Parola schimbată cu succes");
    } catch (e) {
      print("LOG: ❌ Eroare la changePassword: $e");
      rethrow;
    }
  }

  // ===== EMAIL VERIFICATION =====
  
  @override
  Future<void> resendVerificationEmail() async {
    try {
      print("LOG: 📧 Retrimit email de verificare...");
      await _authService.resendVerificationEmail();
      print("LOG: ✅ Email de verificare retrimis");
    } catch (e) {
      print("LOG: ❌ Eroare la resendVerificationEmail: $e");
      rethrow;
    }
  }

  // ===== USERNAME VALIDATION =====
  
  @override
  Future<bool> checkUsernameAvailability(String username) async {
    try {
      return await _authService.checkUsernameAvailability(username);
    } catch (e) {
      print("LOG: ❌ Eroare la checkUsernameAvailability: $e");
      return false;
    }
  }

  // ===== ACCOUNT MANAGEMENT (GDPR) =====
  
  @override
  Future<void> deleteAccount(String password) async {
    try {
      print("LOG: 🗑️ Șterg contul...");
      await _authService.deleteAccount(password);
      _cachedUser = AuthUser.empty;
      print("LOG: ✅ Cont șters cu succes");
    } catch (e) {
      print("LOG: ❌ Eroare la deleteAccount: $e");
      rethrow;
    }
  }
}
