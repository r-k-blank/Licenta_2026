import 'dart:async';
import 'package:rxdart/rxdart.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/services/secure_storage_service.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../domain/entities/auth_user.dart';

/// Serviciu pentru autentificare cu backend-ul NestJS
/// Înlocuiește Firebase Auth
class AuthApiService {
  final ApiService _api = ApiService();
  
  // BehaviorSubject păstrează ultima valoare și o emite instant la subscribe
  final _authStateController = BehaviorSubject<AuthUser>.seeded(AuthUser.empty);
  
  // Userul curent (cache local)
  AuthUser _currentUser = AuthUser.empty;
  
  // Flag pentru a ști dacă am inițializat deja
  bool _initialized = false;

  AuthApiService();

  /// Inițializează din storage - verifică dacă avem token salvat
  /// Această metodă e apelată din main.dart la pornirea aplicației
  Future<void> initializeFromStorage() async {
    if (_initialized) return; // Nu inițializa de 2 ori
    _initialized = true;
    
    final isLoggedIn = await SecureStorageService.isLoggedIn();
    if (isLoggedIn) {
      // Încercăm să luăm datele userului din backend
      try {
        final user = await getCurrentUserFromApi();
        _currentUser = user;
        _authStateController.add(user);
        
        // Cache user data for offline use
        await SecureStorageService.saveUserDataCache({
          'id': user.id,
          'email': user.email,
          'username': user.name,
          'avatar': user.photoUrl,
        });
        
        print('🔐 [Auth] Sesiune restaurată pentru ${user.email}');
      } catch (e) {
        // Check if we're offline - if so, use cached data
        if (!ConnectivityService.instance.isOnline) {
          final cachedUser = await _tryLoadCachedUser();
          if (cachedUser != null) {
            _currentUser = cachedUser;
            _authStateController.add(cachedUser);
            print('🔐 [Auth] Offline - using cached user: ${cachedUser.email}');
            return;
          }
        }
        
        // Token expirat sau invalid - încercăm refresh
        print('🔐 [Auth] Token expirat, încerc refresh...');
        final refreshed = await _tryRefreshToken();
        if (!refreshed) {
          // Last chance: try cached user if offline
          if (!ConnectivityService.instance.isOnline) {
            final cachedUser = await _tryLoadCachedUser();
            if (cachedUser != null) {
              _currentUser = cachedUser;
              _authStateController.add(cachedUser);
              print('🔐 [Auth] Offline - using cached user after refresh fail: ${cachedUser.email}');
              return;
            }
          }
          print('🔐 [Auth] Refresh eșuat, logging out');
          await logout();
        }
      }
    } else {
      _authStateController.add(AuthUser.empty);
    }
  }
  
  /// Try to load cached user data for offline use
  Future<AuthUser?> _tryLoadCachedUser() async {
    try {
      final cachedData = await SecureStorageService.getUserDataCache();
      if (cachedData != null) {
        return AuthUser(
          id: cachedData['id'] ?? '',
          email: cachedData['email'] ?? '',
          name: cachedData['username'] ?? cachedData['email']?.split('@').first ?? 'Explorer',
          photoUrl: cachedData['avatar'],
        );
      }
    } catch (e) {
      print('🔐 [Auth] Error loading cached user: $e');
    }
    return null;
  }
  
  /// Încearcă să reîmprospăteze token-ul și să ia userul
  Future<bool> _tryRefreshToken() async {
    try {
      final refreshToken = await SecureStorageService.getRefreshToken();
      if (refreshToken == null) return false;
      
      final response = await _api.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      
      if (response.statusCode == 200) {
        final newAccessToken = response.data['access_token'];
        final newRefreshToken = response.data['refresh_token'];
        
        await SecureStorageService.saveAccessToken(newAccessToken);
        if (newRefreshToken != null) {
          await SecureStorageService.saveRefreshToken(newRefreshToken);
        }
        
        // Acum luăm datele userului
        final user = await getCurrentUserFromApi();
        _currentUser = user;
        _authStateController.add(user);
        print('🔐 [Auth] Token refreshed, sesiune restaurată pentru ${user.email}');
        return true;
      }
    } catch (e) {
      print('🔐 [Auth] Refresh failed: $e');
    }
    return false;
  }

  /// Stream de stare de autentificare (similar cu Firebase authStateChanges)
  Stream<AuthUser> get authStateChanges => _authStateController.stream;

  /// Userul curent
  AuthUser get currentUser => _currentUser;

  /// Înregistrare cont nou
  Future<AuthUser> signUp({
    required String email,
    required String password,
    String? username,
  }) async {
    try {
      final response = await _api.post('/auth/signup', data: {
        'email': email,
        'password': password,
        'username': username ?? email.split('@').first,
      });

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = response.data;
        final accessToken = data['access_token'] as String;
        final refreshToken = data['refresh_token'] as String?;

        // Salvăm token-urile
        await SecureStorageService.saveAuthData(
          accessToken: accessToken,
          refreshToken: refreshToken,
          email: email,
        );

        // Luăm datele complete ale userului
        final user = await getCurrentUserFromApi();
        _currentUser = user;
        _authStateController.add(user);
        
        // Cache user data for offline use
        await SecureStorageService.saveUserDataCache({
          'id': user.id,
          'email': user.email,
          'username': user.name,
          'avatar': user.photoUrl,
        });
        
        return user;
      } else {
        throw Exception('Signup failed: ${response.statusMessage}');
      }
    } catch (e) {
      print('❌ [Auth] Signup error: $e');
      rethrow;
    }
  }

  /// Login cu email și parolă
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _api.post('/auth/signin', data: {
        'email': email,
        'password': password,
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        final accessToken = data['access_token'] as String;
        final refreshToken = data['refresh_token'] as String?;

        // Salvăm token-urile
        await SecureStorageService.saveAuthData(
          accessToken: accessToken,
          refreshToken: refreshToken,
          email: email,
        );

        // Luăm datele complete ale userului
        final user = await getCurrentUserFromApi();
        _currentUser = user;
        _authStateController.add(user);
        
        // Cache user data for offline use
        await SecureStorageService.saveUserDataCache({
          'id': user.id,
          'email': user.email,
          'username': user.name,
          'avatar': user.photoUrl,
        });
        
        return user;
      } else {
        throw Exception('Login failed: ${response.statusMessage}');
      }
    } catch (e) {
      print('❌ [Auth] SignIn error: $e');
      rethrow;
    }
  }

  /// Obține datele userului curent din API
  Future<AuthUser> getCurrentUserFromApi() async {
    try {
      final response = await _api.get('/users/me');
      
      if (response.statusCode == 200) {
        final data = response.data;
        return AuthUser(
          id: data['id'] ?? '',
          email: data['email'] ?? '',
          name: data['username'] ?? data['email']?.split('@').first ?? 'Explorer',
          photoUrl: data['avatar'],
        );
      }
      throw Exception('Failed to get user data');
    } catch (e) {
      print('❌ [Auth] GetCurrentUser error: $e');
      rethrow;
    }
  }

  /// Logout
  Future<void> logout() async {
    try {
      // Opțional: notificăm backend-ul să invalideze token-ul
      // await _api.post('/auth/logout');
    } catch (e) {
      // Ignorăm erorile de logout de pe server
    }
    
    // Ștergem datele locale
    await SecureStorageService.clearAll();
    _currentUser = AuthUser.empty;
    _authStateController.add(AuthUser.empty);
  }

  /// Verifică dacă userul e logat
  Future<bool> isLoggedIn() async {
    return await SecureStorageService.isLoggedIn();
  }

  // ===== PASSWORD MANAGEMENT =====
  
  /// Trimite email de resetare parolă
  Future<void> forgotPassword(String email) async {
    try {
      final response = await _api.post('/auth/forgot-password', data: {
        'email': email,
      });
      
      if (response.statusCode != 200) {
        throw Exception('Failed to send reset email');
      }
    } catch (e) {
      print('❌ [Auth] ForgotPassword error: $e');
      rethrow;
    }
  }
  
  /// Resetează parola cu token primit pe email
  Future<void> resetPassword({required String token, required String newPassword}) async {
    try {
      final response = await _api.post('/auth/reset-password', data: {
        'token': token,
        'password': newPassword,
      });
      
      if (response.statusCode != 200) {
        throw Exception('Failed to reset password');
      }
    } catch (e) {
      print('❌ [Auth] ResetPassword error: $e');
      rethrow;
    }
  }
  
  /// Schimbă parola (utilizator logat)
  Future<void> changePassword({
    required String currentPassword, 
    required String newPassword
  }) async {
    try {
      final response = await _api.post('/auth/change-password', data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      
      if (response.statusCode != 200) {
        throw Exception('Failed to change password');
      }
    } catch (e) {
      print('❌ [Auth] ChangePassword error: $e');
      rethrow;
    }
  }

  // ===== EMAIL VERIFICATION =====
  
  /// Retrimite email de verificare
  Future<void> resendVerificationEmail() async {
    try {
      final response = await _api.post('/auth/resend-verification');
      
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Failed to resend verification email');
      }
    } catch (e) {
      print('❌ [Auth] ResendVerification error: $e');
      rethrow;
    }
  }

  // ===== USERNAME VALIDATION =====
  
  /// Verifică dacă username-ul e disponibil
  Future<bool> checkUsernameAvailability(String username) async {
    try {
      final response = await _api.get('/auth/check-username', queryParameters: {
        'username': username,
      });
      
      if (response.statusCode == 200) {
        return response.data['available'] == true;
      }
      return false;
    } catch (e) {
      print('❌ [Auth] CheckUsername error: $e');
      return false;
    }
  }

  // ===== ACCOUNT MANAGEMENT =====
  
  /// Șterge contul utilizatorului (GDPR)
  Future<void> deleteAccount(String password) async {
    try {
      final response = await _api.delete('/users/me', data: {
        'password': password,
      });
      
      if (response.statusCode == 200) {
        // Ștergem datele locale după ștergerea contului
        await SecureStorageService.clearAll();
        _currentUser = AuthUser.empty;
        _authStateController.add(AuthUser.empty);
      } else {
        throw Exception('Failed to delete account');
      }
    } catch (e) {
      print('❌ [Auth] DeleteAccount error: $e');
      rethrow;
    }
  }

  /// Dispose (curăță resursele)
  void dispose() {
    _authStateController.close();
  }
}

/// Instanță globală (Singleton)
final authApiService = AuthApiService();
