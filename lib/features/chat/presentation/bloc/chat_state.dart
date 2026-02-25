import 'package:equatable/equatable.dart';
import '../../data/models/chat_models.dart';

abstract class ChatState extends Equatable {
  const ChatState();

  @override
  List<Object?> get props => [];
}

// ===== INITIAL =====
class ChatInitial extends ChatState {}

// ===== CONVERSATIONS STATES =====
class ConversationsLoading extends ChatState {}

class ConversationsLoaded extends ChatState {
  final List<ConversationModel> conversations;
  final int totalUnreadCount;

  const ConversationsLoaded({
    required this.conversations,
    this.totalUnreadCount = 0,
  });

  @override
  List<Object> get props => [conversations, totalUnreadCount];

  ConversationsLoaded copyWith({
    List<ConversationModel>? conversations,
    int? totalUnreadCount,
  }) {
    return ConversationsLoaded(
      conversations: conversations ?? this.conversations,
      totalUnreadCount: totalUnreadCount ?? this.totalUnreadCount,
    );
  }
}

class ConversationsError extends ChatState {
  final String message;

  const ConversationsError(this.message);

  @override
  List<Object> get props => [message];
}

// ===== MESSAGES STATES =====
class MessagesLoading extends ChatState {}

class MessagesLoaded extends ChatState {
  final String conversationId;
  final ConversationModel conversation;
  final List<MessageModel> messages;
  final bool hasMore;
  final int currentPage;
  final bool isSending;
  final bool isSearching;
  final String searchQuery;
  final List<MessageModel> searchResults;

  const MessagesLoaded({
    required this.conversationId,
    required this.conversation,
    required this.messages,
    this.hasMore = false,
    this.currentPage = 1,
    this.isSending = false,
    this.isSearching = false,
    this.searchQuery = '',
    this.searchResults = const [],
  });

  @override
  List<Object> get props => [
        conversationId,
        conversation,
        messages,
        hasMore,
        currentPage,
        isSending,
        isSearching,
        searchQuery,
        searchResults,
      ];

  MessagesLoaded copyWith({
    String? conversationId,
    ConversationModel? conversation,
    List<MessageModel>? messages,
    bool? hasMore,
    int? currentPage,
    bool? isSending,
    bool? isSearching,
    String? searchQuery,
    List<MessageModel>? searchResults,
  }) {
    return MessagesLoaded(
      conversationId: conversationId ?? this.conversationId,
      conversation: conversation ?? this.conversation,
      messages: messages ?? this.messages,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      isSending: isSending ?? this.isSending,
      isSearching: isSearching ?? this.isSearching,
      searchQuery: searchQuery ?? this.searchQuery,
      searchResults: searchResults ?? this.searchResults,
    );
  }
}

class MessagesError extends ChatState {
  final String message;

  const MessagesError(this.message);

  @override
  List<Object> get props => [message];
}

// ===== SENDING STATE =====
class MessageSending extends ChatState {}

class MessageSent extends ChatState {
  final MessageModel message;

  const MessageSent(this.message);

  @override
  List<Object> get props => [message];
}

class MessageSendError extends ChatState {
  final String message;

  const MessageSendError(this.message);

  @override
  List<Object> get props => [message];
}
