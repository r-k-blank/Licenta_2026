import 'package:flutter_map/flutter_map.dart'; // Pentru LatLngBounds
import 'package:latlong2/latlong.dart';
import '../entities/map_item.dart';

abstract class MapRepository {
  /// Returnează o listă combinată de Postări și POI-uri relevante pentru zona vizibilă.
  /// [bounds]: Colțul Stânga-Sus și Dreapta-Jos al ecranului.
  /// [zoom]: Nivelul curent de zoom (pentru a decide dacă încărcăm POI).
  Future<List<MapItem>> getMapItems({
    required LatLngBounds bounds,
    required double zoom,
  });

  /// Șterge cache-ul local (ex: la Logout).
  void clearCache();
  Future<LatLng?> searchCity(String query);
  Future<Map<String, dynamic>?> getCountryDetails(double lat, double lon);
}