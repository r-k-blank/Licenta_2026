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
  final String? audioUrl;
  final int? durationMs;
  final double? latitude;
  final double? longitude;
  final String? locationName;

  const SendMessage({
    required this.conversationId,
    required this.content,
    this.type = MessageType.text,
    this.imageUrl,
    this.audioUrl,
    this.durationMs,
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
        audioUrl,
        durationMs,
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

class EditMessage extends ChatEvent {
  final String messageId;
  final String conversationId;
  final String content;

  const EditMessage({
    required this.messageId,
    required this.conversationId,
    required this.content,
  });

  @override
  List<Object> get props => [messageId, conversationId, content];
}

class ForwardMessage extends ChatEvent {
  final String messageId;
  final String sourceConversationId;
  final String targetConversationId;

  const ForwardMessage({
    required this.messageId,
    required this.sourceConversationId,
    required this.targetConversationId,
  });

  @override
  List<Object> get props => [messageId, sourceConversationId, targetConversationId];
}

class SearchMessages extends ChatEvent {
  final String conversationId;
  final String query;

  const SearchMessages({
    required this.conversationId,
    required this.query,
  });

  @override
  List<Object> get props => [conversationId, query];
}

class ClearMessageSearch extends ChatEvent {
  final String conversationId;

  const ClearMessageSearch(this.conversationId);

  @override
  List<Object> get props => [conversationId];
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

class MessageUpdatedReceived extends ChatEvent {
  final MessageModel message;
  final String conversationId;

  const MessageUpdatedReceived({
    required this.message,
    required this.conversationId,
  });

  @override
  List<Object> get props => [message, conversationId];
}

class MessageDeletedReceived extends ChatEvent {
  final String messageId;
  final String conversationId;

  const MessageDeletedReceived({
    required this.messageId,
    required this.conversationId,
  });

  @override
  List<Object> get props => [messageId, conversationId];
}

class MessageReadReceiptReceived extends ChatEvent {
  final String conversationId;
  final String readerId;
  final DateTime readAt;

  const MessageReadReceiptReceived({
    required this.conversationId,
    required this.readerId,
    required this.readAt,
  });

  @override
  List<Object> get props => [conversationId, readerId, readAt];
}

class MuteConversation extends ChatEvent {
  final String conversationId;
  final int? durationHours;

  const MuteConversation(this.conversationId, {this.durationHours});

  @override
  List<Object?> get props => [conversationId, durationHours];
}

class UnmuteConversation extends ChatEvent {
  final String conversationId;

  const UnmuteConversation(this.conversationId);

  @override
  List<Object> get props => [conversationId];
}
