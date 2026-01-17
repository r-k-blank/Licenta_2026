import '../../../../core/services/api_service.dart';

/// Enum pentru tipurile de notificări
enum NotificationType {
  followRequest('follow_request'),
  newFollower('new_follower'),
  followAccepted('follow_accepted'),
  like('like'),
  comment('comment'),
  reply('reply'),
  commentLike('comment_like'),
  newMessage('new_message'),
  mention('mention');

  final String value;
  const NotificationType(this.value);

  static NotificationType fromString(String value) {
    return NotificationType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => NotificationType.like,
    );
  }
}

/// Service pentru interacțiunea cu API-ul de notificări
class NotificationApiService {
  final ApiService _api = ApiService();

  // ===== GET NOTIFICATIONS =====
  Future<List<NotificationModel>> getNotifications({int limit = 50}) async {
    try {
      final response = await _api.get('/notifications', queryParameters: {
        'limit': limit.toString(),
      });
      final data = response.data;
      
      if (data is List) {
        return data.map((n) => NotificationModel.fromJson(n)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [NotificationApi] Error getting notifications: $e');
      return [];
    }
  }

  // ===== GET NOTIFICATIONS BY TYPE =====
  Future<List<NotificationModel>> getNotificationsByType(
    NotificationType type, {
    int limit = 50,
  }) async {
    try {
      final response = await _api.get(
        '/notifications/type/${type.value}',
        queryParameters: {'limit': limit.toString()},
      );
      final data = response.data;

      if (data is List) {
        return data.map((n) => NotificationModel.fromJson(n)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [NotificationApi] Error getting notifications by type: $e');
      return [];
    }
  }

  // ===== GET UNREAD COUNT =====
  Future<int> getUnreadCount() async {
    try {
      final response = await _api.get('/notifications/unread-count');
      return response.data?['count'] ?? 0;
    } catch (e) {
      print('❌ [NotificationApi] Error getting unread count: $e');
      return 0;
    }
  }

  // ===== GET UNREAD COUNT BY TYPE =====
  Future<Map<String, int>> getUnreadCountByType() async {
    try {
      final response = await _api.get('/notifications/unread-count-by-type');
      if (response.data is Map) {
        return Map<String, int>.from(response.data);
      }
      return {};
    } catch (e) {
      print('❌ [NotificationApi] Error getting unread count by type: $e');
      return {};
    }
  }

  // ===== MARK AS READ =====
  Future<bool> markAsRead(String notificationId) async {
    try {
      await _api.post('/notifications/$notificationId/read');
      return true;
    } catch (e) {
      print('❌ [NotificationApi] Error marking as read: $e');
      return false;
    }
  }

  // ===== MARK ALL AS READ =====
  Future<bool> markAllAsRead() async {
    try {
      await _api.post('/notifications/read-all');
      return true;
    } catch (e) {
      print('❌ [NotificationApi] Error marking all as read: $e');
      return false;
    }
  }

  // ===== MARK TYPE AS READ =====
  Future<bool> markTypeAsRead(NotificationType type) async {
    try {
      await _api.post('/notifications/read-type/${type.value}');
      return true;
    } catch (e) {
      print('❌ [NotificationApi] Error marking type as read: $e');
      return false;
    }
  }

  // ===== UPDATE STATUS (for follow requests) =====
  Future<bool> updateStatus(String notificationId, String status) async {
    try {
      await _api.post('/notifications/$notificationId/status', data: {
        'status': status,
      });
      return true;
    } catch (e) {
      print('❌ [NotificationApi] Error updating status: $e');
      return false;
    }
  }

  // ===== DELETE NOTIFICATION =====
  Future<bool> deleteNotification(String notificationId) async {
    try {
      final response = await _api.delete('/notifications/$notificationId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [NotificationApi] Error deleting notification: $e');
      return false;
    }
  }

  // ===== DELETE NOTIFICATIONS BY TYPE =====
  Future<bool> deleteNotificationsByType(NotificationType type) async {
    try {
      final response = await _api.delete('/notifications/type/${type.value}');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [NotificationApi] Error deleting notifications by type: $e');
      return false;
    }
  }

  // ===== REGISTER DEVICE TOKEN =====
  Future<bool> registerDeviceToken(String token, String platform) async {
    try {
      await _api.post('/notifications/device-token', data: {
        'token': token,
        'platform': platform,
      });
      return true;
    } catch (e) {
      print('❌ [NotificationApi] Error registering device token: $e');
      return false;
    }
  }

  // ===== UNREGISTER DEVICE TOKEN =====
  Future<bool> unregisterDeviceToken(String token) async {
    try {
      await _api.delete('/notifications/device-token', data: {
        'token': token,
      });
      return true;
    } catch (e) {
      print('❌ [NotificationApi] Error unregistering device token: $e');
      return false;
    }
  }
}

// ===== NOTIFICATION MODEL =====
class NotificationModel {
  final String id;
  final String type;
  final String message;
  final String fromId;
  final String fromName;
  final String? fromPhoto;
  final String? postId;
  final String? commentId;
  final String? conversationId;
  final bool isRead;
  final String? status;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    required this.type,
    required this.message,
    required this.fromId,
    required this.fromName,
    this.fromPhoto,
    this.postId,
    this.commentId,
    this.conversationId,
    this.isRead = false,
    this.status,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'],
      type: json['type'] ?? '',
      message: json['message'] ?? '',
      fromId: json['fromId'] ?? '',
      fromName: json['fromName'] ?? 'Unknown',
      fromPhoto: json['fromPhoto'],
      postId: json['postId'],
      commentId: json['commentId'],
      conversationId: json['conversationId'],
      isRead: json['isRead'] ?? false,
      status: json['status'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }

  NotificationType get notificationType => NotificationType.fromString(type);

  bool get isFollowRequest => type == NotificationType.followRequest.value;
  bool get isNewFollower => type == NotificationType.newFollower.value;
  bool get isLike => type == NotificationType.like.value;
  bool get isComment => type == NotificationType.comment.value;
  bool get isReply => type == NotificationType.reply.value;
  bool get isMessage => type == NotificationType.newMessage.value;
}
