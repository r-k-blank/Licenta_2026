import 'api_service.dart';

/// Model pentru un mesaj în conversație
class ChatMessage {
  final String? id;
  final String role; // 'user' sau 'assistant'
  final String content;
  final DateTime timestamp;

  ChatMessage({
    this.id,
    required this.role,
    required this.content,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'role': role,
        'content': content,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'],
        role: json['role'] ?? 'assistant',
        content: json['content'] ?? '',
        timestamp: json['createdAt'] != null 
            ? DateTime.parse(json['createdAt']) 
            : DateTime.now(),
      );

  factory ChatMessage.user(String content) => ChatMessage(
        role: 'user',
        content: content,
      );

  factory ChatMessage.assistant(String content) => ChatMessage(
        role: 'assistant',
        content: content,
      );
}

/// Model pentru o conversație AI
class AiConversation {
  final String id;
  final String title;
  final String? generatedTripId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  AiConversation({
    required this.id,
    required this.title,
    this.generatedTripId,
    required this.createdAt,
    required this.updatedAt,
    this.messages = const [],
  });

  factory AiConversation.fromJson(Map<String, dynamic> json) => AiConversation(
        id: json['id'],
        title: json['title'] ?? 'New Conversation',
        generatedTripId: json['generatedTripId'],
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
        messages: (json['messages'] as List<dynamic>?)
                ?.map((m) => ChatMessage.fromJson(m))
                .toList() ??
            [],
      );
}

/// Serviciu pentru comunicarea cu AI-ul (Ollama)
class AiChatService {
  final ApiService _api = ApiService();

  /// Verifică dacă AI-ul este disponibil
  Future<bool> checkHealth() async {
    try {
      final response = await _api.get('/ai/health');
      if (response.statusCode == 200) {
        final data = response.data;
        return data['available'] == true;
      }
      return false;
    } catch (e) {
      print('❌ [AI] Health check failed: $e');
      return false;
    }
  }

  /// Trimite un mesaj către AI și primește răspunsul (fără persistență)
  Future<String> sendMessage(
    String message, {
    List<ChatMessage>? conversationHistory,
    String? tripId,
  }) async {
    try {
      final response = await _api.post('/ai/chat', data: {
        'message': message,
        'tripId': tripId,
        'conversationHistory':
            conversationHistory?.map((m) => m.toJson()).toList() ?? [],
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['message'] ?? 'Nu am putut genera un răspuns.';
      } else {
        throw Exception('AI request failed: ${response.statusMessage}');
      }
    } catch (e) {
      print('❌ [AI] Chat error: $e');
      rethrow;
    }
  }

  // ========== CONVERSATION MANAGEMENT ==========

  /// Creează o conversație nouă
  Future<AiConversation> createConversation({String? title}) async {
    try {
      final response = await _api.post('/ai/conversations', data: {
        'title': title,
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        return AiConversation.fromJson(response.data);
      } else {
        throw Exception('Failed to create conversation');
      }
    } catch (e) {
      print('❌ [AI] Create conversation error: $e');
      rethrow;
    }
  }

  /// Obține toate conversațiile
  Future<List<AiConversation>> getConversations() async {
    try {
      final response = await _api.get('/ai/conversations');

      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((c) => AiConversation.fromJson(c)).toList();
      } else {
        throw Exception('Failed to get conversations');
      }
    } catch (e) {
      print('❌ [AI] Get conversations error: $e');
      rethrow;
    }
  }

  /// Obține o conversație cu toate mesajele
  Future<AiConversation?> getConversation(String conversationId) async {
    try {
      final response = await _api.get('/ai/conversations/$conversationId');

      if (response.statusCode == 200) {
        return AiConversation.fromJson(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [AI] Get conversation error: $e');
      rethrow;
    }
  }

  /// Trimite mesaj într-o conversație existentă
  Future<String> sendMessageToConversation(
    String conversationId,
    String message,
  ) async {
    try {
      final response = await _api.post(
        '/ai/conversations/$conversationId/messages',
        data: {'message': message},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['message'] ?? 'Nu am putut genera un răspuns.';
      } else {
        throw Exception('Failed to send message');
      }
    } catch (e) {
      print('❌ [AI] Send message error: $e');
      rethrow;
    }
  }

  /// Șterge o conversație
  Future<bool> deleteConversation(String conversationId) async {
    try {
      final response = await _api.delete('/ai/conversations/$conversationId');
      return response.statusCode == 200;
    } catch (e) {
      print('❌ [AI] Delete conversation error: $e');
      return false;
    }
  }

  /// Creează un trip din conversația AI
  Future<Map<String, dynamic>?> createTripFromConversation(
    String conversationId, {
    required String title,
    required DateTime startDate,
    double? budget,
  }) async {
    try {
      final response = await _api.post(
        '/ai/conversations/$conversationId/create-trip',
        data: {
          'title': title,
          'startDate': startDate.toIso8601String(),
          'budget': budget,
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      return null;
    } catch (e) {
      print('❌ [AI] Create trip error: $e');
      rethrow;
    }
  }

  /// Generează un itinerariu rapid
  Future<String> generateItinerary({
    required String destination,
    required String days,
    String? interests,
    String? budget,
    String? travelStyle,
  }) async {
    try {
      final response = await _api.post('/ai/generate-itinerary', data: {
        'destination': destination,
        'days': days,
        'interests': interests,
        'budget': budget,
        'travelStyle': travelStyle,
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['itinerary'] ?? 'Nu am putut genera itinerariul.';
      } else {
        throw Exception('Generate itinerary failed: ${response.statusMessage}');
      }
    } catch (e) {
      print('❌ [AI] Generate itinerary error: $e');
      rethrow;
    }
  }
}

/// Instanță globală
final aiChatService = AiChatService();
