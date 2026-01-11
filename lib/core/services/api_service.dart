import 'dart:io';
import 'package:dio/dio.dart';
import 'secure_storage_service.dart';

/// Client HTTP centralizat pentru comunicarea cu backend-ul ATLAS
/// Gestionează automat:
/// - Token-uri JWT în header-ul Authorization
/// - Refresh token când access_token expiră
/// - Erori de rețea
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late final Dio _dio;
  
  // URL-ul backend-ului - se schimbă în funcție de mediu
  static String get baseUrl {
    // Pentru dispozitive fizice Android, folosim IP-ul real
    // Pentru emulator Android, 10.0.2.2 = localhost
    // Pentru iOS simulator, localhost funcționează direct
    if (Platform.isAndroid) {
      return 'http://192.168.1.59:3000'; // IP-ul computerului tău
    }
    return 'http://localhost:3000';
  }

  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));

    // Interceptor pentru token-uri și erori
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Adăugăm token-ul la fiecare request (dacă există)
        final token = await SecureStorageService.getAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        print('🌐 [API] ${options.method} ${options.path}');
        return handler.next(options);
      },
      onResponse: (response, handler) {
        print('✅ [API] ${response.statusCode} ${response.requestOptions.path}');
        return handler.next(response);
      },
      onError: (error, handler) async {
        print('❌ [API] Error: ${error.response?.statusCode} ${error.message}');
        
        // Dacă primim 401, încercăm să reîmprospătăm token-ul
        if (error.response?.statusCode == 401) {
          final refreshed = await _refreshToken();
          if (refreshed) {
            // Reîncercăm request-ul original
            final opts = error.requestOptions;
            final token = await SecureStorageService.getAccessToken();
            opts.headers['Authorization'] = 'Bearer $token';
            
            try {
              final response = await _dio.fetch(opts);
              return handler.resolve(response);
            } catch (e) {
              return handler.next(error);
            }
          }
        }
        return handler.next(error);
      },
    ));
  }

  /// Încearcă să reîmprospăteze access_token folosind refresh_token
  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await SecureStorageService.getRefreshToken();
      if (refreshToken == null) return false;

      final response = await _dio.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
        options: Options(headers: {'Authorization': ''}), // Fără token vechi
      );

      if (response.statusCode == 200) {
        final newAccessToken = response.data['access_token'];
        final newRefreshToken = response.data['refresh_token'];
        
        await SecureStorageService.saveAccessToken(newAccessToken);
        if (newRefreshToken != null) {
          await SecureStorageService.saveRefreshToken(newRefreshToken);
        }
        return true;
      }
    } catch (e) {
      print('🔄 [API] Refresh token failed: $e');
    }
    return false;
  }

  // === METODE HTTP PUBLICE ===

  /// GET request
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.get<T>(path, queryParameters: queryParameters, options: options);
  }

  /// POST request
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.post<T>(path, data: data, queryParameters: queryParameters, options: options);
  }

  /// PUT request
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.put<T>(path, data: data, queryParameters: queryParameters, options: options);
  }

  /// PATCH request
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    return _dio.patch<T>(path, data: data, options: options);
  }

  /// DELETE request
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    return _dio.delete<T>(path, data: data, options: options);
  }

  /// Upload file (multipart)
  Future<Response<T>> uploadFile<T>(
    String path, {
    required File file,
    String fieldName = 'file',
    Map<String, dynamic>? additionalFields,
  }) async {
    final formData = FormData.fromMap({
      fieldName: await MultipartFile.fromFile(
        file.path,
        filename: file.path.split('/').last,
      ),
      ...?additionalFields,
    });

    return _dio.post<T>(
      path,
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
      ),
    );
  }

  /// Resetează instanța (util pentru logout)
  void reset() {
    _dio.interceptors.clear();
  }
}
