import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/data/models/user_model.dart';

class UserRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  UserRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // --- SEARCH ---
  Future<List<AuthUser>> searchUsers(String query) async {
    if (query.isEmpty) return [];
    final snapshot = await _firestore
        .collection('users')
        .where('name', isGreaterThanOrEqualTo: query)
        .where('name', isLessThan: query + 'z')
        .get();

    return snapshot.docs
        .map((doc) {
          if (doc.id == _currentUserId) return AuthUser.empty;
          return UserModel.fromJson(doc.data(), doc.id);
        })
        .where((u) => u.isNotEmpty)
        .toList();
  }

  // --- FOLLOW SYSTEM ---
  Future<void> followUser(String targetUserId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final targetDoc = await _firestore.collection('users').doc(targetUserId).get();
    final isPrivate = targetDoc.data()?['isPrivate'] ?? false;

    if (isPrivate) {
      // Send Request
      await _firestore.collection('users').doc(targetUserId).collection('requests').doc(user.uid).set({
        'fromId': user.uid,
        'fromName': user.displayName,
        'fromPhoto': user.photoURL,
        'timestamp': FieldValue.serverTimestamp(),
      });
      // Aici am putea trimite notificare de tip request
    } else {
      // Direct Follow
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection('users').doc(user.uid).collection('following').doc(targetUserId),
        {'timestamp': FieldValue.serverTimestamp()}
      );
      batch.set(
        _firestore.collection('users').doc(targetUserId).collection('followers').doc(user.uid),
        {'timestamp': FieldValue.serverTimestamp()}
      );
      await batch.commit();
    }
  }

  Future<void> unfollowUser(String targetUserId) async {
    final batch = _firestore.batch();
    batch.delete(_firestore.collection('users').doc(_currentUserId).collection('following').doc(targetUserId));
    batch.delete(_firestore.collection('users').doc(targetUserId).collection('followers').doc(_currentUserId));
    await batch.commit();
  }

  Stream<String> getFollowStatus(String targetUserId) {
    return _firestore.collection('users').doc(_currentUserId).collection('following').doc(targetUserId).snapshots()
      .asyncMap((doc) async {
        if (doc.exists) return 'following';
        final req = await _firestore.collection('users').doc(targetUserId).collection('requests').doc(_currentUserId).get();
        if (req.exists) return 'requested';
        return 'none';
      });
  }

  Stream<int> getFollowersCount(String userId) => 
      _firestore.collection('users').doc(userId).collection('followers').snapshots().map((s) => s.docs.length);

  Stream<int> getFollowingCount(String userId) => 
      _firestore.collection('users').doc(userId).collection('following').snapshots().map((s) => s.docs.length);
      
  Future<void> cancelFollowRequest(String targetUserId) async {
    await _firestore.collection('users').doc(targetUserId).collection('requests').doc(_currentUserId).delete();
  }
}