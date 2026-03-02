import 'dart:async';
import '../datasources/notification_api_service.dart';
import '../datasources/user_api_service.dart';

class NotificationRepository {
  final NotificationApiService _notificationApi = NotificationApiService();
  final UserApiService _userApi = UserApiService();
  
  // Cache local
  List<NotificationModel> _cachedNotifications = [];
  final _notificationsController = StreamController<List<NotificationModel>>.broadcast();

  NotificationRepository();

  Stream<List<NotificationModel>> getNotifications() {
    _loadNotifications();
    return _notificationsController.stream;
  }

  Future<void> _loadNotifications() async {
    final notifications = await _notificationApi.getNotifications();
    _cachedNotifications = notifications;
    _notificationsController.add(_cachedNotifications);
  }

  Future<void> refreshNotifications() async {
    await _loadNotifications();
  }

  Future<int> getUnreadCount() async {
    return await _notificationApi.getUnreadCount();
  }

  Future<void> acceptFollowRequest(String requesterId, String notificationId) async {
    // 1. Accept follow request via user API
    final success = await _userApi.acceptFollowRequest(requesterId);
    
    if (success) {
      // 2. Update notification status
      await _notificationApi.updateStatus(notificationId, 'accepted');
      
      // 3. Update local cache
      final index = _cachedNotifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        _cachedNotifications[index] = NotificationModel(
          id: _cachedNotifications[index].id,
          type: _cachedNotifications[index].type,
          message: _cachedNotifications[index].message,
          fromId: _cachedNotifications[index].fromId,
          fromName: _cachedNotifications[index].fromName,
          fromPhoto: _cachedNotifications[index].fromPhoto,
          isRead: true,
          status: 'accepted',
          createdAt: _cachedNotifications[index].createdAt,
        );
        _notificationsController.add(_cachedNotifications);
      }
    }
  }

  Future<void> declineFollowRequest(String requesterId, String notificationId) async {
    // 1. Reject follow request via user API
    final success = await _userApi.rejectFollowRequest(requesterId);
    
    if (success) {
      // 2. Update notification status
      await _notificationApi.updateStatus(notificationId, 'declined');
      
      // 3. Update local cache
      final index = _cachedNotifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        _cachedNotifications[index] = NotificationModel(
          id: _cachedNotifications[index].id,
          type: _cachedNotifications[index].type,
          message: _cachedNotifications[index].message,
          fromId: _cachedNotifications[index].fromId,
          fromName: _cachedNotifications[index].fromName,
          fromPhoto: _cachedNotifications[index].fromPhoto,
          isRead: true,
          status: 'declined',
          createdAt: _cachedNotifications[index].createdAt,
        );
        _notificationsController.add(_cachedNotifications);
      }
    }
  }

  Future<void> markAsRead(String notificationId) async {
    await _notificationApi.markAsRead(notificationId);
  }

  Future<void> markAllAsRead() async {
    await _notificationApi.markAllAsRead();
    // Update local cache
    _cachedNotifications = _cachedNotifications.map((n) => NotificationModel(
      id: n.id,
      type: n.type,
      message: n.message,
      fromId: n.fromId,
      fromName: n.fromName,
      fromPhoto: n.fromPhoto,
      isRead: true,
      status: n.status,
      createdAt: n.createdAt,
    )).toList();
    _notificationsController.add(_cachedNotifications);
  }

  void dispose() {
    _notificationsController.close();
  }
}