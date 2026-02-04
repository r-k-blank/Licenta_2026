import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/place_model.dart';

class PlacesRemoteDataSource {
  // Cloudflare Tunnel - acces de oriunde
  static String get _baseUrl {
    return 'http://192.168.1.7:3000';
  }

  Future<List<PlaceModel>> getNearbyPlaces({
    required double lat,
    required double lon,
    double radius = 1000,
    String? query,
  }) async {
    final queryParams = {
      'lat': lat.toString(),
      'lon': lon.toString(),
      'radius': radius.toString(),
      if (query != null && query.isNotEmpty) 'q': query,
    };

    final uri = Uri.parse('$_baseUrl/places/search').replace(queryParameters: queryParams);

    try {
      print("🔌 [HTTP] GET Request to: $uri");
      final response = await http.get(uri).timeout(const Duration(seconds: 10)); // 10 secunde timeout

      print("🔌 [HTTP] Response Status: ${response.statusCode}");
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => PlaceModel.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load places: ${response.statusCode} | Body: ${response.body}');
      }
    } catch (e) {
      print("🔌 [HTTP] EXCEPTION: $e");
      throw Exception('Network error: $e');
    }
  }
}
