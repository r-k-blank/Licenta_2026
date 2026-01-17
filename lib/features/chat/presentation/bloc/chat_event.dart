import 'package:equatable/equatable.dart';
import '../../data/models/chat_models.dart';

abstract class ChatEvent extends Equatable {
  const ChatEvent();

  @override
  List<Object?> get props => [];
}

// ===== CONVERSATION EVENTS =====
class LoadConversations extends ChatEvent {}

class RefreshConversations extends ChatEvent {}

class StartConversation extends ChatEvent {
  final String userId;

  const StartConversation(this.userId);

  @override
  List<Object> get props => [userId];
}

class DeleteConversation extends ChatEvent {
  final String conversationId;

  const DeleteConversation(this.conversationId);

  @override
  List<Object> get props => [conversationId];
}

// ===== MESSAGE EVENTS =====
class LoadMessages extends ChatEvent {
  final String conversationId;

  const LoadMessages(this.conversationId);

  @override
  List<Object> get props => [conversationId];
}

class LoadMoreMessages extends ChatEvent {
  final String conversationId;

  const LoadMoreMessages(this.conversationId);

  @override
  List<Object> get props => [conversationId];
}

class SendMessage extends ChatEvent {
  final String conversationId;
  final String content;
  final MessageType type;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
  final String? locationName;

  const SendMessage({
    required this.conversationId,
    required this.content,
    this.type = MessageType.text,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.locationName,
  });

  @override
  List<Object?> get props => [
        conversationId,
        content,
        type,
        imageUrl,
        latitude,
        longitude,
        locationName,
      ];
}

class DeleteMessage extends ChatEvent {
  final String messageId;
  final String conversationId;

  const DeleteMessage({
    required this.messageId,
    required this.conversationId,
  });

  @override
  List<Object> get props => [messageId, conversationId];
}

class MarkConversationAsRead extends ChatEvent {
  final String conversationId;

  const MarkConversationAsRead(this.conversationId);

  @override
  List<Object> get props => [conversationId];
}

// ===== NEW MESSAGE RECEIVED (for real-time updates) =====
class NewMessageReceived extends ChatEvent {
  final MessageModel message;
  final String conversationId;

  const NewMessageReceived({
    required this.message,
    required this.conversationId,
  });

  @override
  List<Object> get props => [message, conversationId];
}
