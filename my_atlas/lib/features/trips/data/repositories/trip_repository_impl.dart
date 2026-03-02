import 'dart:async';
import '../datasources/trip_api_service.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/activity.dart';
import '../../domain/repositories/trip_repository.dart';

class TripRepositoryImpl implements TripRepository {
  final TripApiService _tripApi = TripApiService();
  
  // Cache local pentru trips și activities
  List<Trip> _cachedTrips = [];
  final Map<String, List<Activity>> _cachedActivities = {};
  List<Activity> _cachedWishlist = [];
  
  // StreamControllers pentru compatibilitate cu Streams
  final _tripsController = StreamController<List<Trip>>.broadcast();
  final Map<String, StreamController<List<Activity>>> _activityControllers = {};
  final _wishlistController = StreamController<List<Activity>>.broadcast();
  
  // Flag pentru a ști dacă wishlist a fost încărcat
  bool _wishlistLoaded = false;

  TripRepositoryImpl();

  @override
  Stream<List<Trip>> getTrips() {
    _loadTrips();
    return _tripsController.stream;
  }

  Future<void> _loadTrips() async {
    final trips = await _tripApi.getTrips();
    _cachedTrips = trips;
    _tripsController.add(_cachedTrips);
  }

  @override
  Future<void> addTrip(String title, DateTime date, double budget) async {
    final trip = await _tripApi.createTrip(
      title: title,
      startDate: date,
      budget: budget,
    );
    
    if (trip != null) {
      _cachedTrips.add(trip);
      _cachedTrips.sort((a, b) => a.startDate.compareTo(b.startDate));
      _tripsController.add(_cachedTrips);
    }
  }

  @override
  Future<void> deleteTrip(String tripId) async {
    final success = await _tripApi.deleteTrip(tripId);
    if (success) {
      _cachedTrips.removeWhere((t) => t.id == tripId);
      _tripsController.add(_cachedTrips);
    }
  }

  @override
  Stream<List<Activity>> getActivities(String tripId) {
    if (!_activityControllers.containsKey(tripId)) {
      _activityControllers[tripId] = StreamController<List<Activity>>.broadcast();
    }
    
    // Creăm un stream care emite imediat cache-ul și apoi actualizările
    final controller = StreamController<List<Activity>>();
    
    // Emit cache-ul imediat dacă avem date
    if (_cachedActivities.containsKey(tripId) && _cachedActivities[tripId]!.isNotEmpty) {
      controller.add(_cachedActivities[tripId]!);
    }
    
    // Încărcăm din API
    _loadActivities(tripId).then((_) {
      if (!controller.isClosed) {
        controller.add(_cachedActivities[tripId] ?? []);
      }
    });
    
    // Ascultăm actualizările viitoare
    _activityControllers[tripId]!.stream.listen((data) {
      if (!controller.isClosed) {
        controller.add(data);
      }
    });
    
    return controller.stream;
  }

  Future<void> _loadActivities(String tripId) async {
    final activities = await _tripApi.getActivities(tripId);
    _cachedActivities[tripId] = activities;
    _activityControllers[tripId]?.add(activities);
  }

  @override
  Future<void> addActivity(String tripId, Activity activity) async {
    final newActivity = await _tripApi.addActivity(
      tripId,
      title: activity.title,
      description: activity.description,
      time: activity.time,
      type: activity.type,
      latitude: activity.latitude,
      longitude: activity.longitude,
      imageUrl: activity.imageUrl,
    );
    
    if (newActivity != null) {
      _cachedActivities[tripId] ??= [];
      _cachedActivities[tripId]!.add(newActivity);
      _cachedActivities[tripId]!.sort((a, b) => a.time.compareTo(b.time));
      _activityControllers[tripId]?.add(_cachedActivities[tripId]!);
    }
  }

  @override
  Future<void> deleteActivity(String tripId, String activityId) async {
    final success = await _tripApi.deleteActivity(activityId);
    if (success) {
      _cachedActivities[tripId]?.removeWhere((a) => a.id == activityId);
      _activityControllers[tripId]?.add(_cachedActivities[tripId] ?? []);
    }
  }

  @override
  Future<void> updateActivity(String tripId, String activityId, {
    String? title,
    DateTime? time,
    String? type,
    double? latitude,
    double? longitude,
  }) async {
    final updatedActivity = await _tripApi.updateActivity(
      activityId,
      title: title,
      time: time,
      latitude: latitude,
      longitude: longitude,
    );
    
    if (updatedActivity != null) {
      final index = _cachedActivities[tripId]?.indexWhere((a) => a.id == activityId) ?? -1;
      if (index != -1) {
        _cachedActivities[tripId]![index] = updatedActivity;
        _cachedActivities[tripId]!.sort((a, b) => a.time.compareTo(b.time));
        _activityControllers[tripId]?.add(_cachedActivities[tripId]!);
      }
    }
  }

  // --- WISHLIST ---

  @override
  Future<void> addToWishlist(Activity activity) async {
    final success = await _tripApi.addToWishlist(activity);
    if (success) {
      // Verificăm dacă nu există deja
      if (!_cachedWishlist.any((w) => w.title == activity.title)) {
        _cachedWishlist.insert(0, activity);
        _wishlistController.add(_cachedWishlist);
      }
    }
  }

  @override
  Future<void> removeFromWishlist(String title) async {
    final success = await _tripApi.removeFromWishlist(title);
    if (success) {
      _cachedWishlist.removeWhere((w) => w.title == title);
      _wishlistController.add(_cachedWishlist);
    }
  }

  @override
  Stream<List<Activity>> getWishlist() {
    // Creăm un stream care emite imediat cache-ul și apoi actualizările
    final controller = StreamController<List<Activity>>();
    
    // Emit cache-ul imediat dacă avem date sau lista goală dacă am încărcat deja
    if (_wishlistLoaded || _cachedWishlist.isNotEmpty) {
      controller.add(_cachedWishlist);
    }
    
    // Încărcăm din API și emitem rezultatul
    _loadWishlist().then((_) {
      if (!controller.isClosed) {
        controller.add(_cachedWishlist);
      }
    });
    
    // Ascultăm și actualizările viitoare
    _wishlistController.stream.listen((data) {
      if (!controller.isClosed) {
        controller.add(data);
      }
    });
    
    return controller.stream;
  }

  Future<void> _loadWishlist() async {
    final wishlist = await _tripApi.getWishlist();
    _cachedWishlist = wishlist;
    _wishlistLoaded = true;
    _wishlistController.add(_cachedWishlist);
  }

  @override
  Future<bool> isInWishlist(String title) async {
    return await _tripApi.isInWishlist(title);
  }

  /// Închide toate stream-urile
  void dispose() {
    _tripsController.close();
    for (var controller in _activityControllers.values) {
      controller.close();
    }
    _wishlistController.close();
  }
}
