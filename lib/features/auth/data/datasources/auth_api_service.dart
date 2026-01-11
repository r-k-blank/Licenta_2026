import 'dart:async';
import '../../../../core/services/api_service.dart';
import '../../../../core/services/secure_storage_service.dart';
import '../../domain/entities/auth_user.dart';

/// Serviciu pentru autentificare cu backend-ul NestJS
/// Înlocuiește Firebase Auth
class AuthApiService {
  final ApiService _api = ApiService();
  
  // Stream controller pentru starea de autentificare
  final _authStateController = StreamController<AuthUser>.broadcast();
  
  // Userul curent (cache local)
  AuthUser _currentUser = AuthUser.empty;

  AuthApiService();

  /// Inițializează din storage - verifică dacă avem token salvat
  /// Această metodă e apelată din main.dart la pornirea aplicației
  Future<void> initializeFromStorage() async {
    final isLoggedIn = await SecureStorageService.isLoggedIn();
    if (isLoggedIn) {
      // Încercăm să luăm datele userului din backend
      try {
        final user = await getCurrentUserFromApi();
        _currentUser = user;
        _authStateController.add(user);
        print('🔐 [Auth] Sesiune restaurată pentru ${user.email}');
      } catch (e) {
        // Token expirat sau invalid
        print('🔐 [Auth] Token invalid, logging out');
        await logout();
      }
    } else {
      _authStateController.add(AuthUser.empty);
    }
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

  /// Dispose (curăță resursele)
  void dispose() {
    _authStateController.close();
  }
}

/// Instanță globală (Singleton)
final authApiService = AuthApiService();
