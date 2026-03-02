import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Serviciu background pentru notificări push via ntfy
/// Rulează chiar și când aplicația este închisă
class BackgroundNotificationService {
  static final BackgroundNotificationService _instance = BackgroundNotificationService._internal();
  factory BackgroundNotificationService() => _instance;
  BackgroundNotificationService._internal();

  final FlutterBackgroundService _service = FlutterBackgroundService();
  bool _isConfigured = false;
  
  /// Inițializează serviciul background
  /// IMPORTANT: Canalul de notificare trebuie creat în main.dart ÎNAINTE de a apela asta
  Future<void> initialize() async {
    if (_isConfigured) return;
    
    try {
      await _service.configure(
        androidConfiguration: AndroidConfiguration(
          onStart: onStart,
          autoStart: false, // Vom porni manual după login
          isForegroundMode: true,
          notificationChannelId: 'atlas_background_service',
          initialNotificationTitle: 'ATLAS',
          initialNotificationContent: 'Conectat pentru notificări',
          foregroundServiceNotificationId: 888,
          foregroundServiceTypes: [AndroidForegroundType.dataSync],
        ),
        iosConfiguration: IosConfiguration(
          autoStart: false,
          onForeground: onStart,
          onBackground: onIosBackground,
        ),
      );
      _isConfigured = true;
      print('✅ [BackgroundService] Configured');
    } catch (e) {
      print('⚠️ [BackgroundService] Configuration error: $e');
    }
  }

  /// Pornește serviciul cu credențialele userului
  Future<void> startService({
    required String userId,
    required String ntfyUrl,
    required String topic,
  }) async {
    // Salvează configurația pentru serviciul background ÎNAINTE de a porni
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bg_user_id', userId);
    await prefs.setString('bg_ntfy_url', ntfyUrl);
    await prefs.setString('bg_ntfy_topic', topic);
    
    print('📱 [BackgroundService] Config saved - ntfyUrl: $ntfyUrl, topic: $topic');
    
    final isRunning = await _service.isRunning();
    if (!isRunning) {
      await _service.startService();
      print('🚀 [BackgroundService] Started');
      
      // Așteaptă puțin ca serviciul să pornească, apoi trimite config
      await Future.delayed(const Duration(seconds: 2));
      _service.invoke('updateConfig', {
        'userId': userId,
        'ntfyUrl': ntfyUrl,
        'topic': topic,
      });
      print('📱 [BackgroundService] Config sent to service');
    } else {
      // Trimite update la serviciul care rulează
      _service.invoke('updateConfig', {
        'userId': userId,
        'ntfyUrl': ntfyUrl,
        'topic': topic,
      });
      print('🔄 [BackgroundService] Config updated');
    }
  }

  /// Oprește serviciul
  Future<void> stopService() async {
    final isRunning = await _service.isRunning();
    if (isRunning) {
      _service.invoke('stop');
      print('🛑 [BackgroundService] Stopped');
    }
    
    // Șterge configurația
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bg_user_id');
    await prefs.remove('bg_ntfy_url');
    await prefs.remove('bg_ntfy_topic');
  }

  /// Verifică dacă serviciul rulează
  Future<bool> isRunning() async {
    return await _service.isRunning();
  }

  /// Setează conversația activă (pentru a nu trimite notificări duplicate)
  void setActiveConversation(String? conversationId) {
    _service.invoke('setActiveConversation', {'conversationId': conversationId});
  }
}

// ===== BACKGROUND SERVICE ENTRY POINTS =====

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  
  print('🚀 [BackgroundService] Service started');
  
  // Inițializează notificările locale
  final notifications = FlutterLocalNotificationsPlugin();
  await notifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
  
  // Creează canalul de notificări
  const channel = AndroidNotificationChannel(
    'atlas_messages',
    'Messages',
    description: 'Notifications for new messages',
    importance: Importance.high,
  );
  
  await notifications
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);
  
  // Variabile de stare
  String? activeConversationId;
  http.Client? httpClient;
  StreamSubscription? ntfySubscription;
  
  // Funcție pentru conectarea la ntfy
  Future<void> connectToNtfy(String ntfyUrl, String topic) async {
    // Închide conexiunea anterioară
    await ntfySubscription?.cancel();
    httpClient?.close();
    
    httpClient = http.Client();
    final url = '$ntfyUrl/$topic/json';
    print('📱 [BackgroundService] Connecting to ntfy: $url');
    
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await httpClient!.send(request);
      
      if (response.statusCode == 200) {
        print('✅ [BackgroundService] Connected to ntfy');
        
        ntfySubscription = response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          (line) {
            if (line.trim().isEmpty) return;
            
            print('📱 [BackgroundService] Raw line: $line');
            
            try {
              final data = jsonDecode(line);
              
              print('📱 [BackgroundService] Parsed data: $data');
              
              // Skip open events
              if (data['event'] == 'open') {
                print('📱 [BackgroundService] ntfy stream opened');
                return;
              }
              
              // Skip keepalive
              if (data['event'] == 'keepalive') {
                print('📱 [BackgroundService] keepalive received');
                return;
              }
              
              // Process message
              if (data['event'] == 'message') {
                print('📱 [BackgroundService] Processing message event');
                _handleNtfyMessage(data, notifications, activeConversationId);
              }
            } catch (e) {
              print('❌ [BackgroundService] Parse error: $e');
            }
          },
          onError: (error) {
            print('❌ [BackgroundService] ntfy error: $error');
            // Reconectare după 5 secunde
            Future.delayed(const Duration(seconds: 5), () {
              connectToNtfy(ntfyUrl, topic);
            });
          },
          onDone: () {
            print('🔌 [BackgroundService] ntfy disconnected');
            // Reconectare după 5 secunde
            Future.delayed(const Duration(seconds: 5), () {
              connectToNtfy(ntfyUrl, topic);
            });
          },
        );
      } else {
        print('❌ [BackgroundService] ntfy connection failed: ${response.statusCode}');
        // Retry după 10 secunde
        Future.delayed(const Duration(seconds: 10), () {
          connectToNtfy(ntfyUrl, topic);
        });
      }
    } catch (e) {
      print('❌ [BackgroundService] ntfy connection error: $e');
      // Retry după 10 secunde
      Future.delayed(const Duration(seconds: 10), () {
        connectToNtfy(ntfyUrl, topic);
      });
    }
  }
  
  // Încarcă configurația salvată
  final prefs = await SharedPreferences.getInstance();
  final ntfyUrl = prefs.getString('bg_ntfy_url');
  final topic = prefs.getString('bg_ntfy_topic');
  
  print('📱 [BackgroundService] Loaded config - ntfyUrl: $ntfyUrl, topic: $topic');
  
  if (ntfyUrl != null && topic != null) {
    await connectToNtfy(ntfyUrl, topic);
  } else {
    print('⚠️ [BackgroundService] No ntfy config found, waiting for updateConfig...');
  }
  
  // Ascultă comenzile de la app
  service.on('updateConfig').listen((event) async {
    print('📱 [BackgroundService] Received updateConfig: $event');
    if (event != null) {
      final ntfyUrl = event['ntfyUrl'] as String?;
      final topic = event['topic'] as String?;
      
      if (ntfyUrl != null && topic != null) {
        // Salvează în SharedPreferences pentru reconectare
        await prefs.setString('bg_ntfy_url', ntfyUrl);
        await prefs.setString('bg_ntfy_topic', topic);
        await connectToNtfy(ntfyUrl, topic);
      }
    }
  });
  
  service.on('setActiveConversation').listen((event) {
    activeConversationId = event?['conversationId'];
    print('📱 [BackgroundService] Active conversation: $activeConversationId');
  });
  
  service.on('stop').listen((event) async {
    await ntfySubscription?.cancel();
    httpClient?.close();
    await service.stopSelf();
    print('🛑 [BackgroundService] Service stopped');
  });
  
  // Update notification text periodic
  if (service is AndroidServiceInstance) {
    Timer.periodic(const Duration(minutes: 1), (timer) async {
      if (await service.isForegroundService()) {
        service.setForegroundNotificationInfo(
          title: 'ATLAS',
          content: 'Conectat pentru notificări',
        );
      }
    });
  }
}

// Handler pentru mesajele ntfy
void _handleNtfyMessage(
  Map<String, dynamic> data,
  FlutterLocalNotificationsPlugin notifications,
  String? activeConversationId,
) async {
  try {
    print('📬 [BackgroundService] Full ntfy data: $data');
    
    // ntfy trimite: title, message direct în JSON
    final title = data['title'] as String? ?? 'ATLAS';
    String rawMessage = data['message'] as String? ?? '';
    
    // Parsează extras din mesaj (format: "mesaj|||{json}")
    String message = rawMessage;
    Map<String, dynamic> extras = {};
    
    if (rawMessage.contains('|||')) {
      final parts = rawMessage.split('|||');
      message = parts[0];
      if (parts.length > 1) {
        try {
          extras = jsonDecode(parts[1]) as Map<String, dynamic>;
        } catch (_) {
          // Nu e JSON valid, ignoră
        }
      }
    }
    
    final type = extras['type'] as String? ?? 'notification';
    final conversationId = extras['conversationId'] as String?;
    
    print('📬 [BackgroundService] Parsed - title: $title, message: $message, type: $type');
    
    // Skip dacă utilizatorul e în conversația respectivă
    if (type == 'new_message' && conversationId != null && conversationId == activeConversationId) {
      print('📱 [BackgroundService] Skipping - user in conversation');
      return;
    }
    
    // Configurare notificare bazată pe tip
    String channelId = 'atlas_notifications';
    String channelName = 'ATLAS Notifications';
    String? groupKey;
    int notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    
    if (type == 'new_message' && conversationId != null) {
      channelId = 'atlas_messages';
      channelName = 'Messages';
      // Folosim conversationId ca group key pentru a grupa mesajele
      groupKey = 'messages_$conversationId';
      // Folosim hash-ul conversationId pentru ID consistent
      notificationId = conversationId.hashCode.abs() % 100000;
      
      // Salvăm mesajele pentru grupare
      await _addMessageToGroup(conversationId, title, message);
    }
    
    // Obține mesajele grupate pentru această conversație
    List<String> groupedMessages = [];
    String displayTitle = title;
    String displayMessage = message;
    
    if (type == 'new_message' && conversationId != null) {
      groupedMessages = await _getGroupedMessages(conversationId);
      if (groupedMessages.length > 1) {
        // Extragem numele din titlu (ex: "💬 lox2" -> "lox2")
        final senderName = title.replaceAll('💬 ', '');
        displayTitle = '💬 $senderName (${groupedMessages.length} mesaje)';
        displayMessage = groupedMessages.take(5).join('\n');
        if (groupedMessages.length > 5) {
          displayMessage += '\n...și încă ${groupedMessages.length - 5} mesaje';
        }
      }
    }
    
    // Afișează notificarea
    notifications.show(
      notificationId,
      displayTitle,
      displayMessage,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'Notifications from ATLAS',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          groupKey: groupKey,
          setAsGroupSummary: false,
          styleInformation: groupedMessages.length > 1
              ? InboxStyleInformation(
                  groupedMessages.take(5).toList(),
                  contentTitle: displayTitle,
                  summaryText: '${groupedMessages.length} mesaje noi',
                )
              : BigTextStyleInformation(message),
          category: type == 'new_message' ? AndroidNotificationCategory.message : null,
        ),
      ),
      payload: jsonEncode({...extras, 'title': title, 'message': message}),
    );
    
    print('✅ [BackgroundService] Notification shown: $displayTitle');
  } catch (e, stack) {
    print('❌ [BackgroundService] Error handling message: $e');
    print('❌ [BackgroundService] Stack: $stack');
  }
}

// Cache pentru mesajele grupate (în memorie pentru background isolate)
final Map<String, List<String>> _messageGroups = {};
final Map<String, DateTime> _messageGroupTimestamps = {};

Future<void> _addMessageToGroup(String conversationId, String sender, String message) async {
  // Curăță grupuri vechi (mai vechi de 5 minute)
  final now = DateTime.now();
  _messageGroupTimestamps.removeWhere((key, timestamp) {
    if (now.difference(timestamp).inMinutes > 5) {
      _messageGroups.remove(key);
      return true;
    }
    return false;
  });
  
  // Adaugă mesajul la grup
  _messageGroups[conversationId] ??= [];
  _messageGroups[conversationId]!.add(message);
  _messageGroupTimestamps[conversationId] = now;
  
  // Limitează la ultimele 10 mesaje
  if (_messageGroups[conversationId]!.length > 10) {
    _messageGroups[conversationId] = _messageGroups[conversationId]!.sublist(
      _messageGroups[conversationId]!.length - 10,
    );
  }
}

Future<List<String>> _getGroupedMessages(String conversationId) async {
  return _messageGroups[conversationId] ?? [];
}

// Curăță grupul de mesaje când utilizatorul deschide conversația
void clearMessageGroup(String conversationId) {
  _messageGroups.remove(conversationId);
  _messageGroupTimestamps.remove(conversationId);
}
