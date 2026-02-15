import 'dart:convert';
import '../../../../core/services/api_service.dart';
import '../models/place_model.dart';

class PlacesRemoteDataSource {
  final ApiService _api = ApiService();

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

    try {
      final response = await _api.get('/places/search', queryParameters: queryParams);

      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => PlaceModel.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load places: ${response.statusCode}');
      }
    } catch (e) {
      print("🔌 [HTTP] EXCEPTION: $e");
      throw Exception('Network error: $e');
    }
  }

  // Geocoding - search city/place by name via backend
  Future<Map<String, double>?> searchCity(String query) async {
    try {
      final response = await _api.get(
        '/places/geocode', 
        queryParameters: {'q': query, 'limit': '1'}
      );

      if (response.statusCode == 200) {
        final data = response.data;
        // Backend returns an array of results
        if (data is List && data.isNotEmpty) {
          final first = data[0];
          if (first['latitude'] != null && first['longitude'] != null) {
            return {
              'lat': (first['latitude'] as num).toDouble(),
              'lon': (first['longitude'] as num).toDouble(),
            };
          }
        }
      }
    } catch (e) {
      print("🔌 [HTTP] Geocode EXCEPTION: $e");
    }
    return null;
  }

  // Reverse geocoding - get country from coordinates
  Future<String?> getCountryFromCoordinates(double lat, double lon) async {
    try {
      final response = await _api.get(
        '/places/reverse-geocode',
        queryParameters: {'lat': lat.toString(), 'lon': lon.toString()},
      );

      if (response.statusCode == 200) {
        final data = response.data;
        if (data != null && data['country'] != null) {
          return data['country'] as String;
        }
      }
    } catch (e) {
      print("🔌 [HTTP] Reverse geocode EXCEPTION: $e");
    }
    // Fallback: Hardcode for Moldova since that's the only OSM data we have
    if (lat >= 45.5 && lat <= 48.5 && lon >= 27.0 && lon <= 30.5) {
      return "Moldova";
    }
    return null;
  }
}
