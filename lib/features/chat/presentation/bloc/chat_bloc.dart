import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../data/datasources/chat_api_service.dart';
import '../../data/datasources/chat_offline_service.dart';
import '../../data/models/chat_models.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatApiService _chatApi = ChatApiService();
  final ChatOfflineService _offline = ChatOfflineService.instance;

  final Map<String, List<MessageModel>> _messagesCache = {};
  final Map<String, int> _currentPages = {};
  StreamSubscription<bool>? _connectivitySub;
  bool _isOnline = ConnectivityService.instance.isOnline;

  ChatBloc() : super(ChatInitial()) {
    on<LoadConversations>(_onLoadConversations);
    on<RefreshConversations>(_onRefreshConversations);
    on<StartConversation>(_onStartConversation);
    on<DeleteConversation>(_onDeleteConversation);
    on<LoadMessages>(_onLoadMessages);
    on<LoadMoreMessages>(_onLoadMoreMessages);
    on<SendMessage>(_onSendMessage);
    on<DeleteMessage>(_onDeleteMessage);
    on<EditMessage>(_onEditMessage);
    on<ForwardMessage>(_onForwardMessage);
    on<SearchMessages>(_onSearchMessages);
    on<ClearMessageSearch>(_onClearMessageSearch);
    on<MarkConversationAsRead>(_onMarkAsRead);
    on<NewMessageReceived>(_onNewMessageReceived);
    on<MessageUpdatedReceived>(_onMessageUpdatedReceived);
    on<MessageDeletedReceived>(_onMessageDeletedReceived);
    on<MessageReadReceiptReceived>(_onMessageReadReceiptReceived);
    on<MuteConversation>(_onMuteConversation);
    on<UnmuteConversation>(_onUnmuteConversation);

    _connectivitySub = ConnectivityService.instance.connectivityStream.listen(
      (isOnline) {
        _isOnline = isOnline;
        if (isOnline) {
          _syncPendingMessages().then((synced) {
            if (synced > 0) {
              final current = state;
              if (current is MessagesLoaded) {
                add(LoadMessages(current.conversationId));
              } else {
                add(RefreshConversations());
              }
            }
          });
        }
      },
    );
  }

  @override
  Future<void> close() {
    _connectivitySub?.cancel();
    return super.close();
  }

  Future<void> _onLoadConversations(
    LoadConversations event,
    Emitter<ChatState> emit,
  ) async {
    emit(ConversationsLoading());
    if (_isOnline) {
      try {
        final conversations = await _chatApi.getConversations();
        final unreadCount = await _chatApi.getUnreadCount();
        await _offline.cacheConversations(conversations);
        emit(
          ConversationsLoaded(
            conversations: conversations,
            totalUnreadCount: unreadCount,
          ),
        );
        return;
      } catch (_) {}
    }

    final cached = await _offline.getCachedConversations();
    emit(ConversationsLoaded(conversations: cached, totalUnreadCount: 0));
  }

  Future<void> _onRefreshConversations(
    RefreshConversations event,
    Emitter<ChatState> emit,
  ) async {
    if (!_isOnline) return;
    try {
      final conversations = await _chatApi.getConversations();
      final unreadCount = await _chatApi.getUnreadCount();
      await _offline.cacheConversations(conversations);

      final current = state;
      if (current is MessagesLoaded) {
        return;
      }

      emit(
        ConversationsLoaded(
          conversations: conversations,
          totalUnreadCount: unreadCount,
        ),
      );
    } catch (_) {}
  }

  Future<void> _onStartConversation(
    StartConversation event,
    Emitter<ChatState> emit,
  ) async {
    emit(MessagesLoading());
    try {
      final conversation = await _chatApi.getOrCreateConversation(event.userId);
      if (conversation == null) {
        emit(const MessagesError('Could not start conversation'));
        return;
      }
      add(LoadMessages(conversation.id));
    } catch (e) {
      emit(MessagesError(e.toString()));
    }
  }

  Future<void> _onDeleteConversation(
    DeleteConversation event,
    Emitter<ChatState> emit,
  ) async {
    final success = await _chatApi.deleteConversation(event.conversationId);
    if (success) {
      _messagesCache.remove(event.conversationId);
      _currentPages.remove(event.conversationId);
      add(LoadConversations());
    }
  }

  Future<void> _onLoadMessages(
    LoadMessages event,
    Emitter<ChatState> emit,
  ) async {
    emit(MessagesLoading());
    try {
      if (_isOnline) {
        await _syncPendingMessages();
      }

      MessagesResponse messagesResponse;
      if (_isOnline) {
        messagesResponse = await _chatApi.getMessages(event.conversationId);
        await _offline.cacheMessages(event.conversationId, messagesResponse.messages);
      } else {
        final cached = await _offline.getCachedMessages(event.conversationId);
        messagesResponse = MessagesResponse(
          messages: cached,
          total: cached.length,
          page: 1,
          totalPages: 1,
        );
      }

      _messagesCache[event.conversationId] = messagesResponse.messages;
      _currentPages[event.conversationId] = 1;

      final conversations = _isOnline
          ? await _chatApi.getConversations()
          : await _offline.getCachedConversations();
      final conversation = conversations.firstWhere(
        (c) => c.id == event.conversationId,
        orElse: () => ConversationModel(
          id: event.conversationId,
          otherUser: const ChatUserModel(id: '', username: 'Unknown'),
          lastMessageAt: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );

      emit(
        MessagesLoaded(
          conversationId: event.conversationId,
          conversation: conversation,
          messages: messagesResponse.messages,
          hasMore: messagesResponse.hasMore,
          currentPage: 1,
        ),
      );

      if (_isOnline) {
        add(MarkConversationAsRead(event.conversationId));
      }
    } catch (_) {
      final cached = await _offline.getCachedMessages(event.conversationId);
      ConversationModel conversation;
      try {
        final conversations = _isOnline
            ? await _chatApi.getConversations()
            : await _offline.getCachedConversations();
        conversation = conversations.firstWhere(
          (c) => c.id == event.conversationId,
          orElse: () => ConversationModel(
            id: event.conversationId,
            otherUser: const ChatUserModel(id: '', username: 'Unknown'),
            lastMessageAt: DateTime.now(),
            createdAt: DateTime.now(),
          ),
        );
      } catch (_) {
        conversation = ConversationModel(
          id: event.conversationId,
          otherUser: const ChatUserModel(id: '', username: 'Unknown'),
          lastMessageAt: DateTime.now(),
          createdAt: DateTime.now(),
        );
      }
      emit(
        MessagesLoaded(
          conversationId: event.conversationId,
          conversation: conversation,
          messages: cached,
          hasMore: false,
          currentPage: 1,
        ),
      );
    }
  }

  Future<void> _onLoadMoreMessages(
    LoadMoreMessages event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded || !current.hasMore || !_isOnline) return;
    try {
      final nextPage = current.currentPage + 1;
      final response = await _chatApi.getMessages(
        event.conversationId,
        page: nextPage,
      );
      final all = [...response.messages, ...current.messages];
      _messagesCache[event.conversationId] = all;
      _currentPages[event.conversationId] = nextPage;
      await _offline.cacheMessages(event.conversationId, all);
      emit(
        current.copyWith(
          messages: all,
          hasMore: response.hasMore,
          currentPage: nextPage,
        ),
      );
    } catch (_) {}
  }

  Future<void> _onSendMessage(
    SendMessage event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded) return;

    emit(current.copyWith(isSending: true));

    if (!_isOnline) {
      final localId = 'local_${DateTime.now().microsecondsSinceEpoch}';
      final localMessage = MessageModel(
        id: localId,
        content: event.content,
        type: event.type,
        senderId: 'me',
        senderName: 'You',
        isOwn: true,
        isRead: false,
        imageUrl: event.imageUrl,
        audioUrl: event.audioUrl,
        latitude: event.latitude,
        longitude: event.longitude,
        locationName: event.locationName,
        createdAt: DateTime.now(),
        isPending: true,
      );

      final updated = [...current.messages, localMessage];
      _messagesCache[event.conversationId] = updated;
      await _offline.cacheMessages(event.conversationId, updated);
      await _offline.queuePendingMessage(
        localId: localId,
        conversationId: event.conversationId,
        payload: {
          'content': event.content,
          'type': event.type.name,
          'imageUrl': event.imageUrl,
          'audioUrl': event.audioUrl,
          'durationMs': event.durationMs,
          'latitude': event.latitude,
          'longitude': event.longitude,
          'locationName': event.locationName,
        },
      );

      emit(current.copyWith(messages: updated, isSending: false));
      return;
    }

    try {
      final message = await _chatApi.sendMessageInConversation(
        conversationId: event.conversationId,
        content: event.content,
        type: event.type.name,
        imageUrl: event.imageUrl,
        audioUrl: event.audioUrl,
        durationMs: event.durationMs,
        latitude: event.type == MessageType.location ? event.latitude : null,
        longitude: event.type == MessageType.location ? event.longitude : null,
        locationName: event.locationName,
      );

      if (message != null) {
        final updated = [...current.messages, message];
        _messagesCache[event.conversationId] = updated;
        await _offline.cacheMessages(event.conversationId, updated);
        emit(current.copyWith(messages: updated, isSending: false));
      } else {
        emit(current.copyWith(isSending: false));
      }
    } catch (_) {
      emit(current.copyWith(isSending: false));
    }
  }

  Future<void> _onDeleteMessage(
    DeleteMessage event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded) return;

    final success = _isOnline ? await _chatApi.deleteMessage(event.messageId) : true;
    if (!success) return;

    final updated = current.messages.where((m) => m.id != event.messageId).toList();
    _messagesCache[event.conversationId] = updated;
    await _offline.removeCachedMessage(event.conversationId, event.messageId);
    await _offline.cacheMessages(event.conversationId, updated);
    emit(current.copyWith(messages: updated));
  }

  Future<void> _onEditMessage(
    EditMessage event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded || !_isOnline) return;

    final edited = await _chatApi.editMessage(
      messageId: event.messageId,
      content: event.content,
    );
    if (edited == null) return;

    final updated = current.messages
        .map((m) => m.id == event.messageId ? edited : m)
        .toList();
    _messagesCache[event.conversationId] = updated;
    await _offline.cacheMessages(event.conversationId, updated);
    emit(current.copyWith(messages: updated));
  }

  Future<void> _onForwardMessage(
    ForwardMessage event,
    Emitter<ChatState> emit,
  ) async {
    if (!_isOnline) return;
    final forwarded = await _chatApi.forwardMessage(
      messageId: event.messageId,
      targetConversationId: event.targetConversationId,
    );
    if (forwarded == null) return;

    final current = state;
    if (current is MessagesLoaded &&
        current.conversationId == event.targetConversationId) {
      final updated = [...current.messages, forwarded];
      _messagesCache[event.targetConversationId] = updated;
      await _offline.cacheMessages(event.targetConversationId, updated);
      emit(current.copyWith(messages: updated));
    }
  }

  Future<void> _onSearchMessages(
    SearchMessages event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded) return;

    final q = event.query.trim();
    if (q.isEmpty) {
      emit(current.copyWith(isSearching: false, searchQuery: '', searchResults: []));
      return;
    }

    if (!_isOnline) {
      final results = current.messages
          .where((m) => m.content.toLowerCase().contains(q.toLowerCase()))
          .toList();
      emit(
        current.copyWith(
          isSearching: true,
          searchQuery: q,
          searchResults: results,
        ),
      );
      return;
    }

    final response = await _chatApi.searchMessages(
      conversationId: event.conversationId,
      query: q,
    );
    emit(
      current.copyWith(
        isSearching: true,
        searchQuery: q,
        searchResults: response.messages,
      ),
    );
  }

  void _onClearMessageSearch(
    ClearMessageSearch event,
    Emitter<ChatState> emit,
  ) {
    final current = state;
    if (current is! MessagesLoaded || current.conversationId != event.conversationId) {
      return;
    }
    emit(current.copyWith(isSearching: false, searchQuery: '', searchResults: []));
  }

  Future<void> _onMarkAsRead(
    MarkConversationAsRead event,
    Emitter<ChatState> emit,
  ) async {
    if (_isOnline) {
      await _chatApi.markAsRead(event.conversationId);
    }
  }

  void _onNewMessageReceived(
    NewMessageReceived event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is MessagesLoaded && current.conversationId == event.conversationId) {
      if (event.message.isOwn) return;
      if (current.messages.any((m) => m.id == event.message.id)) return;

      final updated = [...current.messages, event.message];
      _messagesCache[event.conversationId] = updated;
      await _offline.cacheMessages(event.conversationId, updated);
      emit(current.copyWith(messages: updated));

      if (_isOnline) {
        add(MarkConversationAsRead(event.conversationId));
      }
    } else if (current is ConversationsLoaded) {
      add(RefreshConversations());
    }
  }

  void _onMessageUpdatedReceived(
    MessageUpdatedReceived event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded || current.conversationId != event.conversationId) {
      return;
    }

    final updated = current.messages
        .map((m) => m.id == event.message.id ? event.message : m)
        .toList();
    _messagesCache[event.conversationId] = updated;
    await _offline.cacheMessages(event.conversationId, updated);
    emit(current.copyWith(messages: updated));
  }

  void _onMessageDeletedReceived(
    MessageDeletedReceived event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded || current.conversationId != event.conversationId) {
      return;
    }

    final updated = current.messages.where((m) => m.id != event.messageId).toList();
    _messagesCache[event.conversationId] = updated;
    await _offline.cacheMessages(event.conversationId, updated);
    emit(current.copyWith(messages: updated));
  }

  void _onMessageReadReceiptReceived(
    MessageReadReceiptReceived event,
    Emitter<ChatState> emit,
  ) async {
    final current = state;
    if (current is! MessagesLoaded || current.conversationId != event.conversationId) {
      return;
    }

    final updated = current.messages
        .map(
          (m) => m.isOwn && m.createdAt.isBefore(event.readAt)
              ? m.copyWith(isRead: true, readAt: event.readAt)
              : m,
        )
        .toList();
    _messagesCache[event.conversationId] = updated;
    await _offline.cacheMessages(event.conversationId, updated);
    emit(current.copyWith(messages: updated));
  }

  Future<void> _onMuteConversation(
    MuteConversation event,
    Emitter<ChatState> emit,
  ) async {
    if (!_isOnline) return;
    final success = await _chatApi.muteConversation(
      event.conversationId,
      durationHours: event.durationHours,
    );
    if (!success) return;
    final current = state;
    if (current is MessagesLoaded && current.conversationId == event.conversationId) {
      emit(
        current.copyWith(
          conversation: current.conversation.copyWith(isMuted: true),
        ),
      );
    }
  }

  Future<void> _onUnmuteConversation(
    UnmuteConversation event,
    Emitter<ChatState> emit,
  ) async {
    if (!_isOnline) return;
    final success = await _chatApi.unmuteConversation(event.conversationId);
    if (!success) return;
    final current = state;
    if (current is MessagesLoaded && current.conversationId == event.conversationId) {
      emit(
        current.copyWith(
          conversation: current.conversation.copyWith(
            isMuted: false,
            mutedUntil: null,
          ),
        ),
      );
    }
  }

  Future<int> _syncPendingMessages() async {
    if (!_isOnline) return 0;

    final pending = await _offline.getPendingMessages();
    int synced = 0;
    for (final item in pending) {
      try {
        final payload = item['payload'] as Map<String, dynamic>;
        final sent = await _chatApi.sendMessageInConversation(
          conversationId: item['conversationId'] as String,
          content: payload['content'] ?? '',
          type: payload['type'] ?? 'text',
          imageUrl: payload['imageUrl'],
          audioUrl: payload['audioUrl'],
          durationMs: payload['durationMs'],
          latitude: payload['latitude']?.toDouble(),
          longitude: payload['longitude']?.toDouble(),
          locationName: payload['locationName'],
        );
        if (sent != null) {
          synced++;
          await _offline.removePendingMessage(item['localId'] as String);
          await _offline.removeCachedMessage(
            item['conversationId'] as String,
            item['localId'] as String,
          );
          await _offline.cacheMessage(item['conversationId'] as String, sent);
        }
      } catch (_) {}
    }
    return synced;
  }
}
