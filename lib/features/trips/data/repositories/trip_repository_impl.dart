import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/trip.dart';
import '../models/trip_model.dart';
import '../../domain/entities/activity.dart'; 

// Definim interfața direct aici pentru simplitate
abstract class TripRepository {
  Stream<List<Trip>> getTrips();
  Future<void> addTrip(String title, DateTime date, double budget);
  Future<void> deleteTrip(String tripId);
  Stream<List<Activity>> getActivities(String tripId);
  Future<void> addActivity(String tripId, Activity activity);
  Future<void> deleteActivity(String tripId, String activityId);
}

class TripRepositoryImpl implements TripRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  TripRepositoryImpl({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // Helper pentru a lua ID-ul userului curent
  String get _userId => _auth.currentUser?.uid ?? '';

  @override
  Stream<List<Trip>> getTrips() {
    if (_userId.isEmpty) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .orderBy('startDate', descending: false) // Ordonăm după dată
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => TripModel.fromSnapshot(doc)).toList();
    });
  }

  @override
  Future<void> addTrip(String title, DateTime date, double budget) async {
    if (_userId.isEmpty) return;

    // Imagine random pentru demo (ca să arate bine lista)
    final randomImage = 'https://picsum.photos/seed/${DateTime.now().millisecondsSinceEpoch}/500/300';

    final trip = TripModel(
      id: '', // ID-ul se generează automat de Firebase
      title: title,
      startDate: date,
      imageUrl: randomImage,
      budget: budget,
    );

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .add(trip.toJson());
  }

  @override
  Future<void> deleteTrip(String tripId) async {
    if (_userId.isEmpty) return;
    
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .doc(tripId)
        .delete();
  }
  @override
  Stream<List<Activity>> getActivities(String tripId) {
    if (_userId.isEmpty) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .doc(tripId)
        .collection('activities')
        .orderBy('time', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Activity.fromJson(doc.data(), doc.id))
          .toList();
    });
  }

  @override
  Future<void> addActivity(String tripId, Activity activity) async {
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .doc(tripId)
        .collection('activities')
        .add(activity.toJson());
  }

  @override
  Future<void> deleteActivity(String tripId, String activityId) async {
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .doc(tripId)
        .collection('activities')
        .doc(activityId)
        .delete();
  }
}