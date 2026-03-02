import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Serviciu pentru stocarea securizată a token-urilor JWT
/// Folosește Flutter Secure Storage (Keychain pe iOS, EncryptedSharedPreferences pe Android)
class SecureStorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  // Keys
  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _userIdKey = 'user_id';
  static const String _userEmailKey = 'user_email';
  static const String _userDataKey = 'user_data_cache'; // NEW: Full user data for offline

  // === ACCESS TOKEN ===
  static Future<void> saveAccessToken(String token) async {
    await _storage.write(key: _accessTokenKey, value: token);
  }

  static Future<String?> getAccessToken() async {
    return await _storage.read(key: _accessTokenKey);
  }

  static Future<void> deleteAccessToken() async {
    await _storage.delete(key: _accessTokenKey);
  }

  // === REFRESH TOKEN ===
  static Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _refreshTokenKey, value: token);
  }

  static Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshTokenKey);
  }

  static Future<void> deleteRefreshToken() async {
    await _storage.delete(key: _refreshTokenKey);
  }

  // === USER DATA ===
  static Future<void> saveUserId(String userId) async {
    await _storage.write(key: _userIdKey, value: userId);
  }

  static Future<String?> getUserId() async {
    return await _storage.read(key: _userIdKey);
  }

  static Future<void> saveUserEmail(String email) async {
    await _storage.write(key: _userEmailKey, value: email);
  }

  static Future<String?> getUserEmail() async {
    return await _storage.read(key: _userEmailKey);
  }
  
  // === CACHED USER DATA (for offline) ===
  static Future<void> saveUserDataCache(Map<String, dynamic> userData) async {
    await _storage.write(key: _userDataKey, value: jsonEncode(userData));
  }
  
  static Future<Map<String, dynamic>?> getUserDataCache() async {
    final data = await _storage.read(key: _userDataKey);
    if (data == null) return null;
    try {
      return jsonDecode(data) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }
  
  static Future<void> deleteUserDataCache() async {
    await _storage.delete(key: _userDataKey);
  }

  // === SAVE ALL AUTH DATA ===
  static Future<void> saveAuthData({
    required String accessToken,
    String? refreshToken,
    String? userId,
    String? email,
  }) async {
    await saveAccessToken(accessToken);
    if (refreshToken != null) await saveRefreshToken(refreshToken);
    if (userId != null) await saveUserId(userId);
    if (email != null) await saveUserEmail(email);
  }

  // === LOGOUT (CLEAR ALL) ===
  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  // === CHECK IF LOGGED IN ===
  static Future<bool> isLoggedIn() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }
}
