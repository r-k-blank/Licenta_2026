import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../features/social/data/repositories/post_repository.dart';
import '../../../../features/discover/data/datasources/mapbox_service.dart';
import '../../domain/entities/map_item.dart';
import '../../domain/repositories/map_repository.dart';
import '../../data/datasources/opentripmap_service.dart'; // Import necesar

class MapRepositoryImpl implements MapRepository {
  final MapboxService _mapboxService;
  final PostRepository _postRepository;
  final OpenTripMapService _otmService = OpenTripMapService();

  // Cache
  final Set<MapItemPoi> _cachedPois = {};
  List<MapItemPost>? _cachedPosts;

  MapRepositoryImpl({
    MapboxService? mapboxService,
    PostRepository? postRepository,
  })  : _mapboxService = mapboxService ?? MapboxService(),
        _postRepository = postRepository ?? PostRepository();

  @override
  Future<List<MapItem>> getMapItems({
    required LatLngBounds bounds,
    required double zoom,
  }) async {
    final List<MapItem> combinedItems = [];

    // 1. POSTĂRI USERI (Logic: Apar doar dacă dai puțin zoom, ex: > 4.0)
    if (zoom > 6.0) {
      if (_cachedPosts == null) {
        // Luăm postările (deja filtrate pentru privacy în PostRepository)
        final posts = await _postRepository.getTrendingFeed(); 
        
        _cachedPosts = posts
            .where((p) => p.items.isNotEmpty && p.items.first.latitude != 0)
            .map((p) => MapItemPost(post: p))
            .toList();
      }

      // Filtrăm doar ce e vizibil pe ecran
      final visiblePosts = _cachedPosts!.where((item) {
        return bounds.contains(item.location);
      }).toList();
      
      combinedItems.addAll(visiblePosts);
      
    }

    // 2. POI - LOCURI (Mapbox)
    // 👇 MODIFICARE: Încărcăm de la Zoom 8 (era 10), deci apar mai repede
    if (zoom > 7.0) {
      try {
        final center = bounds.center;
        
        // Fetch API (cu cache intern în repo)
        // Verificăm dacă centrul e departe de punctele deja știute, 
        // dar pentru simplitate aici ne bazăm pe un set unic.
        final activities = await _mapboxService.getPlacesAround(
          center.latitude, 
          center.longitude,
        );

        final newPois = activities.map((a) => MapItemPoi(poi: a));
        _cachedPois.addAll(newPois);

      } catch (e) {
        print("⚠️ Eroare fetch POI: $e");
      }

      final visiblePois = _cachedPois.where((item) {
        return bounds.contains(item.location);
      });
      
      combinedItems.addAll(visiblePois);
    }

    return combinedItems;
  }

  @override
  void clearCache() {
    _cachedPois.clear();
    _cachedPosts = null;
  }

  @override
  Future<LatLng?> searchCity(String query) async {
    final result = await _mapboxService.getCityCoordinates(query);
    if (result != null) {
      return LatLng(result['lat']!, result['lon']!);
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> getCountryDetails(double lat, double lon) async {
    try {
      return await _otmService.getCountryDetails(lat, lon);
    } catch (e) {
      return null;
    }
  }
}