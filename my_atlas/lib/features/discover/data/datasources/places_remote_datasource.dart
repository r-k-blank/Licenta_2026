import '../../../../core/services/api_service.dart';
import '../models/place_model.dart';

class PlacesSearchResult {
  final List<PlaceModel> places;
  final Map<String, int> facetCounts;
  final int totalCount;

  const PlacesSearchResult({
    required this.places,
    required this.facetCounts,
    required this.totalCount,
  });
}

class PlacesRemoteDataSource {
  final ApiService _api = ApiService();

  Future<PlacesSearchResult> getNearbyPlaces({
    required double lat,
    required double lon,
    double radius = 1000,
    String? query,
    List<String> categories = const [],
    String sort = 'nearest',
    bool includeFacets = true,
  }) async {
    final queryParams = {
      'lat': lat.toString(),
      'lon': lon.toString(),
      'radius': radius.toString(),
      'extended': 'true',
      'sort': sort,
      'includeFacets': includeFacets.toString(),
      if (query != null && query.isNotEmpty) 'q': query,
      if (categories.isNotEmpty) 'categories': categories.join(','),
    };

    try {
      final response = await _api.get(
        '/places/search',
        queryParameters: queryParams,
      );

      if (response.statusCode == 200) {
        final data = response.data;

        // Compatibilitate: backend vechi poate întoarce listă simplă.
        if (data is List) {
          final places = data.map((json) => PlaceModel.fromJson(json)).toList();
          return PlacesSearchResult(
            places: places,
            facetCounts: _buildFacetsFromPlaces(places),
            totalCount: places.length,
          );
        }

        if (data is Map) {
          final mapData = Map<String, dynamic>.from(data as Map);
          final items = (mapData['items'] as List<dynamic>? ?? const []);
          final places = items.map((json) => PlaceModel.fromJson(json)).toList();

          final rawFacets = (mapData['facets'] as Map<String, dynamic>?) ?? const {};
          final facets = <String, int>{};
          for (final entry in rawFacets.entries) {
            final key = entry.key.toLowerCase();
            final value = entry.value;
            if (value is int) {
              facets[key] = value;
            } else if (value is num) {
              facets[key] = value.toInt();
            } else {
              facets[key] = int.tryParse(value?.toString() ?? '0') ?? 0;
            }
          }

          return PlacesSearchResult(
            places: places,
            facetCounts: facets,
            totalCount: (mapData['total'] as num?)?.toInt() ?? places.length,
          );
        }
      }

      throw Exception('Failed to load places: ${response.statusCode}');
    } catch (e) {
      print('🔌 [HTTP] EXCEPTION: $e');
      throw Exception('Network error: $e');
    }
  }

  Map<String, int> _buildFacetsFromPlaces(List<PlaceModel> places) {
    final facets = <String, int>{};
    for (final place in places) {
      final key = place.category.toLowerCase();
      facets[key] = (facets[key] ?? 0) + 1;
    }
    return facets;
  }

  // Geocoding - search city/place by name via backend
  Future<Map<String, double>?> searchCity(String query) async {
    try {
      final response = await _api.get(
        '/places/geocode',
        queryParameters: {'q': query, 'limit': '1'},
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
      print('🔌 [HTTP] Geocode EXCEPTION: $e');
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
      print('🔌 [HTTP] Reverse geocode EXCEPTION: $e');
    }
    // Fallback: Hardcode for Moldova since that's the only OSM data we have
    if (lat >= 45.5 && lat <= 48.5 && lon >= 27.0 && lon <= 30.5) {
      return 'Moldova';
    }
    return null;
  }
}
