import '../../../../core/services/api_service.dart';
import '../models/chat_models.dart';

class ChatApiService {
  final ApiService _api = ApiService();

  Future<List<ConversationModel>> getConversations() async {
    try {
      final response = await _api.get('/chat/conversations');
      final data = response.data;
      if (data is List) {
        return data
            .map((c) => ConversationModel.fromJson(c as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      print('❌ [ChatApi] Error getting conversations: $e');
      return [];
    }
  }

  Future<ConversationModel?> getOrCreateConversation(String userId) async {
    try {
      final response = await _api.post('/chat/conversations/with/$userId');
      if (response.data != null) {
        return ConversationModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error getting/creating conversation: $e');
      return null;
    }
  }

  Future<ConversationModel?> createGroupConversation({
    required String name,
    required List<String> memberIds,
    String? avatar,
  }) async {
    try {
      final response = await _api.post('/chat/groups', data: {
        'name': name,
        'memberIds': memberIds,
        if (avatar != null) 'avatar': avatar,
      });
      if (response.data != null) {
        return ConversationModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error creating group conversation: $e');
      return null;
    }
  }

  Future<ConversationModel?> addMembers({
    required String conversationId,
    required List<String> memberIds,
  }) async {
    try {
      final response = await _api.post(
        '/chat/conversations/$conversationId/members',
        data: {'memberIds': memberIds},
      );
      if (response.data != null) {
        return ConversationModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error adding members: $e');
      return null;
    }
  }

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
        return MessagesResponse.fromJson(response.data as Map<String, dynamic>);
      }
      return MessagesResponse(messages: [], total: 0, page: 1, totalPages: 1);
    } catch (e) {
      print('❌ [ChatApi] Error getting messages: $e');
      return MessagesResponse(messages: [], total: 0, page: 1, totalPages: 1);
    }
  }

  Future<MessagesResponse> searchMessages({
    required String conversationId,
    required String query,
    int page = 1,
    int limit = 30,
  }) async {
    try {
      final response = await _api.get(
        '/chat/conversations/$conversationId/messages/search',
        queryParameters: {
          'q': query,
          'page': page.toString(),
          'limit': limit.toString(),
        },
      );
      if (response.data != null) {
        return MessagesResponse.fromJson(response.data as Map<String, dynamic>);
      }
      return MessagesResponse(messages: [], total: 0, page: 1, totalPages: 1);
    } catch (e) {
      print('❌ [ChatApi] Error searching messages: $e');
      return MessagesResponse(messages: [], total: 0, page: 1, totalPages: 1);
    }
  }

  Future<MessageModel?> sendMessage({
    required String receiverId,
    required String content,
    String type = 'text',
    String? imageUrl,
    String? audioUrl,
    int? durationMs,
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
        if (audioUrl != null) 'audioUrl': audioUrl,
        if (durationMs != null) 'durationMs': durationMs,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (locationName != null) 'locationName': locationName,
      });

      if (response.data != null) {
        return MessageModel.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error sending message: $e');
      return null;
    }
  }

  Future<MessageModel?> sendMessageInConversation({
    required String conversationId,
    required String content,
    String type = 'text',
    String? imageUrl,
    String? audioUrl,
    int? durationMs,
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
          if (audioUrl != null) 'audioUrl': audioUrl,
          if (durationMs != null) 'durationMs': durationMs,
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (locationName != null) 'locationName': locationName,
        },
      );

      if (response.data != null) {
        return MessageModel.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error sending message in conversation: $e');
      return null;
    }
  }

  Future<MessageModel?> editMessage({
    required String messageId,
    required String content,
  }) async {
    try {
      final response = await _api.patch('/chat/messages/$messageId', data: {
        'content': content,
      });
      if (response.data != null) {
        return MessageModel.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error editing message: $e');
      return null;
    }
  }

  Future<MessageModel?> forwardMessage({
    required String messageId,
    String? receiverId,
    String? targetConversationId,
  }) async {
    try {
      final response = await _api.post('/chat/messages/$messageId/forward', data: {
        if (receiverId != null) 'receiverId': receiverId,
        if (targetConversationId != null)
          'targetConversationId': targetConversationId,
      });
      if (response.data != null) {
        return MessageModel.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('❌ [ChatApi] Error forwarding message: $e');
      return null;
    }
  }

  Future<int> markAsRead(String conversationId) async {
    try {
      final response = await _api.post('/chat/conversations/$conversationId/read');
      return response.data?['markedAsRead'] ?? 0;
    } catch (e) {
      print('❌ [ChatApi] Error marking as read: $e');
      return 0;
    }
  }

  Future<bool> deleteMessage(String messageId) async {
    try {
      final response = await _api.delete('/chat/messages/$messageId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [ChatApi] Error deleting message: $e');
      return false;
    }
  }

  Future<bool> muteConversation(String conversationId, {int? durationHours}) async {
    try {
      final response = await _api.post('/chat/conversations/$conversationId/mute', data: {
        if (durationHours != null) 'durationHours': durationHours,
      });
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [ChatApi] Error muting conversation: $e');
      return false;
    }
  }

  Future<bool> unmuteConversation(String conversationId) async {
    try {
      final response = await _api.delete('/chat/conversations/$conversationId/mute');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [ChatApi] Error unmuting conversation: $e');
      return false;
    }
  }

  Future<bool> deleteConversation(String conversationId) async {
    try {
      final response = await _api.delete('/chat/conversations/$conversationId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [ChatApi] Error deleting conversation: $e');
      return false;
    }
  }

  Future<int> getUnreadCount() async {
    try {
      final response = await _api.get('/chat/unread-count');
      return response.data?['count'] ?? 0;
    } catch (e) {
      print('❌ [ChatApi] Error getting unread count: $e');
      return 0;
    }
  }

  Future<({bool canMessage, String? reason})> canMessageUser(String userId) async {
    try {
      final response = await _api.get('/chat/can-message/$userId');
      final canMsg = response.data?['canMessage'] as bool? ?? false;
      final reasonMsg = response.data?['reason'] as String?;
      return (canMessage: canMsg, reason: reasonMsg);
    } catch (e) {
      print('❌ [ChatApi] Error checking can message: $e');
      return (canMessage: false, reason: 'Error checking permissions');
    }
  }
}
