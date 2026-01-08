import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/trip.dart';
import '../models/trip_model.dart';
import '../../domain/entities/activity.dart';
import '../../domain/repositories/trip_repository.dart';

class TripRepositoryImpl implements TripRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  TripRepositoryImpl({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String get _userId => _auth.currentUser?.uid ?? '';

  @override
  Stream<List<Trip>> getTrips() {
    if (_userId.isEmpty) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('trips')
        .orderBy('startDate', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => TripModel.fromSnapshot(doc)).toList();
    });
  }

  @override
  Future<void> addTrip(String title, DateTime date, double budget) async {
    if (_userId.isEmpty) return;

    final randomImage = 'https://picsum.photos/seed/${DateTime.now().millisecondsSinceEpoch}/500/300';

    final trip = TripModel(
      id: '',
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

  // --- WISHLIST LOGIC (UPDATED) ---

  @override
  Future<void> addToWishlist(Activity activity) async {
    if (_userId.isEmpty) return;
    
    // Folosim TITLUL ca ID pentru a evita duplicatele și a permite toggle ușor
    // Curățăm titlul de caractere ciudate care nu merg în ID-uri
    final cleanId = activity.title.replaceAll(RegExp(r'[^\w\s]+'), '').trim();

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('wishlist')
        .doc(cleanId) 
        .set(activity.toJson());
  }

  // Funcție nouă pentru ștergere (Toggle)
  Future<void> removeFromWishlist(String title) async {
    if (_userId.isEmpty) return;
    final cleanId = title.replaceAll(RegExp(r'[^\w\s]+'), '').trim();

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('wishlist')
        .doc(cleanId)
        .delete();
  }

  @override
  Stream<List<Activity>> getWishlist() {
    if (_userId.isEmpty) return Stream.value([]);
    
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('wishlist')
        .orderBy('time', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Activity.fromJson(doc.data(), doc.id))
              .toList();
        });
  }
}