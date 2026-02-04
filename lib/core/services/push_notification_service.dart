import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../features/social/data/datasources/notification_api_service.dart';

/// Service pentru gestionarea push notifications
/// Acest serviciu se ocupă de:
/// - Inițializarea Firebase Cloud Messaging
/// - Gestionarea token-urilor de device
/// - Procesarea notificărilor primite
/// 
/// NOTĂ: Pentru implementare completă, trebuie:
/// 1. Adăugați firebase_messaging în pubspec.yaml
/// 2. Configurați Firebase în proiect (google-services.json pentru Android, GoogleServic
/// e-Info.plist pentru iOS)
/// 3. Decomentați codul relevant mai jos
class PushNotificationService {
  static final PushNotificationService _instance = PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  final NotificationApiService _notificationApi = NotificationApiService();
  
  // Firebase Messaging instance (decomentați când adăugați firebase_messaging)
  // late final FirebaseMessaging _messaging;
  
  String? _fcmToken;
  bool _isInitialized = false;

  /// Inițializează serviciul de push notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // TODO: Decomentați când adăugați firebase_messaging
      // _messaging = FirebaseMessaging.instance;
      
      // Request permission pentru iOS
      // await _requestPermission();
      
      // Get FCM token
      // await _getToken();
      
      // Setup message handlers
      // _setupMessageHandlers();
      
      _isInitialized = true;
      print('✅ [PushNotification] Service initialized');
    } catch (e) {
      print('❌ [PushNotification] Error initializing: $e');
    }
  }

  /// Cere permisiunea pentru notificări (necesar pentru iOS)
  Future<void> _requestPermission() async {
    // TODO: Decomentați când adăugați firebase_messaging
    // final settings = await _messaging.requestPermission(
    //   alert: true,
    //   announcement: false,
    //   badge: true,
    //   carPlay: false,
    //   criticalAlert: false,
    //   provisional: false,
    //   sound: true,
    // );
    
    // print('🔔 [PushNotification] Permission status: ${settings.authorizationStatus}');
  }

  /// Obține și înregistrează token-ul FCM
  Future<String?> _getToken() async {
    try {
      // TODO: Decomentați când adăugați firebase_messaging
      // _fcmToken = await _messaging.getToken();
      
      if (_fcmToken != null) {
        await _registerToken(_fcmToken!);
        print('🔑 [PushNotification] FCM Token: $_fcmToken');
      }
      
      // Listen for token refresh
      // _messaging.onTokenRefresh.listen((newToken) {
      //   _fcmToken = newToken;
      //   _registerToken(newToken);
      // });
      
      return _fcmToken;
    } catch (e) {
      print('❌ [PushNotification] Error getting token: $e');
      return null;
    }
  }

  /// Înregistrează token-ul la server
  Future<void> _registerToken(String token) async {
    final platform = Platform.isAndroid ? 'android' : Platform.isIOS ? 'ios' : 'web';
    await _notificationApi.registerDeviceToken(token, platform);
  }

  /// Configurează handler-ele pentru mesaje
  void _setupMessageHandlers() {
    // TODO: Decomentați când adăugați firebase_messaging
    
    // // Handle foreground messages
    // FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    //   print('📩 [PushNotification] Foreground message: ${message.notification?.title}');
    //   _handleMessage(message, isForeground: true);
    // });
    
    // // Handle background message taps
    // FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    //   print('📩 [PushNotification] Message tap: ${message.notification?.title}');
    //   _handleMessageTap(message);
    // });
    
    // // Check for initial message (app opened from terminated state)
    // _checkInitialMessage();
  }

  /// Verifică dacă aplicația a fost deschisă dintr-o notificare
  Future<void> _checkInitialMessage() async {
    // TODO: Decomentați când adăugați firebase_messaging
    // final initialMessage = await _messaging.getInitialMessage();
    // if (initialMessage != null) {
    //   _handleMessageTap(initialMessage);
    // }
  }

  /// Procesează un mesaj primit
  void _handleMessage(dynamic message, {required bool isForeground}) {
    // Extrage datele din mesaj
    // final data = message.data;
    // final notification = message.notification;
    
    // Dacă e în foreground, poți arăta o notificare locală
    // sau actualiza UI-ul
    if (isForeground) {
      _onForegroundNotification?.call(
        NotificationPayload(
          title: 'New Notification', // notification?.title ?? 
          body: 'You have a new notification', // notification?.body ?? 
          type: 'unknown', // data['type'] ?? 
          data: {}, // data,
        ),
      );
    }
  }

  /// Procesează tap pe notificare
  void _handleMessageTap(dynamic message) {
    // final data = message.data;
    // final type = data['type'];
    
    // Navigate based on notification type
    // _onNotificationTap?.call(
    //   NotificationPayload(
    //     title: message.notification?.title ?? '',
    //     body: message.notification?.body ?? '',
    //     type: type ?? '',
    //     data: data,
    //   ),
    // );
  }

  /// Callback pentru notificări primite în foreground
  Function(NotificationPayload)? _onForegroundNotification;
  
  /// Callback pentru tap pe notificare
  Function(NotificationPayload)? _onNotificationTap;

  /// Setează handler pentru notificări în foreground
  void setOnForegroundNotification(Function(NotificationPayload) handler) {
    _onForegroundNotification = handler;
  }

  /// Setează handler pentru tap pe notificare
  void setOnNotificationTap(Function(NotificationPayload) handler) {
    _onNotificationTap = handler;
  }

  /// Dezînregistrează device-ul de la server
  Future<void> unregister() async {
    if (_fcmToken != null) {
      await _notificationApi.unregisterDeviceToken(_fcmToken!);
    }
  }

  /// Obține token-ul FCM curent
  String? get fcmToken => _fcmToken;
}

/// Payload pentru notificări
class NotificationPayload {
  final String title;
  final String body;
  final String type;
  final Map<String, dynamic> data;

  NotificationPayload({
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
