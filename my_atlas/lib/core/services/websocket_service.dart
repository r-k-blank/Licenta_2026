import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Tipuri de evenimente WebSocket
enum WSEventType {
  notification,
  newMessage,
  messageUpdated,
  messageDeleted,
  messageRead,
  typing,
  connected,
  disconnected,
}

/// Eveniment WebSocket
class WSEvent {
  final WSEventType type;
  final Map<String, dynamic> data;

  WSEvent({required this.type, required this.data});
}

/// Service pentru conexiuni WebSocket în timp real
/// Gestionează notificările și mesajele fără Firebase
class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;
  WebSocketService._internal();

  io.Socket? _socket;
  String? _authToken;
  bool _isConnected = false;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  // Stream controller pentru evenimente
  final _eventController = StreamController<WSEvent>.broadcast();
  Stream<WSEvent> get events => _eventController.stream;

  // Stream specific pentru notificări
  Stream<Map<String, dynamic>> get notifications => events
      .where((e) => e.type == WSEventType.notification)
      .map((e) => e.data);

  // Stream specific pentru mesaje chat
  Stream<Map<String, dynamic>> get messages => events
      .where((e) => e.type == WSEventType.newMessage)
      .map((e) => e.data);

  Stream<Map<String, dynamic>> get updatedMessages => events
      .where((e) => e.type == WSEventType.messageUpdated)
      .map((e) => e.data);

  Stream<Map<String, dynamic>> get deletedMessages => events
      .where((e) => e.type == WSEventType.messageDeleted)
      .map((e) => e.data);

  Stream<Map<String, dynamic>> get readReceipts => events
      .where((e) => e.type == WSEventType.messageRead)
      .map((e) => e.data);

  // Stream specific pentru typing indicator
  Stream<Map<String, dynamic>> get typingIndicators => events
      .where((e) => e.type == WSEventType.typing)
      .map((e) => e.data);

  bool get isConnected => _isConnected;

  /// Conectează la WebSocket server
  Future<void> connect(String authToken) async {
    if (_socket != null && _isConnected) {
      print('🔌 [WS] Already connected');
      return;
    }

    _authToken = authToken;
    _reconnectAttempts = 0;

    await _createConnection();
  }

  Future<void> _createConnection() async {
    try {
      final baseUrl = dotenv.env['API_URL'] ?? 'http://192.168.1.7:3000';
      final wsUrl = '$baseUrl/notifications';

      print('🔌 [WS] Connecting to $wsUrl');

      _socket = io.io(
        wsUrl,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setQuery({'token': _authToken})
            .enableAutoConnect()
            .enableReconnection()
            .setReconnectionAttempts(_maxReconnectAttempts)
            .setReconnectionDelay(1000)
            .setReconnectionDelayMax(5000)
            .build(),
      );

      _setupListeners();
    } catch (e) {
      print('❌ [WS] Connection error: $e');
      _scheduleReconnect();
    }
  }

  void _setupListeners() {
    _socket?.onConnect((_) {
      print('✅ [WS] Connected');
      _isConnected = true;
      _reconnectAttempts = 0;
      _startPingTimer();
      _eventController.add(WSEvent(
        type: WSEventType.connected,
        data: {'connected': true},
      ));
    });

    _socket?.onDisconnect((_) {
      print('🔌 [WS] Disconnected');
      _isConnected = false;
      _stopPingTimer();
      _eventController.add(WSEvent(
        type: WSEventType.disconnected,
        data: {'connected': false},
      ));
      _scheduleReconnect();
    });

    _socket?.onConnectError((error) {
      print('❌ [WS] Connection error: $error');
      _isConnected = false;
      _scheduleReconnect();
    });

    _socket?.onError((error) {
      print('❌ [WS] Error: $error');
    });

    // Eveniment de conectare reușită de la server
    _socket?.on('connected', (data) {
      print('✅ [WS] Server confirmed connection: $data');
    });

    // Notificări
    _socket?.on('notification', (data) {
      print('📬 [WS] Notification received: ${data['type']}');
      _eventController.add(WSEvent(
        type: WSEventType.notification,
        data: Map<String, dynamic>.from(data),
      ));
    });

    // Mesaje chat în timp real
    _socket?.on('new_message', (data) {
      print('💬 [WS] Message received');
      _eventController.add(WSEvent(
        type: WSEventType.newMessage,
        data: Map<String, dynamic>.from(data),
      ));
    });

    _socket?.on('message_updated', (data) {
      _eventController.add(WSEvent(
        type: WSEventType.messageUpdated,
        data: Map<String, dynamic>.from(data),
      ));
    });

    _socket?.on('message_deleted', (data) {
      _eventController.add(WSEvent(
        type: WSEventType.messageDeleted,
        data: Map<String, dynamic>.from(data),
      ));
    });

    _socket?.on('message_read', (data) {
      _eventController.add(WSEvent(
        type: WSEventType.messageRead,
        data: Map<String, dynamic>.from(data),
      ));
    });

    // Typing indicator
    _socket?.on('typing', (data) {
      _eventController.add(WSEvent(
        type: WSEventType.typing,
        data: Map<String, dynamic>.from(data),
      ));
    });

    // Pong response
    _socket?.on('pong', (data) {
      // Keepalive confirmation
    });
  }

  void _startPingTimer() {
    _stopPingTimer();
    _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_isConnected) {
        _socket?.emit('ping');
      }
    });
  }

  void _stopPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print('❌ [WS] Max reconnect attempts reached');
      return;
    }

    _reconnectTimer?.cancel();
    _reconnectAttempts++;

    final delay = Duration(seconds: _reconnectAttempts * 2);
    print('🔄 [WS] Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts)');

    _reconnectTimer = Timer(delay, () {
      if (_authToken != null && !_isConnected) {
        _createConnection();
      }
    });
  }

  /// Trimite typing indicator
  void sendTyping({
    required String conversationId,
    required String toUserId,
    required bool isTyping,
  }) {
    if (!_isConnected) return;
    _socket?.emit('typing', {
      'conversationId': conversationId,
      'toUserId': toUserId,
      'isTyping': isTyping,
    });
  }

  /// Marchează notificarea ca citită (acknowledgement)
  void markNotificationRead(String notificationId) {
    if (!_isConnected) return;
    _socket?.emit('mark_read', {'notificationId': notificationId});
  }

  /// Deconectează
  void disconnect() {
    print('🔌 [WS] Disconnecting...');
    _reconnectTimer?.cancel();
    _stopPingTimer();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
    _authToken = null;
  }

  /// Cleanup
  void dispose() {
    disconnect();
    _eventController.close();
  }
}
