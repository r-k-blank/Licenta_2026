import '../../../../core/services/api_service.dart';
import '../models/chat_models.dart';

/// Service pentru interacțiunea cu API-ul de chat
class ChatApiService {
  final ApiService _api = ApiService();

  // ===== GET ALL CONVERSATIONS =====
  Future<List<ConversationModel>> getConversations() async {
    try {
      final response = await _api.get('/chat/conversations');
      final data = response.data;

      if (data is List) {
        return data.map((c) => ConversationModel.fromJson(c)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [ChatApi] Error getting conversations: $e');
      return [];
    }
  }

  // ===== GET OR CREATE CONVERSATION =====
  Future<ConversationModel?> getOrCreateConversation(String userId) async {
    try {
      final response = await _api.post('/chat/conversations/with/$userId');

      if (response.data != null) {
        return ConversationModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error getting/creating conversation: $e');
      return null;
    }
  }

  // ===== GET CONVERSATION MESSAGES =====
  Future<MessagesResponse> getMessages(
    String conversationId, {
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final response = await _api.get(
        '/chat/conversations/$conversationId/messages',
        queryParameters: {
          'page': page.toString(),
          'limit': limit.toString(),
        },
      );

      if (response.data != null) {
        return MessagesResponse.fromJson(response.data);
      }
      return MessagesResponse(messages: [], total: 0, page: 1, totalPages: 1);
    } catch (e) {
      print('❌ [ChatApi] Error getting messages: $e');
      return MessagesResponse(messages: [], total: 0, page: 1, totalPages: 1);
    }
  }

  // ===== SEND MESSAGE (new conversation) =====
  Future<MessageModel?> sendMessage({
    required String receiverId,
    required String content,
    String type = 'text',
    String? imageUrl,
    double? latitude,
    double? longitude,
    String? locationName,
  }) async {
    try {
      final response = await _api.post('/chat/messages', data: {
        'receiverId': receiverId,
        'content': content,
        'type': type,
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (locationName != null) 'locationName': locationName,
      });

      if (response.data != null) {
        return MessageModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error sending message: $e');
      return null;
    }
  }

  // ===== SEND MESSAGE IN CONVERSATION =====
  Future<MessageModel?> sendMessageInConversation({
    required String conversationId,
    required String content,
    String type = 'text',
    String? imageUrl,
    double? latitude,
    double? longitude,
    String? locationName,
  }) async {
    try {
      final response = await _api.post(
        '/chat/conversations/$conversationId/messages',
        data: {
          'content': content,
          'type': type,
          if (imageUrl != null) 'imageUrl': imageUrl,
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (locationName != null) 'locationName': locationName,
        },
      );

      if (response.data != null) {
        return MessageModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error sending message in conversation: $e');
      return null;
    }
  }

  // ===== MARK MESSAGES AS READ =====
  Future<int> markAsRead(String conversationId) async {
    try {
      final response = await _api.post('/chat/conversations/$conversationId/read');
      return response.data?['markedAsRead'] ?? 0;
    } catch (e) {
      print('❌ [ChatApi] Error marking as read: $e');
      return 0;
    }
  }

  // ===== DELETE MESSAGE =====
  Future<bool> deleteMessage(String messageId) async {
    try {
      final response = await _api.delete('/chat/messages/$messageId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [ChatApi] Error deleting message: $e');
      return false;
    }
  }

  // ===== DELETE CONVERSATION =====
  Future<bool> deleteConversation(String conversationId) async {
    try {
      final response = await _api.delete('/chat/conversations/$conversationId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [ChatApi] Error deleting conversation: $e');
      return false;
    }
  }

  // ===== GET UNREAD COUNT =====
  Future<int> getUnreadCount() async {
    try {
      final response = await _api.get('/chat/unread-count');
      return response.data?['count'] ?? 0;
    } catch (e) {
      print('❌ [ChatApi] Error getting unread count: $e');
      return 0;
    }
  }

  // ===== CHECK IF CAN MESSAGE USER =====
  Future<({bool canMessage, String? reason})> canMessageUser(String userId) async {
    try {
      final response = await _api.get('/chat/can-message/$userId');
      final bool canMsg = response.data?['canMessage'] as bool? ?? false;
      final String? reasonMsg = response.data?['reason'] as String?;
      return (
        canMessage: canMsg,
        reason: reasonMsg,
      );
    } catch (e) {
      print('❌ [ChatApi] Error checking can message: $e');
      return (canMessage: false, reason: 'Error checking permissions');
    }
  }
}
