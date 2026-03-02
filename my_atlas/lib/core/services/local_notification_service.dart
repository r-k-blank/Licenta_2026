import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Service pentru notificări locale pe dispozitiv
/// Funcționează fără Firebase - afișează notificări când app-ul e în foreground
class LocalNotificationService {
  static final LocalNotificationService _instance = LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  // Callback pentru tap pe notificare
  Function(String? payload)? onNotificationTap;

  /// Inițializează serviciul de notificări locale
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Configurare Android
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

    // Configurare iOS
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    // Request permissions pentru Android 13+
    if (Platform.isAndroid) {
      await _requestAndroidPermissions();
    }

    _isInitialized = true;
    print('✅ [LocalNotification] Service initialized');
  }

  Future<void> _requestAndroidPermissions() async {
    final androidPlugin = _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
    }
  }

  void _onNotificationResponse(NotificationResponse response) {
    print('📬 [LocalNotification] Tapped: ${response.payload}');
    onNotificationTap?.call(response.payload);
  }

  /// Afișează o notificare
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
    String? channelId,
    String? channelName,
  }) async {
    if (!_isInitialized) {
      print('⚠️ [LocalNotification] Not initialized');
      return;
    }

    final androidDetails = AndroidNotificationDetails(
      channelId ?? 'atlas_notifications',
      channelName ?? 'ATLAS Notifications',
      channelDescription: 'Notifications from ATLAS app',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      enableVibration: true,
      playSound: true,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(id, title, body, details, payload: payload);
    print('📬 [LocalNotification] Shown: $title');
  }

  /// Afișează notificare pentru follow
  Future<void> showFollowNotification({
    required String fromName,
    required String fromId,
    bool isRequest = false,
  }) async {
    await show(
      id: fromId.hashCode,
      title: isRequest ? 'New Follow Request' : 'New Follower',
      body: isRequest 
          ? '$fromName wants to follow you'
          : '$fromName started following you',
      payload: 'follow:$fromId',
      channelId: 'atlas_social',
      channelName: 'Social Notifications',
    );
  }

  /// Afișează notificare pentru like
  Future<void> showLikeNotification({
    required String fromName,
    required String postId,
  }) async {
    await show(
      id: postId.hashCode,
      title: 'New Like',
      body: '$fromName liked your post',
      payload: 'post:$postId',
      channelId: 'atlas_social',
      channelName: 'Social Notifications',
    );
  }

  /// Afișează notificare pentru comentariu
  Future<void> showCommentNotification({
    required String fromName,
    required String postId,
    required String commentPreview,
  }) async {
    await show(
      id: postId.hashCode + 1,
      title: 'New Comment',
      body: '$fromName: $commentPreview',
      payload: 'post:$postId',
      channelId: 'atlas_social',
      channelName: 'Social Notifications',
    );
  }

  /// Afișează notificare pentru mesaj cu grupare
  Future<void> showMessageNotification({
    required String fromName,
    required String conversationId,
    required String messagePreview,
  }) async {
    // Adaugă mesajul la grup
    _addMessageToGroup(conversationId, fromName, messagePreview);
    
    final messages = _getGroupedMessages(conversationId);
    final isGrouped = messages.length > 1;
    
    String title = '💬 $fromName';
    String body = messagePreview;
    
    if (isGrouped) {
      title = '💬 $fromName (${messages.length} mesaje)';
      body = messages.take(4).join('\n');
      if (messages.length > 4) {
        body += '\n...';
      }
    }
    
    final androidDetails = AndroidNotificationDetails(
      'atlas_messages',
      'Messages',
      channelDescription: 'Chat messages',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      groupKey: 'messages_$conversationId',
      styleInformation: isGrouped
          ? InboxStyleInformation(
              messages.take(5).toList(),
              contentTitle: title,
              summaryText: '${messages.length} mesaje noi',
            )
          : BigTextStyleInformation(body),
      category: AndroidNotificationCategory.message,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      conversationId.hashCode.abs() % 100000, 
      title, 
      body, 
      details, 
      payload: 'chat:$conversationId',
    );
    print('📬 [LocalNotification] Message shown: $title');
  }

  // Cache pentru grupare mesaje
  final Map<String, List<String>> _messageGroups = {};
  final Map<String, DateTime> _messageTimestamps = {};

  void _addMessageToGroup(String conversationId, String sender, String message) {
    final now = DateTime.now();
    
    // Curăță grupuri mai vechi de 5 minute
    _messageTimestamps.removeWhere((key, time) {
      if (now.difference(time).inMinutes > 5) {
        _messageGroups.remove(key);
        return true;
      }
      return false;
    });
    
    _messageGroups[conversationId] ??= [];
    _messageGroups[conversationId]!.add(message);
    _messageTimestamps[conversationId] = now;
    
    // Max 10 mesaje
    if (_messageGroups[conversationId]!.length > 10) {
      _messageGroups[conversationId] = _messageGroups[conversationId]!
          .sublist(_messageGroups[conversationId]!.length - 10);
    }
  }

  List<String> _getGroupedMessages(String conversationId) {
    return _messageGroups[conversationId] ?? [];
  }

  /// Curăță grupul de mesaje pentru o conversație (când intri în chat)
  void clearMessageGroup(String conversationId) {
    _messageGroups.remove(conversationId);
    _messageTimestamps.remove(conversationId);
  }

  /// Anulează o notificare
  Future<void> cancel(int id) async {
    await _notifications.cancel(id);
  }

  /// Anulează toate notificările
  Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }

  /// Obține notificările pending
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return _notifications.pendingNotificationRequests();
  }
}
