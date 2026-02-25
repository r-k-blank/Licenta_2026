import 'dart:async';
import 'package:flutter/foundation.dart';
import 'websocket_service.dart';
import 'local_notification_service.dart';
import 'ntfy_service.dart';
import 'api_service.dart';
import 'background_notification_service.dart';

/// Service pentru gestionarea push notifications în timp real
/// Folosește WebSockets + ntfy + Local Notifications (fără Firebase)
/// 
/// Funcționare:
/// - WebSocket: notificări când app-ul e deschis
/// - Background Service + ntfy: notificări când app-ul e închis
/// - Local Notifications: afișare pe dispozitiv
class PushNotificationService {
  static final PushNotificationService _instance = PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  final WebSocketService _wsService = WebSocketService();
  final LocalNotificationService _localNotifications = LocalNotificationService();
  final NtfyService _ntfyService = NtfyService();
  final ApiService _apiService = ApiService();
  final BackgroundNotificationService _backgroundService = BackgroundNotificationService();
  
  StreamSubscription? _notificationSubscription;
  StreamSubscription? _messageSubscription;
  StreamSubscription? _connectionSubscription;
  
  bool _isInitialized = false;
  bool _isInForeground = true;
  
  // Conversația activă (pentru a nu afișa notificări când ești în chat)
  String? _activeConversationId;
  
  // Pentru serviciul background
  String? _currentUserId;
  String? _currentNtfyTopic;

  // Callbacks pentru UI
  Function(NotificationPayload)? _onForegroundNotification;
  Function(NotificationPayload)? _onNotificationTap;
  Function(Map<String, dynamic>)? _onNewMessage;
  Function(bool)? _onConnectionChanged;

  // Stream pentru notificări (pentru UI reactive)
  Stream<Map<String, dynamic>> get notificationStream => _wsService.notifications;
  Stream<Map<String, dynamic>> get messageStream => _wsService.messages;
  Stream<Map<String, dynamic>> get messageUpdatedStream =>
      _wsService.updatedMessages;
  Stream<Map<String, dynamic>> get messageDeletedStream =>
      _wsService.deletedMessages;
  Stream<Map<String, dynamic>> get messageReadStream => _wsService.readReceipts;
  Stream<Map<String, dynamic>> get typingStream => _wsService.typingIndicators;
  bool get isConnected => _wsService.isConnected;

  /// Inițializează serviciul de push notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Inițializează notificările locale
      await _localNotifications.initialize();
      
      // Inițializează serviciul background
      await _backgroundService.initialize();
      
      // Setează handler pentru tap pe notificare
      _localNotifications.onNotificationTap = _handleNotificationTap;
      
      _isInitialized = true;
      print('✅ [PushNotification] Service initialized');
    } catch (e) {
      print('❌ [PushNotification] Error initializing: $e');
    }
  }

  /// Conectează la WebSocket cu token-ul de autentificare
  Future<void> connect(String authToken, {String? userId}) async {
    if (!_isInitialized) {
      await initialize();
    }
    
    _currentUserId = userId;

    // Conectează WebSocket (pentru când app-ul e deschis)
    await _wsService.connect(authToken);

    // Conectează la ntfy (pentru când app-ul e închis)
    await _connectToNtfy();

    // Ascultă pentru notificări WebSocket
    _notificationSubscription?.cancel();
    _notificationSubscription = _wsService.notifications.listen(_handleNotification);

    // Ascultă pentru mesaje WebSocket
    _messageSubscription?.cancel();
    _messageSubscription = _wsService.messages.listen(_handleMessage);

    // Ascultă pentru schimbări de conexiune
    _connectionSubscription?.cancel();
    _connectionSubscription = _wsService.events
        .where((e) => e.type == WSEventType.connected || e.type == WSEventType.disconnected)
        .listen((event) {
      _onConnectionChanged?.call(event.type == WSEventType.connected);
    });

    print('✅ [PushNotification] Connected to real-time notifications');
  }

  /// Conectează la ntfy pentru notificări background
  Future<void> _connectToNtfy() async {
    try {
      // Obține topic-ul unic pentru acest user de la backend
      final response = await _apiService.get('/notifications/push-topic');
      final topic = response.data['topic'] as String?;
      final ntfyUrl = response.data['ntfyUrl'] as String? ?? 'http://192.168.1.7:8090';
      
      if (topic != null) {
        _currentNtfyTopic = topic;
        print('📱 [ntfy] Got topic: $topic');
        
        // Conectează ntfy în foreground
        await _ntfyService.connect(topic);
        
        // Pornește serviciul background pentru notificări când app-ul e închis
        if (_currentUserId != null) {
          await _backgroundService.startService(
            userId: _currentUserId!,
            ntfyUrl: ntfyUrl,
            topic: topic,
          );
          print('✅ [BackgroundService] Started for background notifications');
        }
        
        // Setează callback pentru notificări ntfy
        _ntfyService.onNotificationReceived = (data) {
          // Când primim notificare prin ntfy, actualizăm UI-ul
          _onForegroundNotification?.call(NotificationPayload(
            id: data['id'] ?? '',
            title: data['title'] ?? '',
            body: data['message'] ?? '',
            type: data['type'] ?? 'notification',
            data: data,
          ));
        };
      }
    } catch (e) {
      print('⚠️ [ntfy] Failed to connect: $e');
      // Nu e critic - WebSocket-ul va funcționa pentru când app-ul e deschis
    }
  }

  /// Setează conversația activă (pentru a nu afișa notificări când ești în chat)
  void setActiveConversation(String? conversationId) {
    _activeConversationId = conversationId;
    _ntfyService.setActiveConversation(conversationId);
    _backgroundService.setActiveConversation(conversationId);
    
    // Curăță grupul de mesaje și anulează notificarea când intri în chat
    if (conversationId != null) {
      _localNotifications.clearMessageGroup(conversationId);
      _localNotifications.cancel(conversationId.hashCode.abs() % 100000);
    }
    
    print('📱 [Push] Active conversation: $conversationId');
  }

  /// Procesează notificarea primită
  void _handleNotification(Map<String, dynamic> data) {
    print('📬 [PushNotification] Received: ${data['type']}');

    final payload = NotificationPayload(
      id: data['id'] ?? '',
      title: data['title'] ?? 'Notification',
      body: data['body'] ?? '',
      type: data['type'] ?? 'unknown',
      data: data,
    );

    // Callback pentru UI (refresh liste, badge-uri)
    _onForegroundNotification?.call(payload);

    // Afișează notificare locală dacă app-ul e în foreground
    // (pentru background, sistemul se ocupă)
    if (_isInForeground) {
      _showLocalNotification(payload);
    }
  }

  /// Procesează mesajul primit
  void _handleMessage(Map<String, dynamic> data) {
    print('💬 [PushNotification] Message received');
    
    final conversationId = data['conversationId'] as String?;
    
    // Callback pentru UI (refresh chat)
    _onNewMessage?.call(data);

    // NU afișa notificare dacă user-ul e deja în această conversație
    if (_activeConversationId != null && _activeConversationId == conversationId) {
      print('📱 [Push] Skipping notification - user is in this conversation');
      return;
    }

    // Afișează notificare locală pentru mesaj
    if (_isInForeground) {
      _localNotifications.showMessageNotification(
        fromName: data['senderName'] ?? 'Someone',
        conversationId: conversationId ?? '',
        messagePreview: data['content'] ?? 'New message',
      );
    }
  }

  /// Afișează notificare locală bazată pe tip
  void _showLocalNotification(NotificationPayload payload) {
    switch (payload.type) {
      case 'new_follower':
        _localNotifications.showFollowNotification(
          fromName: payload.data['fromName'] ?? 'Someone',
          fromId: payload.data['fromId'] ?? '',
          isRequest: false,
        );
        break;
      case 'follow_request':
        _localNotifications.showFollowNotification(
          fromName: payload.data['fromName'] ?? 'Someone',
          fromId: payload.data['fromId'] ?? '',
          isRequest: true,
        );
        break;
      case 'like':
        _localNotifications.showLikeNotification(
          fromName: payload.data['fromName'] ?? 'Someone',
          postId: payload.data['postId'] ?? '',
        );
        break;
      case 'comment':
      case 'reply':
        _localNotifications.showCommentNotification(
          fromName: payload.data['fromName'] ?? 'Someone',
          postId: payload.data['postId'] ?? '',
          commentPreview: payload.body,
        );
        break;
      case 'new_message':
        // Already handled in _handleMessage
        break;
      default:
        _localNotifications.show(
          id: payload.id.hashCode,
          title: payload.title,
          body: payload.body,
          payload: '${payload.type}:${payload.data['postId'] ?? payload.data['fromId'] ?? ''}',
        );
    }
  }

  /// Handler pentru tap pe notificare
  void _handleNotificationTap(String? payload) {
    if (payload == null) return;

    final parts = payload.split(':');
    if (parts.length < 2) return;

    final type = parts[0];
    final id = parts[1];

    _onNotificationTap?.call(NotificationPayload(
      id: id,
      title: '',
      body: '',
      type: type,
      data: {'id': id, 'type': type},
    ));
  }

  /// Setează starea app-ului (foreground/background)
  void setAppState({required bool isInForeground}) {
    _isInForeground = isInForeground;
  }

  /// Trimite typing indicator
  void sendTyping({
    required String conversationId,
    required String toUserId,
    required bool isTyping,
  }) {
    _wsService.sendTyping(
      conversationId: conversationId,
      toUserId: toUserId,
      isTyping: isTyping,
    );
  }

  /// Setează handler pentru notificări în foreground
  void setOnForegroundNotification(Function(NotificationPayload) handler) {
    _onForegroundNotification = handler;
  }

  /// Setează handler pentru tap pe notificare
  void setOnNotificationTap(Function(NotificationPayload) handler) {
    _onNotificationTap = handler;
  }

  /// Setează handler pentru mesaje noi
  void setOnNewMessage(Function(Map<String, dynamic>) handler) {
    _onNewMessage = handler;
  }

  /// Setează handler pentru schimbări de conexiune
  void setOnConnectionChanged(Function(bool) handler) {
    _onConnectionChanged = handler;
  }

  /// Deconectează de la WebSocket și ntfy (când utilizatorul face logout)
  Future<void> disconnect() async {
    _notificationSubscription?.cancel();
    _messageSubscription?.cancel();
    _connectionSubscription?.cancel();
    _wsService.disconnect();
    _ntfyService.disconnect();
    await _backgroundService.stopService();
    _activeConversationId = null;
    _currentUserId = null;
    _currentNtfyTopic = null;
    print('🔌 [PushNotification] Disconnected');
  }

  /// Cleanup
  void dispose() {
    disconnect();
    _wsService.dispose();
    _ntfyService.dispose();
  }
}

/// Payload pentru notificări
class NotificationPayload {
  final String id;
  final String title;
  final String body;
  final String type;
  final Map<String, dynamic> data;

  NotificationPayload({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.data,
  });

  String? get postId => data['postId'];
  String? get commentId => data['commentId'];
  String? get conversationId => data['conversationId'];
  String? get fromUserId => data['fromId'];
}
