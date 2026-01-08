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
    // Căutăm categorii generale ca să fim siguri că găsim ceva oriunde
    const queries = ["food", "museum", "park", "hotel", "landmark"];
    List<Activity> allPlaces = [];

    // Facem request-uri paralele pentru fiecare categorie ca să fie mai rapid
    // Mapbox Geocoding API caută după cuvânt cheie
    for (String query in queries) {
      final url =
          '$_baseUrl/$query.json?proximity=$lon,$lat&limit=5&types=poi&access_token=$_accessToken';

      try {
        final response = await http.get(Uri.parse(url));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final features = data['features'] as List;

          final places = features.map((item) {
            final center = item['center'];
            // Identificăm tipul din proprietăți sau din query
            String type = 'other';
            final categories = (item['properties']['category'] ?? '')
                .toString()
                .toLowerCase();

            if (categories.contains('museum') || query == 'museum')
              type = 'museum';
            else if (categories.contains('food') ||
                categories.contains('restaurant') ||
                query == 'food')
              type = 'food';
            else if (categories.contains('park') || query == 'park')
              type = 'park';
            else if (categories.contains('hotel') || query == 'hotel')
              type = 'hotel';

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
        }
      } catch (e) {
        print("Eroare Mapbox pentru $query: $e");
      }
    }

    // Eliminăm duplicatele (dacă un loc apare la 2 categorii)
    final uniquePlaces = <String, Activity>{};
    for (var place in allPlaces) {
      uniquePlaces[place.id] = place;
    }

    print("✅ [Mapbox] Găsite ${uniquePlaces.length} locuri în jurul tău.");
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
