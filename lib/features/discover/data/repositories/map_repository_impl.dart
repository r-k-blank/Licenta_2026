import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../features/social/data/repositories/post_repository.dart';
import '../../../../features/discover/data/datasources/places_remote_datasource.dart';
import '../../domain/entities/map_item.dart';
import '../../domain/repositories/map_repository.dart';

class MapRepositoryImpl implements MapRepository {
  final PostRepository _postRepository;
  final PlacesRemoteDataSource _placesService = PlacesRemoteDataSource();
  
  // Cache
  final Set<MapItemPlace> _cachedPlaces = {};
  List<MapItemPost>? _cachedPosts;

  MapRepositoryImpl({
    PostRepository? postRepository,
  }) : _postRepository = postRepository ?? PostRepository();

  @override
  Future<List<MapItem>> getMapItems({
    required LatLngBounds bounds,
    required double zoom,
  }) async {
    final List<MapItem> combinedItems = [];

    // 1. Postări Useri (Logic: Apar doar dacă dai puțin zoom, ex: > 6.0)
    if (zoom > 6.0) {
      if (_cachedPosts == null) {
        final posts = await _postRepository.getTrendingFeed(); 
        
        _cachedPosts = posts
            .where((p) => p.items.isNotEmpty && p.items.first.latitude != 0)
            .map((p) => MapItemPost(post: p))
            .toList();
      }

      final visiblePosts = _cachedPosts!.where((item) {
        return bounds.contains(item.location);
      }).toList();
      
      combinedItems.addAll(visiblePosts);
    }

    // 2. Locuri din Backend-ul Nostru (ATLAS) - Prioritate 1
    if (zoom >= 13.0) {
      try {
        print("🗺️ [ATLAS] Fetching local places from backend..."); 
        print("🗺️ [ATLAS] Center: ${bounds.center.latitude.toStringAsFixed(5)}, ${bounds.center.longitude.toStringAsFixed(5)}");
        
        final double radius = zoom >= 15 ? 1000 : (zoom >= 14 ? 1500 : 2000);
        
        final places = await _placesService.getNearbyPlaces(
          lat: bounds.center.latitude,
          lon: bounds.center.longitude,
          radius: radius, 
        );
        print("✅ [ATLAS] Success: ${places.length} places found (radius: ${radius}m)");

        final newItems = places.map((place) => MapItemPlace(place: place)).toList();
        
        combinedItems.addAll(newItems);
      } catch (e, stackTrace) {
        print("❌ [ATLAS] ERROR fetching from backend: $e");
        print("Stack trace: $stackTrace");
        if (_cachedPlaces.isNotEmpty) {
          combinedItems.addAll(_cachedPlaces);
        }
      }
    } else {
      print("ℹ️ [ATLAS] Zoom too low ($zoom) to fetch local places (need >= 13.0)");
      if (_cachedPlaces.isNotEmpty) {
        final visiblePlaces = _cachedPlaces.where((item) {
          return bounds.contains(item.location);
        }).toList();
        combinedItems.addAll(visiblePlaces);
      }
    }

    return combinedItems;
  }

  @override
  void clearCache() {
    _cachedPlaces.clear();
    _cachedPosts = null;
    print("🧹 [ATLAS] Cache cleared");
  }

  @override
  Future<LatLng?> searchCity(String query) async {
    // Use local backend for geocoding (via OSM data in PostgreSQL)
    final backendResult = await _placesService.searchCity(query);
    if (backendResult != null) {
      return LatLng(backendResult['lat']!, backendResult['lon']!);
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> getCountryDetails(double lat, double lon) async {
    // Not implemented - can add backend endpoint if needed
    return null;
  }
}