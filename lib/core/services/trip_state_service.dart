import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

/// Service for persisting live trip state locally
/// Allows resuming trips after app restart
class TripStateService {
  static const String _activeTripsKey = 'active_trip_state';
  static const String _completedTripsKey = 'completed_trips_history'; // Key nou pentru istoric
  static const String _photosKey = 'trip_photos_';
  
  static TripStateService? _instance;
  static TripStateService get instance {
    _instance ??= TripStateService._();
    return _instance!;
  }
  
  TripStateService._();
  
  /// Save the current trip state
  Future<void> saveTripState(TripState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeTripsKey, jsonEncode(state.toJson()));
  }
  
  /// Get the active trip state (if any)
  Future<TripState?> getActiveTripState() async {
    final prefs = await SharedPreferences.getInstance();
    final stateJson = prefs.getString(_activeTripsKey);
    
    if (stateJson == null) return null;
    
    try {
      final json = jsonDecode(stateJson) as Map<String, dynamic>;
      return TripState.fromJson(json);
    } catch (e) {
      print('Error parsing trip state: $e');
      return null;
    }
  }
  
  /// Check if there's an active trip
  Future<bool> hasActiveTrip() async {
    final state = await getActiveTripState();
    return state != null;
  }
  
  /// Archive the current trip (move to completed history)
  Future<void> archiveCurrentTrip() async {
    final activeState = await getActiveTripState();
    if (activeState == null) return;
    
    final prefs = await SharedPreferences.getInstance();
    
    // 1. Get existing history
    final historyJson = prefs.getString(_completedTripsKey);
    List<TripState> history = [];
    if (historyJson != null) {
      try {
        final List<dynamic> list = jsonDecode(historyJson);
        history = list.map((e) => TripState.fromJson(e)).toList();
      } catch (e) {
        print('Error parsing trip history: $e');
      }
    }
    
    // 2. Add current trip to history (if not already there)
    // Update activeState timestamp to now (finished time)
    final completedState = activeState.copyWith(
      lastUpdated: DateTime.now(),
      isTracking: false, // Mark as finished
    );
    
    // Remove if exists (to update) then add to top
    history.removeWhere((t) => t.tripId == completedState.tripId);
    history.insert(0, completedState);
    
    // 3. Save history
    await prefs.setString(_completedTripsKey, jsonEncode(history.map((e) => e.toJson()).toList()));
    
    // 4. Clear active state (but KEEP photos!)
    await prefs.remove(_activeTripsKey);
    // Note: We do NOT call _clearPhotosDirectory here because we need them for sharing later
  }

  /// Get all completed trips that haven't been shared yet
  Future<List<TripState>> getCompletedTrips() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getString(_completedTripsKey);
    
    if (historyJson == null) return [];
    
    try {
      final List<dynamic> list = jsonDecode(historyJson);
      return list.map((e) => TripState.fromJson(e)).toList();
    } catch (e) {
      print('Error parsing trip history: $e');
      return [];
    }
  }

  /// Delete a trip from history (e.g. after sharing or if user deletes it)
  Future<void> deleteCompletedTrip(String tripId) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getCompletedTrips();
    
    history.removeWhere((t) => t.tripId == tripId);
    
    await prefs.setString(_completedTripsKey, jsonEncode(history.map((e) => e.toJson()).toList()));
    
    // Also cleanup photos for this trip
    // Note: This logic assumes photos are stored in folders by tripId, which persistPhoto does
    await _deleteTripPhotos(tripId);
  }
  
  Future<void> _deleteTripPhotos(String tripId) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final tripPhotosDir = Directory('${appDir.path}/trip_photos/$tripId');
      if (await tripPhotosDir.exists()) {
        await tripPhotosDir.delete(recursive: true);
      }
      
      // Also remove paths from prefs
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_photosKey$tripId');
    } catch (e) {
      print('Error deleting trip photos: $e');
    }
  }

  /// Clear the trip state (legacy/cancel)
  /// Set keepPhotos to true if you want to keep photos for sharing
  Future<void> clearTripState({bool keepPhotos = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeTripsKey);
    
    // Only clear photos directory if not keeping for share
    if (!keepPhotos) {
      await _clearPhotosDirectory();
    }
  }
  
  /// Clear only the photos directory (call after sharing is complete)
  Future<void> clearPhotosOnly() async {
    await _clearPhotosDirectory();
  }
  
  /// Save photo paths for a trip
  Future<void> savePhotoPaths(String tripId, Map<String, List<String>> photoPaths) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_photosKey$tripId', jsonEncode(photoPaths));
  }
  
  /// Get photo paths for a trip
  Future<Map<String, List<String>>> getPhotoPaths(String tripId) async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('$_photosKey$tripId');
    
    if (json == null) return {};
    
    try {
      final decoded = jsonDecode(json) as Map<String, dynamic>;
      return decoded.map((key, value) => 
        MapEntry(key, (value as List).cast<String>()));
    } catch (e) {
      print('Error parsing photo paths: $e');
      return {};
    }
  }
  
  /// Copy a photo to local storage for persistence
  Future<String?> persistPhoto(String tripId, String activityId, File photo) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final tripsDir = Directory('${appDir.path}/trip_photos/$tripId');
      
      if (!await tripsDir.exists()) {
        await tripsDir.create(recursive: true);
      }
      
      final fileName = '${activityId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final newPath = '${tripsDir.path}/$fileName';
      
      await photo.copy(newPath);
      return newPath;
    } catch (e) {
      print('Error persisting photo: $e');
      return null;
    }
  }
  
  /// Get all persisted photos for an activity
  Future<List<File>> getPersistedPhotos(String tripId, String activityId) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final tripsDir = Directory('${appDir.path}/trip_photos/$tripId');
      
      if (!await tripsDir.exists()) return [];
      
      final files = await tripsDir.list().toList();
      return files
          .whereType<File>()
          .where((f) => f.path.contains(activityId))
          .toList();
    } catch (e) {
      print('Error getting persisted photos: $e');
      return [];
    }
  }
  
  Future<void> _clearPhotosDirectory() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final tripsDir = Directory('${appDir.path}/trip_photos');
      
      if (await tripsDir.exists()) {
        await tripsDir.delete(recursive: true);
      }
    } catch (e) {
      print('Error clearing photos directory: $e');
    }
  }
}

/// Represents the state of an active trip
class TripState {
  final String tripId;
  final String tripTitle;
  final List<String> visitedActivityIds;
  final String? currentActivityId;
  final bool isTracking;
  final DateTime startedAt;
  final DateTime lastUpdated;
  final double? lastLatitude;
  final double? lastLongitude;
  final List<ActivityData> activities;
  
  TripState({
    required this.tripId,
    required this.tripTitle,
    required this.visitedActivityIds,
    this.currentActivityId,
    required this.isTracking,
    required this.startedAt,
    required this.lastUpdated,
    this.lastLatitude,
    this.lastLongitude,
    required this.activities,
  });
  
  Map<String, dynamic> toJson() => {
    'tripId': tripId,
    'tripTitle': tripTitle,
    'visitedActivityIds': visitedActivityIds,
    'currentActivityId': currentActivityId,
    'isTracking': isTracking,
    'startedAt': startedAt.toIso8601String(),
    'lastUpdated': lastUpdated.toIso8601String(),
    'lastLatitude': lastLatitude,
    'lastLongitude': lastLongitude,
    'activities': activities.map((a) => a.toJson()).toList(),
  };
  
  factory TripState.fromJson(Map<String, dynamic> json) => TripState(
    tripId: json['tripId'] as String,
    tripTitle: json['tripTitle'] as String,
    visitedActivityIds: (json['visitedActivityIds'] as List).cast<String>(),
    currentActivityId: json['currentActivityId'] as String?,
    isTracking: json['isTracking'] as bool,
    startedAt: DateTime.parse(json['startedAt'] as String),
    lastUpdated: DateTime.parse(json['lastUpdated'] as String),
    lastLatitude: json['lastLatitude'] as double?,
    lastLongitude: json['lastLongitude'] as double?,
    activities: (json['activities'] as List)
        .map((a) => ActivityData.fromJson(a as Map<String, dynamic>))
        .toList(),
  );
  
  TripState copyWith({
    List<String>? visitedActivityIds,
    String? currentActivityId,
    bool? isTracking,
    DateTime? lastUpdated,
    double? lastLatitude,
    double? lastLongitude,
  }) => TripState(
    tripId: tripId,
    tripTitle: tripTitle,
    visitedActivityIds: visitedActivityIds ?? this.visitedActivityIds,
    currentActivityId: currentActivityId ?? this.currentActivityId,
    isTracking: isTracking ?? this.isTracking,
    startedAt: startedAt,
    lastUpdated: lastUpdated ?? this.lastUpdated,
    lastLatitude: lastLatitude ?? this.lastLatitude,
    lastLongitude: lastLongitude ?? this.lastLongitude,
    activities: activities,
  );
}

/// Minimal activity data for persistence
class ActivityData {
  final String id;
  final String title;
  final double latitude;
  final double longitude;
  
  ActivityData({
    required this.id,
    required this.title,
    required this.latitude,
    required this.longitude,
  });
  
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'latitude': latitude,
    'longitude': longitude,
  };
  
  factory ActivityData.fromJson(Map<String, dynamic> json) => ActivityData(
    id: json['id'] as String,
    title: json['title'] as String,
    latitude: json['latitude'] as double,
    longitude: json['longitude'] as double,
  );
}
