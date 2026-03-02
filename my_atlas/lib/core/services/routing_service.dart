import 'dart:convert';
import 'dart:math';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'offline_service.dart';
import 'connectivity_service.dart';

class RoutingService {
  // Folosim serverul local OSRM (mult mai rapid și fără limite)
  // Pentru Android Emulator: 10.0.2.2
  // Pentru Device Fizic: IP-ul PC-ului tău (ex: 192.168.1.7)
  final String _baseUrl = 'http://192.168.1.7:5001';

  /// Obține ruta între puncte (în ordinea dată)
  Future<List<LatLng>> getRoute(List<LatLng> points) async {
    if (points.length < 2) return [];

    // Construim URL-ul: lon,lat;lon,lat;...
    final coordinates = points
        .map((p) => '${p.longitude},${p.latitude}')
        .join(';');

    final url = Uri.parse('$_baseUrl/route/v1/driving/$coordinates?overview=full&geometries=geojson');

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

  /// Obține ruta de la un punct la altul (with offline support)
  Future<RouteInfo?> getRouteInfo(LatLng from, LatLng to) async {
    // First, try cached route if offline
    final isOnline = ConnectivityService.instance.isOnline;
    
    if (!isOnline) {
      // Try exact cached route first
      var cached = await OfflineService.instance.getCachedRoute(from, to);
      if (cached != null) {
        print('📍 Using exact cached route');
        return RouteInfo(
          points: cached.points,
          distanceMeters: cached.distance,
          durationSeconds: cached.duration,
        );
      }
      
      // Try to find a cached route TO the destination (from any nearby activity)
      cached = await OfflineService.instance.getCachedRouteToDestination(to);
      if (cached != null) {
        print('📍 Using cached route to destination (adjusted start)');
        // Prepend current position to the cached route
        final adjustedPoints = [from, ...cached.points];
        return RouteInfo(
          points: adjustedPoints,
          distanceMeters: cached.distance + _haversineDistance(from, cached.points.first),
          durationSeconds: cached.duration + (_haversineDistance(from, cached.points.first) / 14),
        );
      }
      
      // If offline and no cache, return straight line estimate
      print('📍 No cached route, using straight line');
      return _estimateRoute(from, to);
    }
    
    // Online: fetch from OSRM
    final coordinates = '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
    final url = Uri.parse('$_baseUrl/route/v1/foot/$coordinates?overview=full&geometries=geojson');

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final routes = data['routes'] as List;
        
        if (routes.isNotEmpty) {
          final route = routes[0];
          final geometry = route['geometry'];
          final coordinates = geometry['coordinates'] as List;
          
          final points = coordinates.map((coord) {
            return LatLng(coord[1].toDouble(), coord[0].toDouble());
          }).toList();

          return RouteInfo(
            points: points,
            distanceMeters: (route['distance'] as num).toDouble(),
            durationSeconds: (route['duration'] as num).toDouble(),
          );
        }
      }
      return null;
    } catch (e) {
      print("Eroare la rutare: $e");
      // Try cached on error
      final cached = await OfflineService.instance.getCachedRoute(from, to);
      if (cached != null) {
        return RouteInfo(
          points: cached.points,
          distanceMeters: cached.distance,
          durationSeconds: cached.duration,
        );
      }
      return _estimateRoute(from, to);
    }
  }
  
  /// Estimate route when offline (straight line)
  RouteInfo _estimateRoute(LatLng from, LatLng to) {
    final distance = _haversineDistance(from, to);
    // Estimate 50 km/h average walking/driving speed
    final duration = distance / 14; // ~50km/h in m/s
    
    return RouteInfo(
      points: [from, to], // Straight line
      distanceMeters: distance,
      durationSeconds: duration,
    );
  }
  
  double _haversineDistance(LatLng a, LatLng b) {
    const earthRadius = 6371000; // meters
    final lat1 = a.latitude * pi / 180;
    final lat2 = b.latitude * pi / 180;
    final dLat = (b.latitude - a.latitude) * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;
    
    final hav = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(hav), sqrt(1 - hav));
    
    return earthRadius * c;
  }

  /// Optimizează ordinea punctelor pentru drum minim (Nearest Neighbor Algorithm)
  /// Returnează indicii în ordinea optimă
  List<int> optimizeRouteOrder(List<LatLng> points, {LatLng? startFrom}) {
    if (points.length <= 2) {
      return List.generate(points.length, (i) => i);
    }

    final visited = <int>{};
    final order = <int>[];
    
    // Calculăm distanțele folosind Haversine (mai precisă pentru coordonate geografice)
    double calculateDistance(LatLng a, LatLng b) {
      const earthRadius = 6371000; // metri
      final lat1 = a.latitude * pi / 180;
      final lat2 = b.latitude * pi / 180;
      final dLat = (b.latitude - a.latitude) * pi / 180;
      final dLon = (b.longitude - a.longitude) * pi / 180;
      
      final hav = sin(dLat / 2) * sin(dLat / 2) +
          cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
      final c = 2 * atan2(sqrt(hav), sqrt(1 - hav));
      
      return earthRadius * c;
    }

    // Dacă avem punct de start (poziția curentă), găsim cel mai apropiat punct
    LatLng currentPos;
    if (startFrom != null) {
      currentPos = startFrom;
    } else {
      // Altfel, începem cu primul punct
      currentPos = points[0];
      visited.add(0);
      order.add(0);
    }

    // Nearest Neighbor: alegem mereu punctul nevizitat cel mai apropiat
    while (visited.length < points.length) {
      double minDist = double.infinity;
      int nearestIdx = -1;

      for (int i = 0; i < points.length; i++) {
        if (visited.contains(i)) continue;
        
        final dist = calculateDistance(currentPos, points[i]);
        if (dist < minDist) {
          minDist = dist;
          nearestIdx = i;
        }
      }

      if (nearestIdx != -1) {
        visited.add(nearestIdx);
        order.add(nearestIdx);
        currentPos = points[nearestIdx];
      }
    }

    return order;
  }

  /// Grupează punctele pe zile pentru a minimiza distanțele în fiecare zi
  /// Returnează o hartă: dayIndex -> lista de indici optimizați
  Map<int, List<int>> groupAndOptimizeByDay(
    List<LatLng> points,
    List<int> dayIndices, // dayIndex pentru fiecare punct
    int totalDays,
  ) {
    final result = <int, List<int>>{};
    
    for (int day = 0; day < totalDays; day++) {
      // Colectăm punctele pentru această zi
      final dayPoints = <int>[];
      final dayLatLngs = <LatLng>[];
      
      for (int i = 0; i < points.length; i++) {
        if (dayIndices[i] == day) {
          dayPoints.add(i);
          dayLatLngs.add(points[i]);
        }
      }
      
      if (dayLatLngs.isEmpty) {
        result[day] = [];
        continue;
      }
      
      // Optimizăm ordinea pentru această zi
      final optimizedOrder = optimizeRouteOrder(dayLatLngs);
      result[day] = optimizedOrder.map((i) => dayPoints[i]).toList();
    }
    
    return result;
  }

  /// Redistribuie activitățile pe zile bazat pe proximitate geografică
  /// Folosit când AI-ul pune activități depărtate în aceeași zi
  List<int> redistributeByProximity(
    List<LatLng> points,
    int totalDays,
    int maxActivitiesPerDay,
  ) {
    if (points.isEmpty) return [];
    if (totalDays <= 0) totalDays = 1;
    
    // Prima dată, optimizăm ordinea completă
    final optimizedOrder = optimizeRouteOrder(points);
    
    // Apoi distribuim uniform pe zile
    final activitiesPerDay = (points.length / totalDays).ceil();
    final result = List<int>.filled(points.length, 0);
    
    for (int i = 0; i < optimizedOrder.length; i++) {
      final originalIndex = optimizedOrder[i];
      final dayIndex = (i / activitiesPerDay).floor().clamp(0, totalDays - 1);
      result[originalIndex] = dayIndex;
    }
    
    return result;
  }
}

/// Informații despre o rută
class RouteInfo {
  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;

  RouteInfo({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  String get formattedDuration {
    final minutes = (durationSeconds / 60).round();
    if (minutes < 60) {
      return '$minutes min';
    }
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return '$hours h ${mins > 0 ? '$mins min' : ''}';
  }
}

