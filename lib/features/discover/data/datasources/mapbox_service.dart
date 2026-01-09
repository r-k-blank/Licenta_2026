import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../../trips/domain/entities/activity.dart';

class MapboxService {
  // ⚠️ Verifică să fie cheia ta corectă aici (cea care începe cu pk.)
  final String _accessToken = dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '';
  final String _baseUrl = 'https://api.mapbox.com/geocoding/v5/mapbox.places';

  // 1. Căutare Coordonate Oraș (Pentru Search Bar)
  Future<Map<String, double>?> getCityCoordinates(String city) async {
    final urlString =
        '$_baseUrl/${Uri.encodeComponent(city)}.json?types=place,country&limit=1&access_token=$_accessToken';
    try {
      final response = await http.get(Uri.parse(urlString));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final features = data['features'] as List;
        if (features.isNotEmpty) {
          final center = features[0]['center'];
          return {'lon': center[0], 'lat': center[1]};
        }
      }
    } catch (e) {
      print("Error Mapbox City: $e");
    }
    return null;
  }

  Future<String?> getCountryFromCoordinates(double lat, double lon) async {
    final url =
        '$_baseUrl/$lon,$lat.json?types=country&access_token=$_accessToken';
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final features = data['features'] as List;
        if (features.isNotEmpty) {
          // Returnează numele țării (ex: "France", "Romania")
          return features[0]['text'];
        }
      }
    } catch (e) {
      print("Error Mapbox Country: $e");
    }
    return null; // Dacă e în ocean sau eroare
  }

  // 2. Căutare Locuri în Jurul Tău (POIs - Points of Interest)
  // Asta va înlocui OpenTripMap
  Future<List<Activity>> getPlacesAround(double lat, double lon) async {
    // Lista simplificată pentru a testa (fără "landmark" care uneori dă erori)
    const queries = ["museum", "restaurant", "hotel", "park"]; 
    List<Activity> allPlaces = [];

    print("🔍 [Mapbox] Caut POI-uri la: $lat, $lon");

    for (String query in queries) {
      // Adăugăm &limit=10 pentru a primi mai multe rezultate
      final url =
          '$_baseUrl/$query.json?proximity=$lon,$lat&limit=500&access_token=$_accessToken';

      try {
        final response = await http.get(Uri.parse(url));
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final features = data['features'] as List;

          print("✅ [Mapbox] Query '$query': ${features.length} rezultate.");

          final places = features.map((item) {
            final center = item['center'];
            // Mapare tipuri
            String type = 'other';
            final category = (item['properties']['category'] ?? '').toString().toLowerCase();
            
            if (query == 'museum' || category.contains('museum')) type = 'museum';
            else if (query == 'restaurant' || category.contains('food')) type = 'food';
            else if (query == 'park') type = 'park';
            else if (query == 'hotel') type = 'hotel';

            return Activity(
              id: item['id'],
              title: item['text'] ?? item['place_name'].split(',')[0],
              time: DateTime.now(),
              type: type,
              latitude: center[1].toDouble(),
              longitude: center[0].toDouble(),
            );
          }).toList();

          allPlaces.addAll(places);
        } else {
          print("❌ [Mapbox] Eroare HTTP ${response.statusCode}: ${response.body}");
        }
      } catch (e) {
        print("❌ [Mapbox] Exception pentru $query: $e");
      }
    }

    // Eliminare duplicate
    final uniquePlaces = <String, Activity>{};
    for (var place in allPlaces) {
      uniquePlaces[place.id] = place;
    }

    print("🏁 [Mapbox] Total POI unice găsite: ${uniquePlaces.length}");
    return uniquePlaces.values.toList();
  }

  Future<List<Activity>> getPlaces({
    required String query, // ex: "museum"
    required String cityName, // Nu îl mai folosim în URL, doar pentru debug
    required double lat,
    required double lon,
  }) async {
    // 👇 CURĂȚĂM QUERIES
    final cleanQuery = query.trim();

    // 💡 STRATEGIA SIMPLĂ: Căutăm "museum" lângă coordonate.
    // Am scos "types=poi" ca să primim ORICE rezultat relevant.
    print("🔍 [Mapbox] Caut '$cleanQuery' lângă $lat, $lon");

    final urlString =
        '$_baseUrl/${Uri.encodeComponent(cleanQuery)}.json'
        '?access_token=$_accessToken'
        '&limit=10'
        '&proximity=$lon,$lat';

    try {
      final response = await http.get(Uri.parse(urlString));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final features = data['features'] as List;
        print("✅ [Mapbox] Am găsit ${features.length} locuri.");

        return features.map((item) {
          final center = item['center'];

          String type = 'other';
          final category =
              item['properties']['category']?.toString().toLowerCase() ?? '';

          if (cleanQuery.contains('museum') || category.contains('museum'))
            type = 'museum';
          else if (cleanQuery.contains('restaurant') ||
              category.contains('food'))
            type = 'food';
          else if (cleanQuery.contains('hotel') || category.contains('hotel'))
            type = 'hotel';
          else if (cleanQuery.contains('park') || category.contains('park'))
            type = 'park';

          return Activity(
            id: item['id'],
            title: item['text'] ?? item['place_name'].split(',')[0],
            time: DateTime.now(),
            type: type,
            latitude: center[1].toDouble(),
            longitude: center[0].toDouble(),
          );
        }).toList();
      } else {
        print("❌ [Mapbox] Eroare Server Places: ${response.body}");
      }
    } catch (e) {
      print("❌ [Mapbox] Eroare Try/Catch Places: $e");
    }
    return [];
  }
}
