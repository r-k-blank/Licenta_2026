import '../../../../core/services/api_service.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/activity.dart';

/// Service pentru interacțiunea cu API-ul de trips
class TripApiService {
  final ApiService _api = ApiService();

  // ===== TRIPS =====

  Future<List<Trip>> getTrips() async {
    try {
      final response = await _api.get('/trips');
      final data = response.data;
      
      if (data is List) {
        return data.map((t) => _parseTrip(t)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [TripApi] Error getting trips: $e');
      return [];
    }
  }

  Future<Trip?> getTrip(String tripId) async {
    try {
      final response = await _api.get('/trips/$tripId');
      final data = response.data;
      
      if (data != null && data['id'] != null) {
        return _parseTrip(data);
      }
      return null;
    } catch (e) {
      print('❌ [TripApi] Error getting trip: $e');
      return null;
    }
  }

  Future<Trip?> createTrip({
    required String title,
    required DateTime startDate,
    double budget = 0,
    String? imageUrl,
  }) async {
    try {
      final response = await _api.post('/trips', data: {
        'title': title,
        'startDate': startDate.toIso8601String(),
        'budget': budget,
        if (imageUrl != null) 'imageUrl': imageUrl,
      });
      
      final data = response.data;
      if (data != null && data['id'] != null) {
        return _parseTrip(data);
      }
      return null;
    } catch (e) {
      print('❌ [TripApi] Error creating trip: $e');
      return null;
    }
  }

  Future<Trip?> updateTrip(String tripId, {
    String? title,
    DateTime? startDate,
    double? budget,
    String? imageUrl,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (title != null) body['title'] = title;
      if (startDate != null) body['startDate'] = startDate.toIso8601String();
      if (budget != null) body['budget'] = budget;
      if (imageUrl != null) body['imageUrl'] = imageUrl;

      final response = await _api.patch('/trips/$tripId', data: body);
      final data = response.data;
      
      if (data != null && data['id'] != null) {
        return _parseTrip(data);
      }
      return null;
    } catch (e) {
      print('❌ [TripApi] Error updating trip: $e');
      return null;
    }
  }

  Future<bool> deleteTrip(String tripId) async {
    try {
      final response = await _api.delete('/trips/$tripId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [TripApi] Error deleting trip: $e');
      return false;
    }
  }

  // ===== ACTIVITIES =====

  Future<List<Activity>> getActivities(String tripId) async {
    try {
      final response = await _api.get('/trips/$tripId/activities');
      final data = response.data;
      
      if (data is List) {
        return data.map((a) => _parseActivity(a)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [TripApi] Error getting activities: $e');
      return [];
    }
  }

  Future<Activity?> addActivity(String tripId, {
    required String title,
    String? description,
    required DateTime time,
    String type = 'other',
    double latitude = 0,
    double longitude = 0,
    String? imageUrl,
  }) async {
    try {
      print('📤 [TripApi] Adding activity: $title to trip $tripId');
      print('   Type: $type, Lat: $latitude, Lng: $longitude');
      
      // Trimitem data fără timezone pentru a păstra ora exactă
      final localTime = DateTime(time.year, time.month, time.day, time.hour, time.minute, time.second);
      
      final response = await _api.post('/trips/$tripId/activities', data: {
        'title': title,
        'description': description,
        'time': localTime.toIso8601String().replaceAll('Z', ''),
        'type': type,
        'latitude': latitude,
        'longitude': longitude,
        if (imageUrl != null) 'imageUrl': imageUrl,
      });
      
      final data = response.data;
      print('📥 [TripApi] Response: $data');
      
      if (data != null && data['id'] != null) {
        return _parseActivity(data);
      }
      return null;
    } catch (e) {
      print('❌ [TripApi] Error adding activity: $e');
      return null;
    }
  }

  Future<Activity?> updateActivity(String activityId, {
    String? title,
    String? description,
    DateTime? time,
    double? latitude,
    double? longitude,
    String? imageUrl,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (title != null) body['title'] = title;
      if (description != null) body['description'] = description;
      if (time != null) {
        // Trimitem data fără timezone pentru a păstra ora exactă
        // Format: 2024-02-02T17:20:00.000
        final localTime = DateTime(time.year, time.month, time.day, time.hour, time.minute, time.second);
        body['time'] = localTime.toIso8601String().replaceAll('Z', '');
      }
      if (latitude != null) body['latitude'] = latitude;
      if (longitude != null) body['longitude'] = longitude;
      if (imageUrl != null) body['imageUrl'] = imageUrl;

      final response = await _api.patch('/trips/activities/$activityId', data: body);
      final data = response.data;
      
      if (data != null && data['id'] != null) {
        return _parseActivity(data);
      }
      return null;
    } catch (e) {
      print('❌ [TripApi] Error updating activity: $e');
      return null;
    }
  }

  Future<bool> deleteActivity(String activityId) async {
    try {
      final response = await _api.delete('/trips/activities/$activityId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [TripApi] Error deleting activity: $e');
      return false;
    }
  }

  // ===== WISHLIST =====

  Future<List<Activity>> getWishlist() async {
    try {
      final response = await _api.get('/trips/wishlist/items');
      final data = response.data;
      
      if (data is List) {
        return data.map((w) => _parseWishlistItem(w)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [TripApi] Error getting wishlist: $e');
      return [];
    }
  }

  Future<bool> addToWishlist(Activity activity) async {
    try {
      final response = await _api.post('/trips/wishlist/items', data: {
        'title': activity.title,
        'description': activity.description,
        'type': activity.type,
        'latitude': activity.latitude,
        'longitude': activity.longitude,
        'imageUrl': activity.imageUrl,
      });
      return response.data != null;
    } catch (e) {
      print('❌ [TripApi] Error adding to wishlist: $e');
      return false;
    }
  }

  Future<bool> removeFromWishlist(String title) async {
    try {
      final encodedTitle = Uri.encodeComponent(title);
      final response = await _api.delete('/trips/wishlist/items/$encodedTitle');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [TripApi] Error removing from wishlist: $e');
      return false;
    }
  }

  Future<bool> isInWishlist(String title) async {
    try {
      final encodedTitle = Uri.encodeComponent(title);
      final response = await _api.get('/trips/wishlist/check/$encodedTitle');
      return response.data?['inWishlist'] == true;
    } catch (e) {
      print('❌ [TripApi] Error checking wishlist: $e');
      return false;
    }
  }

  // ===== HELPERS =====

  Trip _parseTrip(Map<String, dynamic> json) {
    return Trip(
      id: json['id'],
      title: json['title'] ?? 'Untitled Trip',
      startDate: DateTime.parse(json['startDate']),
      imageUrl: json['imageUrl'] ?? 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1',
      budget: (json['budget'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Activity _parseActivity(Map<String, dynamic> json) {
    // Parsăm timpul ca local (fără conversie de timezone)
    final timeStr = json['time'] as String;
    DateTime parsedTime;
    try {
      // Dacă vine cu Z sau offset, convertim la local
      parsedTime = DateTime.parse(timeStr).toLocal();
    } catch (e) {
      parsedTime = DateTime.now();
    }
    
    return Activity(
      id: json['id'],
      title: json['title'] ?? '',
      description: json['description'],
      time: parsedTime,
      type: json['type'] ?? 'other',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      imageUrl: json['imageUrl'],
    );
  }

  Activity _parseWishlistItem(Map<String, dynamic> json) {
    return Activity(
      id: json['id'],
      title: json['title'] ?? '',
      description: json['description'],
      time: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : DateTime.now(),
      type: json['type'] ?? 'other',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      imageUrl: json['imageUrl'],
    );
  }
}
