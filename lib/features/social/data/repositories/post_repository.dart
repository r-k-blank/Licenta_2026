import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/services/cloudinary_service.dart';
import '../../../discover/data/datasources/mapbox_service.dart';
import '../../../../features/trips/domain/entities/trip.dart';
import '../../../../features/trips/domain/entities/activity.dart';
import '../models/post_model.dart';

class PostRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final CloudinaryService _cloudinary = CloudinaryService();
  final MapboxService _mapboxService = MapboxService();

  PostRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // --- FEED ---
  Stream<List<PostModel>> getCommunityFeed() async* {
    final user = _auth.currentUser;
    if (user == null) {
      yield [];
      return;
    }

    // 1. Luăm lista de following
    final followingSnapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('following')
        .get();

    final followingIds = followingSnapshot.docs.map((d) => d.id).toList();
    followingIds.add(user.uid); // Mă includ pe mine

    // 2. Ascultăm postările
    yield* _firestore
        .collection('posts')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => PostModel.fromSnapshot(doc))
              .where((post) {
                // Filtrare Privacy
                if (!post.isPrivate) return true;
                if (followingIds.contains(post.userId)) return true;
                return false;
              })
              .toList();
        });
  }

  // --- TRENDING ---
  Future<List<PostModel>> getTrendingFeed() async {
    final user = _auth.currentUser;
    if (user == null) return [];

    // Luăm ultimele 100 postări și le sortăm local după like-uri
    final snapshot = await _firestore
        .collection('posts')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .get();

    final posts = snapshot.docs.map((doc) => PostModel.fromSnapshot(doc)).toList();
    
    // Sortare: Cele mai multe like-uri primele
    posts.sort((a, b) => b.likes.compareTo(a.likes));
    return posts;
  }

  // --- CREATE POST (SINGLE) ---
  Future<void> createPost({
    required File imageFile,
    required String description,
    required String location,
    required double latitude,
    required double longitude,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final isPrivate = userDoc.data()?['isPrivate'] ?? false;
    final userName = userDoc.data()?['name'] ?? user.displayName ?? 'Explorer';
    final userPhoto = userDoc.data()?['photoUrl'] ?? user.photoURL ?? '';

    final imageUrl = await _cloudinary.uploadImage(imageFile);
    if (imageUrl == null) throw Exception("Image upload failed");

    String country = "Unknown";
    if (latitude != 0) {
      country = await _mapboxService.getCountryFromCoordinates(latitude, longitude) ?? "Unknown";
    }

    final newPost = {
      'userId': user.uid,
      'userName': userName,
      'userPhoto': userPhoto,
      'mainTitle': location,
      'items': [
        {
          'imageUrl': imageUrl,
          'locationName': location,
          'description': description,
          'latitude': latitude,
          'longitude': longitude,
        }
      ],
      'likes': 0,
      'likedBy': [],
      'timestamp': FieldValue.serverTimestamp(),
      'location': location,
      'country': country,
      'type': 'single',
      'isPrivate': isPrivate,
    };

    await _firestore.collection('posts').add(newPost);
    if (country != "Unknown") {
      await _updateVisitedCountries(user.uid, country);
    }
  }

  // --- CREATE JOURNEY POST ---
  Future<void> createJourneyPost({
    required Trip trip,
    required Map<String, File> photos,
    required Map<String, Activity> activities,
    required Map<String, String> descriptions,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    final String userName = userData?['name'] ?? user.displayName ?? 'Explorer';
    final String userPhoto = userData?['photoUrl'] ?? user.photoURL ?? '';

    List<Map<String, dynamic>> itemsList = [];
    Set<String> countriesFound = {}; // Set pentru țările unice din acest trip

    for (var entry in photos.entries) {
      final activityId = entry.key;
      final file = entry.value;
      final activity = activities[activityId]!;
      final description = descriptions[activityId] ?? "";

      final String? imageUrl = await _cloudinary.uploadImage(file);

      if (imageUrl != null) {
        itemsList.add({
          'imageUrl': imageUrl,
          'locationName': activity.title,
          'description': description,
          'latitude': activity.latitude,
          'longitude': activity.longitude,
        });

        // Încercăm să aflăm țara pentru fiecare punct (dacă sunt în țări diferite)
        if (activity.latitude != 0) {
          String? c = await _mapboxService.getCountryFromCoordinates(
            activity.latitude,
            activity.longitude,
          );
          if (c != null) countriesFound.add(c);
        }
      }
    }

    if (itemsList.isEmpty) throw Exception("No photos uploaded");

    // Luăm prima țară găsită ca "țara principală" a excursiei, sau "Multi-Country"
    String mainCountry = countriesFound.isNotEmpty
        ? countriesFound.first
        : "Unknown";
    if (countriesFound.length > 1) mainCountry = "Multi-Country";

    final newPost = {
      'userId': user.uid,
      'userName': userName,
      'userPhoto': userPhoto,
      'mainTitle': trip.title,
      'items': itemsList,
      'likes': 0,
      'timestamp': FieldValue.serverTimestamp(),
      'type': 'journey',
      'country': mainCountry, // 👈
    };

    await _firestore.collection('posts').add(newPost);

    // Actualizăm țările vizitate
    for (String c in countriesFound) {
      await _updateVisitedCountries(user.uid, c);
    }
  }

  // --- ACTIONS ---
  Future<void> likePost(String postId, bool isLiked) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final docRef = _firestore.collection('posts').doc(postId);
    if (isLiked) {
      await docRef.update({
        'likes': FieldValue.increment(1),
        'likedBy': FieldValue.arrayUnion([user.uid]),
      });
      // Notificarea o vom trimite separat sau o integrăm aici dacă e simplă
      _sendLikeNotification(postId, user);
    } else {
      await docRef.update({
        'likes': FieldValue.increment(-1),
        'likedBy': FieldValue.arrayRemove([user.uid]),
      });
    }
  }

  Future<void> deletePost(String postId) async {
    await _firestore.collection('posts').doc(postId).delete();
  }

  Future<void> updatePost(String postId, List<PostItem> updatedItems) async {
    final itemsMap = updatedItems.map((item) => item.toMap()).toList();
    await _firestore.collection('posts').doc(postId).update({'items': itemsMap});
  }

  Stream<List<PostModel>> getPostsForLocation(String locationName) {
    return _firestore.collection('posts')
        .where('location', isEqualTo: locationName)
        .limit(10)
        .snapshots()
        .map((s) => s.docs.map((d) => PostModel.fromSnapshot(d)).toList());
  }

  // Helpers interne
  Future<void> _updateVisitedCountries(String userId, String country) async {
    await _firestore.collection('users').doc(userId).set({
      'visitedCountries': FieldValue.arrayUnion([country]),
    }, SetOptions(merge: true));
  }

  Future<void> _sendLikeNotification(String postId, User currentUser) async {
    final postDoc = await _firestore.collection('posts').doc(postId).get();
    final ownerId = postDoc.data()?['userId'];
    if (ownerId != null && ownerId != currentUser.uid) {
      await _firestore.collection('users').doc(ownerId).collection('notifications').add({
        'type': 'like',
        'message': 'liked your photo.',
        'fromId': currentUser.uid,
        'fromName': currentUser.displayName ?? 'Someone',
        'fromPhoto': currentUser.photoURL,
        'relatedId': postId,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });
    }
  }
}