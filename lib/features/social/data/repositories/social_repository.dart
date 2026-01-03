import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/domain/entities/auth_user.dart';

class SocialRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  SocialRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // 1. Căutare Useri
  Future<List<AuthUser>> searchUsers(String query) async {
    if (query.isEmpty) return [];

    // Căutăm useri al căror nume începe cu textul dat
    // (Firestore trick: range query pentru string-uri)
    final snapshot = await _firestore
        .collection('users')
        .where('name', isGreaterThanOrEqualTo: query)
        .where('name', isLessThan: query + 'z')
        .get();

    return snapshot.docs.map((doc) {
      // Excludem userul curent din rezultate
      if (doc.id == _currentUserId) return AuthUser.empty;
      return UserModel.fromJson(doc.data(), doc.id);
    }).where((u) => u.isNotEmpty).toList();
  }

  // 2. Verifică dacă urmăresc deja pe cineva
  Stream<bool> isFollowing(String targetUserId) {
    return _firestore
        .collection('users')
        .doc(_currentUserId)
        .collection('following')
        .doc(targetUserId)
        .snapshots()
        .map((snapshot) => snapshot.exists);
  }

  // 3. Follow
  Future<void> followUser(String targetUserId) async {
    final batch = _firestore.batch();

    // Adaug la mine în 'following'
    final myFollowingRef = _firestore
        .collection('users')
        .doc(_currentUserId)
        .collection('following')
        .doc(targetUserId);
    
    batch.set(myFollowingRef, {'timestamp': FieldValue.serverTimestamp()});

    // Adaug la el în 'followers'
    final hisFollowersRef = _firestore
        .collection('users')
        .doc(targetUserId)
        .collection('followers')
        .doc(_currentUserId);

    batch.set(hisFollowersRef, {'timestamp': FieldValue.serverTimestamp()});

    await batch.commit();
  }

  // 4. Unfollow
  Future<void> unfollowUser(String targetUserId) async {
    final batch = _firestore.batch();

    final myFollowingRef = _firestore
        .collection('users')
        .doc(_currentUserId)
        .collection('following')
        .doc(targetUserId);
    
    batch.delete(myFollowingRef);

    final hisFollowersRef = _firestore
        .collection('users')
        .doc(targetUserId)
        .collection('followers')
        .doc(_currentUserId);

    batch.delete(hisFollowersRef);

    await batch.commit();
  }
  Stream<int> getFollowersCount(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('followers')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  // Numără pe câți oameni îi urmăresc eu
  Stream<int> getFollowingCount(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('following')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }
}