import 'dart:convert';
import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class CloudinaryService {
  final String cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
  final String uploadPreset = dotenv.env['CLOUDINARY_PRESET'] ?? ''; 
  Future<String?> uploadImage(File imageFile) async {
    final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');

    try {
      // Pregătim cererea de tip Multipart (ca un formular HTML)
      final request = http.MultipartRequest('POST', url)
        ..fields['upload_preset'] = uploadPreset
        ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

      final response = await request.send();

      if (response.statusCode == 200) {
        final responseData = await response.stream.bytesToString();
        final jsonResponse = jsonDecode(responseData);
        // Cloudinary ne dă înapoi "secure_url" (link-ul pozei)
        print("✅ Imagine urcată cu succes: ${jsonResponse['secure_url']}");
        return jsonResponse['secure_url'];
      } else {
        print("❌ Eroare la upload Cloudinary: ${response.statusCode}");
        return null;
      }
    } catch (e) {
      print("❌ Eroare rețea Cloudinary: $e");
      return null;
    }
  }
}