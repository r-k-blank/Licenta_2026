import '../entities/trip.dart';
import '../entities/activity.dart';

abstract class TripRepository {
  Stream<List<Trip>> getTrips();
  Future<void> addTrip(String title, DateTime date, double budget);
  Future<void> deleteTrip(String tripId);
  Stream<List<Activity>> getActivities(String tripId);
  Future<void> addActivity(String tripId, Activity activity);
  Future<void> updateActivity(String tripId, String activityId, {
    String? title,
    DateTime? time,
    String? type,
    double? latitude,
    double? longitude,
  });
  Future<void> deleteActivity(String tripId, String activityId);
  
  Future<void> addToWishlist(Activity activity);
  Future<void> removeFromWishlist(String title);
  Future<bool> isInWishlist(String title);
  Stream<List<Activity>> getWishlist();
}
