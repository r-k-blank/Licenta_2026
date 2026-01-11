import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../features/social/data/repositories/post_repository.dart';
import '../../../../features/discover/data/datasources/mapbox_service.dart';
import '../../../../features/discover/data/datasources/places_remote_datasource.dart'; // Import nou
import '../../domain/entities/map_item.dart';
import '../../domain/repositories/map_repository.dart';
import '../../data/datasources/opentripmap_service.dart';

class MapRepositoryImpl implements MapRepository {
  final MapboxService _mapboxService;
  final PostRepository _postRepository;
  final OpenTripMapService _otmService = OpenTripMapService();
  final PlacesRemoteDataSource _placesService = PlacesRemoteDataSource();
  
  // Cache
  final Set<MapItemPoi> _cachedPois = {};
  final Set<MapItemPlace> _cachedPlaces = {}; // Cache pentru locuri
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

    // 1. Postări Useri (Logic: Apar doar dacă dai puțin zoom, ex: > 6.0)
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

    // 2. Locuri din Backend-ul Nostru (ATLAS) - Prioritate 1
    // Încărcăm de la Zoom 13 în sus (când suntem aproape de stradă)
    if (zoom >= 13.0) {
      try {
        print("🗺️ [ATLAS] Fetching local places from backend..."); 
        print("🗺️ [ATLAS] Center: ${bounds.center.latitude.toStringAsFixed(5)}, ${bounds.center.longitude.toStringAsFixed(5)}");
        
        // Calculăm raza bazată pe zoom - cu cât zoom-ul e mai mare, raza e mai mică
        final double radius = zoom >= 15 ? 1000 : (zoom >= 14 ? 1500 : 2000);
        
        final places = await _placesService.getNearbyPlaces(
          lat: bounds.center.latitude,
          lon: bounds.center.longitude,
          radius: radius, 
        );
        print("✅ [ATLAS] Success: ${places.length} places found (radius: ${radius}m)");

        // IMPORTANT: Înlocuim complet locurile vechi cu cele noi
        // Nu mai folosim cache pentru locuri - vrem mereu date proaspete!
        final newItems = places.map((place) => MapItemPlace(place: place)).toList();
        
        combinedItems.addAll(newItems);
      } catch (e, stackTrace) {
        print("❌ [ATLAS] ERROR fetching from backend: $e");
        print("Stack trace: $stackTrace");
        // În caz de eroare, arătăm ce avem în cache
        if (_cachedPlaces.isNotEmpty) {
          combinedItems.addAll(_cachedPlaces);
        }
      }
    } else {
      print("ℹ️ [ATLAS] Zoom too low ($zoom) to fetch local places (need >= 13.0)");
      // Dacă avem cache și zoom-ul scade, tot le afișăm
      if (_cachedPlaces.isNotEmpty) {
        final visiblePlaces = _cachedPlaces.where((item) {
          return bounds.contains(item.location);
        }).toList();
        combinedItems.addAll(visiblePlaces);
      }
    }

    // 3. POI - LOCURI (Mapbox/OTM) - Fallback / Extra
    // Putem păstra sau scoate asta. Momentan le lăsăm.
    if (zoom > 10.0) {
      // ... Logica veche Mapbox dacă e necesară ...
    }

    return combinedItems;
  }

  @override
  void clearCache() {
    _cachedPois.clear();
    _cachedPlaces.clear();
    _cachedPosts = null;
    print("🧹 [ATLAS] Cache cleared");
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