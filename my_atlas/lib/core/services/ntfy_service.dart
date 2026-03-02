import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'local_notification_service.dart';

/// Serviciu pentru notificări push via ntfy (self-hosted)
/// Funcționează și când aplicația e închisă
class NtfyService {
  static final NtfyService _instance = NtfyService._internal();
  factory NtfyService() => _instance;
  NtfyService._internal();

  String? _topic;
  String? _ntfyUrl;
  StreamSubscription? _subscription;
  http.Client? _client;
  bool _isConnected = false;
  int _reconnectAttempts = 0;
  Timer? _reconnectTimer;

  // Callback pentru notificări primite
  Function(Map<String, dynamic>)? onNotificationReceived;
  
  // Conversația activă (pentru a nu afișa notificări când ești în chat)
  String? _activeConversationId;

  bool get isConnected => _isConnected;
  String? get topic => _topic;

  /// Setează conversația activă (când user-ul e în chat)
  void setActiveConversation(String? conversationId) {
    _activeConversationId = conversationId;
    print('📱 [ntfy] Active conversation: $conversationId');
  }

  /// Conectează la serverul ntfy pentru a primi notificări
  Future<void> connect(String topic) async {
    if (_isConnected && _topic == topic) {
      print('📱 [ntfy] Already connected to $topic');
      return;
    }

    _topic = topic;
    _ntfyUrl = dotenv.env['NTFY_URL'] ?? 'http://192.168.1.7:8090';
    _reconnectAttempts = 0;

    await _startListening();
  }

  Future<void> _startListening() async {
    if (_topic == null) return;

    try {
      // Închide conexiunea veche dacă există
      _client?.close();
      _client = http.Client();

      final url = '$_ntfyUrl/$_topic/json';
      print('📱 [ntfy] Connecting to $url');

      final request = http.Request('GET', Uri.parse(url));
      request.headers['Cache-Control'] = 'no-cache';

      final response = await _client!.send(request);

      if (response.statusCode == 200) {
        _isConnected = true;
        _reconnectAttempts = 0;
        print('✅ [ntfy] Connected to $_topic');

        // Ascultă stream-ul de evenimente
        response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          _handleMessage,
          onError: (error) {
            print('❌ [ntfy] Stream error: $error');
            _handleDisconnect();
          },
          onDone: () {
            print('📱 [ntfy] Stream closed');
            _handleDisconnect();
          },
          cancelOnError: false,
        );
      } else {
        print('❌ [ntfy] Connection failed: ${response.statusCode}');
        _scheduleReconnect();
      }
    } catch (e) {
      print('❌ [ntfy] Connection error: $e');
      _scheduleReconnect();
    }
  }

  void _handleMessage(String line) {
    if (line.isEmpty) return;

    try {
      final data = json.decode(line) as Map<String, dynamic>;
      
      // Ignoră mesajele de tip 'open' sau 'keepalive'
      final event = data['event'] ?? 'message';
      if (event != 'message') return;

      print('📬 [ntfy] Received: ${data['title']}');

      // Extrage datele extra
      final extras = data['extras'] as Map<String, dynamic>? ?? {};
      final type = extras['type'] ?? data['type'];
      final conversationId = extras['conversationId'];

      // Verifică dacă trebuie să afișăm notificarea
      if (_shouldShowNotification(type, conversationId)) {
        // Afișează notificare locală
        _showLocalNotification(data, extras);
      }

      // Callback pentru UI
      onNotificationReceived?.call({
        ...data,
        ...extras,
      });
    } catch (e) {
      // Poate fi o linie goală sau keepalive
      if (line.trim().isNotEmpty) {
        print('⚠️ [ntfy] Parse error: $e');
      }
    }
  }

  /// Verifică dacă trebuie să afișăm notificarea
  bool _shouldShowNotification(String? type, String? conversationId) {
    // Dacă e notificare de mesaj și suntem în acea conversație, nu afișa
    if (type == 'new_message' && 
        conversationId != null && 
        _activeConversationId == conversationId) {
      print('📱 [ntfy] Skipping notification - user is in this conversation');
      return false;
    }
    return true;
  }

  void _showLocalNotification(Map<String, dynamic> data, Map<String, dynamic> extras) {
    final localNotif = LocalNotificationService();
    final title = data['title'] ?? 'ATLAS';
    final message = data['message'] ?? '';
    final type = extras['type'] ?? 'notification';

    switch (type) {
      case 'like':
        localNotif.showLikeNotification(
          fromName: title.replaceAll('❤️ ', '').replaceAll('New Like', 'Someone'),
          postId: extras['postId'] ?? '',
        );
        break;
      case 'comment':
      case 'reply':
        localNotif.showCommentNotification(
          fromName: title.replaceAll('💬 ', '').replaceAll('New Comment', 'Someone'),
          postId: extras['postId'] ?? '',
          commentPreview: message,
        );
        break;
      case 'new_follower':
      case 'follow_request':
        localNotif.showFollowNotification(
          fromName: message.split(' ')[0],
          fromId: extras['fromId'] ?? '',
          isRequest: type == 'follow_request',
        );
        break;
      case 'new_message':
        localNotif.showMessageNotification(
          fromName: title.replaceAll('💬 ', ''),
          conversationId: extras['conversationId'] ?? '',
          messagePreview: message,
        );
        break;
      default:
        localNotif.show(
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title: title,
          body: message,
          payload: type,
        );
    }
  }

  void _handleDisconnect() {
    _isConnected = false;
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= 10) {
      print('❌ [ntfy] Max reconnect attempts reached');
      return;
    }

    _reconnectTimer?.cancel();
    _reconnectAttempts++;

    final delay = Duration(seconds: _reconnectAttempts * 5);
    print('🔄 [ntfy] Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts)');

    _reconnectTimer = Timer(delay, () {
      if (_topic != null) {
        _startListening();
      }
    });
  }

  /// Deconectează de la ntfy
  void disconnect() {
    print('📱 [ntfy] Disconnecting...');
    _reconnectTimer?.cancel();
    _client?.close();
    _client = null;
    _isConnected = false;
    _topic = null;
  }

  void dispose() {
    disconnect();
  }
}
