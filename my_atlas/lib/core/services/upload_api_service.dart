import 'dart:io';
import 'api_service.dart';

/// Serviciu pentru upload de fișiere la MinIO (prin backend)
/// Înlocuiește Cloudinary
class UploadApiService {
  final ApiService _api = ApiService();

  /// Uploadează o imagine și returnează URL-ul public
  /// [folder] - folderul opțional în care se salvează (ex: 'avatars', 'posts')
  Future<String?> uploadImage(File imageFile, {String? folder}) async {
    try {
      print('📤 [Upload] Uploading image: ${imageFile.path}');
      
      final response = await _api.uploadFile(
        '/upload',
        file: imageFile,
        fieldName: 'file',
        additionalFields: folder != null ? {'folder': folder} : null,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final url = response.data['url'] as String?;
        print('✅ [Upload] Success: $url');
        return url;
      } else {
        print('❌ [Upload] Failed: ${response.statusMessage}');
        return null;
      }
    } catch (e) {
      print('❌ [Upload] Error: $e');
      return null;
    }
  }

  /// Uploadează multiple imagini
  Future<List<String>> uploadMultipleImages(List<File> files, {String? folder}) async {
    final List<String> urls = [];
    
    for (final file in files) {
      final url = await uploadImage(file, folder: folder);
      if (url != null) {
        urls.add(url);
      }
    }
    
    return urls;
  }
}

/// Instanță globală
final uploadApiService = UploadApiService();
