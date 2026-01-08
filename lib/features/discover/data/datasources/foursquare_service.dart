import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../../trips/domain/entities/activity.dart';

class FoursquareService {
  final String _apiKey = dotenv.env['FOURSQUARE_API_KEY'] ?? '';
  final String _baseUrl = 'https://api.foursquare.com/v3/places';

  // 1. Căutăm locuri dintr-un oraș (Search)
  Future<List<Activity>> getPlaces(String cityName, {String category = '16000'}) async {
    // category 16000 = Landmarks and Outdoors (atracții turistice)
    // category 13000 = Dining and Drinking (mâncare)
    
    final url = Uri.parse('$_baseUrl/search?near=$cityName&categories=$category&limit=15&fields=fsq_id,name,geocodes,categories,rating,photos');

    try {
      final response = await http.get(url, headers: {
        'Authorization': _apiKey,
        'Accept': 'application/json',
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List results = data['results'];

        return results.map((item) {
          // Extragem coordonatele
          final lat = item['geocodes']['main']['latitude']?.toDouble() ?? 0.0;
          final lon = item['geocodes']['main']['longitude']?.toDouble() ?? 0.0;

          return Activity(
            id: item['fsq_id'],
            title: item['name'],
            time: DateTime.now(),
            type: _mapCategory(item['categories']),
            latitude: lat,
            longitude: lon,
          );
        }).toList();
      } else {
        print("❌ Eroare Foursquare: ${response.body}");
        return [];
      }
    } catch (e) {
      print("❌ Eroare rețea Foursquare: $e");
      return [];
    }
  }

  String _mapCategory(List categories) {
    if (categories.isEmpty) return 'other';
    final name = categories[0]['name'].toString().toLowerCase();
    if (name.contains('museum') || name.contains('historic')) return 'museum';
    if (name.contains('restaurant') || name.contains('food')) return 'food';
    if (name.contains('hotel')) return 'hotel';
    return 'other';
  }
}