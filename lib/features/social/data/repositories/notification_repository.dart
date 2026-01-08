import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  NotificationRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String get _currentUserId => _auth.currentUser?.uid ?? '';

  Stream<QuerySnapshot> getNotifications() {
    return _firestore
        .collection('users')
        .doc(_currentUserId)
        .collection('notifications')
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots();
  }

  Future<void> acceptFollowRequest(String requesterId, String notificationId) async {
    final batch = _firestore.batch();
    
    // 1. Add to followers/following
    batch.set(_firestore.collection('users').doc(_currentUserId).collection('followers').doc(requesterId), 
      {'timestamp': FieldValue.serverTimestamp()});
    batch.set(_firestore.collection('users').doc(requesterId).collection('following').doc(_currentUserId), 
      {'timestamp': FieldValue.serverTimestamp()});
      
    // 2. Delete Request
    batch.delete(_firestore.collection('users').doc(_currentUserId).collection('requests').doc(requesterId));
    
    // 3. Update Notification
    batch.update(_firestore.collection('users').doc(_currentUserId).collection('notifications').doc(notificationId), 
      {'status': 'accepted'});

    await batch.commit();
  }

  Future<void> declineFollowRequest(String requesterId, String notificationId) async {
    final batch = _firestore.batch();
    batch.delete(_firestore.collection('users').doc(_currentUserId).collection('requests').doc(requesterId));
    batch.update(_firestore.collection('users').doc(_currentUserId).collection('notifications').doc(notificationId), 
      {'status': 'declined'});
    await batch.commit();
  }
}