import 'package:dio/dio.dart';
import '../../../trips/domain/entities/activity.dart';
import '../../../../core/services/api_service.dart';

/// Serviciu pentru căutarea locațiilor prin backend-ul nostru (OSM/PostGIS)
class PlacesApiService {
  final ApiService _api = ApiService();

  /// Caută locații în apropiere folosind backend-ul nostru
  Future<List<Activity>> searchNearby({
    required double lat,
    required double lon,
    int radius = 5000,
    String query = '',
    bool extended = true,
  }) async {
    try {
      final response = await _api.get('/places/search', queryParameters: {
        'lat': lat.toString(),
        'lon': lon.toString(),
        'radius': radius.toString(),
        'extended': extended.toString(),
        if (query.isNotEmpty) 'q': query,
      });

      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((item) => Activity(
          id: item['id']?.toString() ?? '',
          title: item['name'] ?? 'Unknown Place',
          time: DateTime.now(),
          type: _mapType(item['type']),
          latitude: (item['latitude'] as num?)?.toDouble() ?? lat,
          longitude: (item['longitude'] as num?)?.toDouble() ?? lon,
          description: item['type'] ?? '',
        )).toList();
      }
      return [];
    } catch (e) {
      print('❌ [PlacesAPI] searchNearby error: $e');
      return [];
    }
  }

  /// Caută coordonatele unui oraș folosind Nominatim (OpenStreetMap)
  Future<Map<String, double>?> getCityCoordinates(String city) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': city,
          'format': 'json',
          'limit': '1',
        },
        options: Options(headers: {
          'User-Agent': 'MyAtlasApp/1.0',
        }),
      );

      if (response.statusCode == 200 && response.data.isNotEmpty) {
        final result = response.data[0];
        return {
          'lat': double.parse(result['lat']),
          'lon': double.parse(result['lon']),
        };
      }
      return null;
    } catch (e) {
      print('❌ [PlacesAPI] getCityCoordinates error: $e');
      return null;
    }
  }

  /// Caută locații într-un oraș specific
  Future<List<Activity>> getPlacesInCity({
    required String query,
    required String cityName,
    required double lat,
    required double lon,
  }) async {
    // Căutăm cu rază mai mare pentru oraș
    return searchNearby(
      lat: lat,
      lon: lon,
      radius: 10000, // 10km pentru căutare în oraș
      query: query,
    );
  }

  /// Obține țara din coordonate folosind Nominatim
  Future<String?> getCountryFromCoordinates(double lat, double lon) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'lat': lat.toString(),
          'lon': lon.toString(),
          'format': 'json',
        },
        options: Options(headers: {
          'User-Agent': 'MyAtlasApp/1.0',
        }),
      );

      if (response.statusCode == 200) {
        final address = response.data['address'];
        return address?['country'];
      }
      return null;
    } catch (e) {
      print('❌ [PlacesAPI] getCountryFromCoordinates error: $e');
      return null;
    }
  }

  /// Mapează tipul OSM la tipul nostru de activitate
  String _mapType(String? osmType) {
    if (osmType == null) return 'other';
    
    final type = osmType.toLowerCase();
    if (type.contains('restaurant') || type.contains('cafe') || type.contains('bar') || type.contains('fast_food')) {
      return 'food';
    } else if (type.contains('museum')) {
      return 'museum';
    } else if (type.contains('hotel') || type.contains('hostel') || type.contains('motel')) {
      return 'hotel';
    } else if (type.contains('park') || type.contains('garden')) {
      return 'park';
    } else if (type.contains('church') || type.contains('castle') || type.contains('monument')) {
      return 'landmark';
    }
    return 'other';
  }
}

/// Instanță globală
final placesApiService = PlacesApiService();
