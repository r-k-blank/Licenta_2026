import '../../../../core/services/api_service.dart';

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
}

// ===== NOTIFICATION MODEL =====
class NotificationModel {
  final String id;
  final String type;
  final String message;
  final String fromId;
  final String fromName;
  final String? fromPhoto;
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
      isRead: json['isRead'] ?? false,
      status: json['status'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}
