import 'package:equatable/equatable.dart';

/// Model pentru o conversație
class ConversationModel extends Equatable {
  final String id;
  final ChatUserModel otherUser;
  final MessageModel? lastMessage;
  final int unreadCount;
  final DateTime lastMessageAt;
  final String? lastMessagePreview;
  final DateTime createdAt;

  const ConversationModel({
    required this.id,
    required this.otherUser,
    this.lastMessage,
    this.unreadCount = 0,
    required this.lastMessageAt,
    this.lastMessagePreview,
    required this.createdAt,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      id: json['id'] ?? '',
      otherUser: ChatUserModel.fromJson(json['otherUser'] ?? {}),
      lastMessage: json['lastMessage'] != null
          ? MessageModel.fromJson(json['lastMessage'])
          : null,
      unreadCount: json['unreadCount'] ?? 0,
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.parse(json['lastMessageAt'])
          : DateTime.now(),
      lastMessagePreview: json['lastMessagePreview'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }

  ConversationModel copyWith({
    String? id,
    ChatUserModel? otherUser,
    MessageModel? lastMessage,
    int? unreadCount,
    DateTime? lastMessageAt,
    String? lastMessagePreview,
    DateTime? createdAt,
  }) {
    return ConversationModel(
      id: id ?? this.id,
      otherUser: otherUser ?? this.otherUser,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        otherUser,
        lastMessage,
        unreadCount,
        lastMessageAt,
        lastMessagePreview,
        createdAt,
      ];
}

/// Model pentru un utilizator în chat
class ChatUserModel extends Equatable {
  final String id;
  final String username;
  final String? avatar;

  const ChatUserModel({
    required this.id,
    required this.username,
    this.avatar,
  });

  factory ChatUserModel.fromJson(Map<String, dynamic> json) {
    return ChatUserModel(
      id: json['id'] ?? '',
      username: json['username'] ?? 'Unknown',
      avatar: json['avatar'],
    );
  }

  @override
  List<Object?> get props => [id, username, avatar];
}

/// Model pentru un mesaj
class MessageModel extends Equatable {
  final String id;
  final String content;
  final MessageType type;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final bool isOwn;
  final bool isRead;
  final DateTime? readAt;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final DateTime createdAt;

  const MessageModel({
    required this.id,
    required this.content,
    this.type = MessageType.text,
    required this.senderId,
    required this.senderName,
    this.senderAvatar = '',
    this.isOwn = false,
    this.isRead = false,
    this.readAt,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.locationName,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] ?? '',
      content: json['content'] ?? '',
      type: _parseMessageType(json['type']),
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? 'Unknown',
      senderAvatar: json['senderAvatar'] ?? '',
      isOwn: json['isOwn'] ?? false,
      isRead: json['isRead'] ?? false,
      readAt: json['readAt'] != null ? DateTime.parse(json['readAt']) : null,
      imageUrl: json['imageUrl'],
      latitude: json['latitude']?.toDouble(),
      longitude: json['longitude']?.toDouble(),
      locationName: json['locationName'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'type': type.name,
      'senderId': senderId,
      'senderName': senderName,
      'senderAvatar': senderAvatar,
      'isOwn': isOwn,
      'isRead': isRead,
      'readAt': readAt?.toIso8601String(),
      'imageUrl': imageUrl,
      'latitude': latitude,
      'longitude': longitude,
      'locationName': locationName,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  MessageModel copyWith({
    String? id,
    String? content,
    MessageType? type,
    String? senderId,
    String? senderName,
    String? senderAvatar,
    bool? isOwn,
    bool? isRead,
    DateTime? readAt,
    String? imageUrl,
    double? latitude,
    double? longitude,
    String? locationName,
    DateTime? createdAt,
  }) {
    return MessageModel(
      id: id ?? this.id,
      content: content ?? this.content,
      type: type ?? this.type,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      isOwn: isOwn ?? this.isOwn,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      imageUrl: imageUrl ?? this.imageUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static MessageType _parseMessageType(String? type) {
    switch (type) {
      case 'image':
        return MessageType.image;
      case 'location':
        return MessageType.location;
      default:
        return MessageType.text;
    }
  }

  @override
  List<Object?> get props => [
        id,
        content,
        type,
        senderId,
        senderName,
        senderAvatar,
        isOwn,
        isRead,
        readAt,
        imageUrl,
        latitude,
        longitude,
        locationName,
        createdAt,
      ];
}

enum MessageType { text, image, location }

/// Response pentru paginarea mesajelor
class MessagesResponse {
  final List<MessageModel> messages;
  final int total;
  final int page;
  final int totalPages;

  MessagesResponse({
    required this.messages,
    required this.total,
    required this.page,
    required this.totalPages,
  });

  factory MessagesResponse.fromJson(Map<String, dynamic> json) {
    return MessagesResponse(
      messages: (json['messages'] as List? ?? [])
          .map((m) => MessageModel.fromJson(m as Map<String, dynamic>))
          .toList(),
      total: json['total'] ?? 0,
      page: json['page'] ?? 1,
      totalPages: json['totalPages'] ?? 1,
    );
  }

  bool get hasMore => page < totalPages;
}
