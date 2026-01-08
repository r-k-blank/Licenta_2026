import 'dart:convert';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

class RoutingService {
  // Folosim API-ul public OSRM (Gratuit, dar nu abuza de el)
  final String _baseUrl = 'http://router.project-osrm.org/route/v1/driving';

  Future<List<LatLng>> getRoute(List<LatLng> points) async {
    if (points.length < 2) return [];

    // Construim URL-ul: lon,lat;lon,lat;...
    final coordinates = points
        .map((p) => '${p.longitude},${p.latitude}')
        .join(';');

    final url = Uri.parse('$_baseUrl/$coordinates?overview=full&geometries=geojson');

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final routes = data['routes'] as List;
        
        if (routes.isNotEmpty) {
          final geometry = routes[0]['geometry'];
          final coordinates = geometry['coordinates'] as List;

          // Convertim răspunsul [lon, lat] în LatLng(lat, lon)
          return coordinates.map((coord) {
            return LatLng(coord[1].toDouble(), coord[0].toDouble());
          }).toList();
        }
      }
      return [];
    } catch (e) {
      print("Eroare la rutare: $e");
      return [];
    }
  }
}
