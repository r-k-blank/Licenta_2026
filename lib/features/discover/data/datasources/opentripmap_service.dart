import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../../trips/domain/entities/activity.dart';

class OpenTripMapService {
  final String _apiKey = dotenv.env['OPENTRIPMAP_API_KEY'] ?? '';
  final String _otmBaseUrl = 'https://api.opentripmap.com/0.1/en';

  // 1. Obține Granițele
  Future<Map<String, dynamic>?> getCountryDetails(double lat, double lon) async {
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lon&format=json&polygon_geojson=1&zoom=0'
    );

    try {
      final response = await http.get(url, headers: {
        'User-Agent': 'AtlasApp_LicenseProject/1.0'
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['address'] != null && data['address']['country'] != null) {
          return {
            'name': data['address']['country'],
            'geometry': data['geojson'],
            'bbox': data['boundingbox'],
          };
        }
      }
    } catch (e) {
      print("❌ Eroare Nominatim: $e");
    }
    return null;
  }

  // 2. Obține Atracții (FIXAT)
  Future<List<Activity>> getTouristPlaces(double lat, double lon) async {
    // Folosim 'geojson' explicit ca să știm sigur ce primim
    final url = '$_otmBaseUrl/places/radius?radius=10000&lon=$lon&lat=$lat&kinds=interesting_places&rate=2&format=geojson&limit=50&apikey=$_apiKey';
    
    try {
       print("🔍 [OpenTripMap] Request URL: $url");
       final response = await http.get(Uri.parse(url));
       
       if (response.statusCode == 200) {
         final dynamic decodedData = json.decode(response.body);

         // CAZ 1: GeoJSON (FeatureCollection) - Cel mai probabil
         if (decodedData is Map<String, dynamic> && decodedData.containsKey('features')) {
            final List features = decodedData['features'];
            print("✅ [OpenTripMap] Am găsit ${features.length} locuri (GeoJSON).");
            
            return features.map((item) {
              final props = item['properties'];
              final geometry = item['geometry'];
              
              if (props['name'] == null || props['name'].toString().isEmpty) return null;

              return Activity(
                id: props['xid'] ?? item['id'] ?? DateTime.now().toString(),
                title: props['name'],
                time: DateTime.now(),
                type: _mapKindsToType(props['kinds'] ?? ''),
                // În GeoJSON coordonatele sunt [lon, lat]
                latitude: (geometry['coordinates'][1] as num).toDouble(),
                longitude: (geometry['coordinates'][0] as num).toDouble(),
              );
            }).whereType<Activity>().toList();
         } 
         // CAZ 2: Listă simplă (format=json vechi)
         else if (decodedData is List) {
            print("✅ [OpenTripMap] Am găsit ${decodedData.length} locuri (List).");
            return decodedData.map((item) {
              if (item['name'] == null) return null;
              return Activity(
                id: item['xid'] ?? '',
                title: item['name'],
                time: DateTime.now(),
                type: _mapKindsToType(item['kinds'] ?? ''),
                latitude: (item['point']['lat'] as num).toDouble(),
                longitude: (item['point']['lon'] as num).toDouble(),
              );
            }).whereType<Activity>().toList();
         }
         // CAZ 3: Eroare de la API
         else if (decodedData is Map && decodedData.containsKey('error')) {
            print("❌ [OpenTripMap] API Error: ${decodedData['error']}");
         }
       } else {
         print("❌ [OpenTripMap] HTTP Error: ${response.statusCode}");
       }
    } catch(e) { 
      print("❌ [OpenTripMap] Exception: $e"); 
    }
    return [];
  }

  String _mapKindsToType(String kinds) {
    if (kinds.contains('museum')) return 'museum';
    if (kinds.contains('foods') || kinds.contains('restaurants')) return 'food';
    if (kinds.contains('accomodation')) return 'hotel';
    if (kinds.contains('park') || kinds.contains('nature')) return 'park';
    return 'other';
  }
}