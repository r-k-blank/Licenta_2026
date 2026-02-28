import 'package:flutter_map/flutter_map.dart'; // Pentru LatLngBounds
import 'package:latlong2/latlong.dart';
import '../entities/map_item.dart';

enum DiscoverSourceMode { mixed, poiOnly, postsOnly }

enum DiscoverSortMode { nearest, popular }

class MapItemsResult {
  final List<MapItem> items;
  final Map<String, int> poiFacetCounts;
  final int totalPoiCount;
  final int totalPostCount;

  const MapItemsResult({
    required this.items,
    required this.poiFacetCounts,
    required this.totalPoiCount,
    required this.totalPostCount,
  });
}

abstract class MapRepository {
  /// Returnează o listă combinată de Postări și POI-uri relevante pentru zona vizibilă.
  /// [bounds]: Colțul Stânga-Sus și Dreapta-Jos al ecranului.
  /// [zoom]: Nivelul curent de zoom (pentru a decide dacă încărcăm POI).
  Future<MapItemsResult> getMapItems({
    required LatLngBounds bounds,
    required double zoom,
    required DiscoverSourceMode sourceMode,
    required DiscoverSortMode sortMode,
    List<String> selectedPoiCategories = const [],
  });

  /// Șterge cache-ul local (ex: la Logout).
  void clearCache();
  Future<LatLng?> searchCity(String query);
  Future<Map<String, dynamic>?> getCountryDetails(double lat, double lon);
}
