import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/place_model.dart';

class PlacesRemoteDataSource {
  // Folosește IP-ul real al computerului pentru dispozitive fizice
  // 10.0.2.2 funcționează DOAR pe emulatorul Android
  // Pentru dispozitive fizice, trebuie IP-ul real (ex: 192.168.1.59)
  static String get _baseUrl {
    // Detectăm dacă rulăm pe emulator sau dispozitiv fizic
    // Pe dispozitiv fizic, folosim IP-ul real al computerului
    const String realIp = '192.168.1.59'; // IP-ul computerului tău din WiFi
    
    // Verificăm dacă suntem pe Android
    if (Platform.isAndroid) {
      // Pentru simplitate, folosim IP-ul real care funcționează peste tot
      // Emulator + Dispozitiv fizic (atâta timp cât sunt pe aceeași rețea)
      return 'http://$realIp:3000';
    }
    // Pentru iOS simulator sau alte platforme
    return 'http://localhost:3000';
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
