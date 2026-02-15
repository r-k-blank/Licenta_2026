import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/datasources/chat_api_service.dart';
import '../../data/models/chat_models.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatApiService _chatApi = ChatApiService();

  // Cache for messages by conversation
  final Map<String, List<MessageModel>> _messagesCache = {};
  final Map<String, int> _currentPages = {};

  ChatBloc() : super(ChatInitial()) {
    on<LoadConversations>(_onLoadConversations);
    on<RefreshConversations>(_onRefreshConversations);
    on<StartConversation>(_onStartConversation);
    on<DeleteConversation>(_onDeleteConversation);
    on<LoadMessages>(_onLoadMessages);
    on<LoadMoreMessages>(_onLoadMoreMessages);
    on<SendMessage>(_onSendMessage);
    on<DeleteMessage>(_onDeleteMessage);
    on<MarkConversationAsRead>(_onMarkAsRead);
    on<NewMessageReceived>(_onNewMessageReceived);
  }

  // ===== LOAD CONVERSATIONS =====
  Future<void> _onLoadConversations(
    LoadConversations event,
    Emitter<ChatState> emit,
  ) async {
    emit(ConversationsLoading());

    try {
      final conversations = await _chatApi.getConversations();
      final unreadCount = await _chatApi.getUnreadCount();

      emit(ConversationsLoaded(
        conversations: conversations,
        totalUnreadCount: unreadCount,
      ));
    } catch (e) {
      emit(ConversationsError(e.toString()));
    }
  }

  // ===== REFRESH CONVERSATIONS =====
  Future<void> _onRefreshConversations(
    RefreshConversations event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final conversations = await _chatApi.getConversations();
      final unreadCount = await _chatApi.getUnreadCount();

      emit(ConversationsLoaded(
        conversations: conversations,
        totalUnreadCount: unreadCount,
      ));
    } catch (e) {
      // Keep current state on refresh error
    }
  }

  // ===== START CONVERSATION =====
  Future<void> _onStartConversation(
    StartConversation event,
    Emitter<ChatState> emit,
  ) async {
    emit(MessagesLoading());

    try {
      final conversation = await _chatApi.getOrCreateConversation(event.userId);

      if (conversation != null) {
        final messagesResponse = await _chatApi.getMessages(conversation.id);

        _messagesCache[conversation.id] = messagesResponse.messages;
        _currentPages[conversation.id] = 1;

        emit(MessagesLoaded(
          conversationId: conversation.id,
          conversation: conversation,
          messages: messagesResponse.messages,
          hasMore: messagesResponse.hasMore,
          currentPage: 1,
        ));
      } else {
        emit(const MessagesError('Could not start conversation'));
      }
    } catch (e) {
      emit(MessagesError(e.toString()));
    }
  }

  // ===== DELETE CONVERSATION =====
  Future<void> _onDeleteConversation(
    DeleteConversation event,
    Emitter<ChatState> emit,
  ) async {
    final success = await _chatApi.deleteConversation(event.conversationId);

    if (success) {
      _messagesCache.remove(event.conversationId);
      _currentPages.remove(event.conversationId);

      // Reload conversations
      add(LoadConversations());
    }
  }

  // ===== LOAD MESSAGES =====
  Future<void> _onLoadMessages(
    LoadMessages event,
    Emitter<ChatState> emit,
  ) async {
    emit(MessagesLoading());

    try {
      final messagesResponse = await _chatApi.getMessages(event.conversationId);

      _messagesCache[event.conversationId] = messagesResponse.messages;
      _currentPages[event.conversationId] = 1;

      // We need the conversation details too
      final conversations = await _chatApi.getConversations();
      final conversation = conversations.firstWhere(
        (c) => c.id == event.conversationId,
        orElse: () => ConversationModel(
          id: event.conversationId,
          otherUser: const ChatUserModel(id: '', username: 'Unknown'),
          lastMessageAt: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );

      emit(MessagesLoaded(
        conversationId: event.conversationId,
        conversation: conversation,
        messages: messagesResponse.messages,
        hasMore: messagesResponse.hasMore,
        currentPage: 1,
      ));

      // Mark as read
      add(MarkConversationAsRead(event.conversationId));
    } catch (e) {
      emit(MessagesError(e.toString()));
    }
  }

  // ===== LOAD MORE MESSAGES =====
  Future<void> _onLoadMoreMessages(
    LoadMoreMessages event,
    Emitter<ChatState> emit,
  ) async {
    final currentState = state;
    if (currentState is! MessagesLoaded || !currentState.hasMore) return;

    try {
      final nextPage = currentState.currentPage + 1;
      final messagesResponse = await _chatApi.getMessages(
        event.conversationId,
        page: nextPage,
      );

      final allMessages = [
        ...messagesResponse.messages,
        ...currentState.messages,
      ];

      _messagesCache[event.conversationId] = allMessages;
      _currentPages[event.conversationId] = nextPage;

      emit(currentState.copyWith(
        messages: allMessages,
        hasMore: messagesResponse.hasMore,
        currentPage: nextPage,
      ));
    } catch (e) {
      // Keep current state on error
    }
  }

  // ===== SEND MESSAGE =====
  Future<void> _onSendMessage(
    SendMessage event,
    Emitter<ChatState> emit,
  ) async {
    final currentState = state;
    if (currentState is! MessagesLoaded) return;

    emit(currentState.copyWith(isSending: true));

    try {
      final message = await _chatApi.sendMessageInConversation(
        conversationId: event.conversationId,
        content: event.content,
        type: event.type.name,
        imageUrl: event.imageUrl,
        latitude: event.latitude,
        longitude: event.longitude,
        locationName: event.locationName,
      );

      if (message != null) {
        final updatedMessages = [...currentState.messages, message];
        _messagesCache[event.conversationId] = updatedMessages;

        emit(currentState.copyWith(
          messages: updatedMessages,
          isSending: false,
        ));
      } else {
        emit(currentState.copyWith(isSending: false));
      }
    } catch (e) {
      emit(currentState.copyWith(isSending: false));
    }
  }

  // ===== DELETE MESSAGE =====
  Future<void> _onDeleteMessage(
    DeleteMessage event,
    Emitter<ChatState> emit,
  ) async {
    final currentState = state;
    if (currentState is! MessagesLoaded) return;

    final success = await _chatApi.deleteMessage(event.messageId);

    if (success) {
      final updatedMessages = currentState.messages
          .where((m) => m.id != event.messageId)
          .toList();

      _messagesCache[event.conversationId] = updatedMessages;

      emit(currentState.copyWith(messages: updatedMessages));
    }
  }

  // ===== MARK AS READ =====
  Future<void> _onMarkAsRead(
    MarkConversationAsRead event,
    Emitter<ChatState> emit,
  ) async {
    await _chatApi.markAsRead(event.conversationId);
  }

  // ===== NEW MESSAGE RECEIVED (real-time) =====
  void _onNewMessageReceived(
    NewMessageReceived event,
    Emitter<ChatState> emit,
  ) {
    final currentState = state;
    
    print('💬 [ChatBloc] NewMessageReceived - state: ${currentState.runtimeType}');
    print('💬 [ChatBloc] Message: ${event.message.content} (isOwn: ${event.message.isOwn})');

    if (currentState is MessagesLoaded &&
        currentState.conversationId == event.conversationId) {
      // Skip if it's our own message (already added locally when sent)
      if (event.message.isOwn) {
        print('💬 [ChatBloc] Skipping - own message');
        return;
      }
      
      // Skip if message already exists (prevent duplicates)
      final messageExists = currentState.messages.any((m) => m.id == event.message.id);
      if (messageExists) {
        print('💬 [ChatBloc] Skipping - message already exists');
        return;
      }
      
      // Add to current chat
      print('💬 [ChatBloc] Adding message to chat (${currentState.messages.length} -> ${currentState.messages.length + 1})');
      final updatedMessages = [...currentState.messages, event.message];
      _messagesCache[event.conversationId] = updatedMessages;

      emit(currentState.copyWith(messages: updatedMessages));

      // Mark as read since we're viewing
      add(MarkConversationAsRead(event.conversationId));
    } else if (currentState is ConversationsLoaded) {
      // Update conversation list
      add(RefreshConversations());
    }
  }
}
