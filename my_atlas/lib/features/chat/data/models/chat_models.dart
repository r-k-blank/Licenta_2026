import 'package:equatable/equatable.dart';

class ConversationModel extends Equatable {
  final String id;
  final ChatUserModel otherUser;
  final MessageModel? lastMessage;
  final int unreadCount;
  final DateTime lastMessageAt;
  final String? lastMessagePreview;
  final DateTime createdAt;
  final bool isGroup;
  final String? name;
  final String? avatar;
  final int memberCount;
  final List<ConversationMemberModel> members;
  final bool isMuted;
  final DateTime? mutedUntil;

  const ConversationModel({
    required this.id,
    required this.otherUser,
    this.lastMessage,
    this.unreadCount = 0,
    required this.lastMessageAt,
    this.lastMessagePreview,
    required this.createdAt,
    this.isGroup = false,
    this.name,
    this.avatar,
    this.memberCount = 0,
    this.members = const [],
    this.isMuted = false,
    this.mutedUntil,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final members = (json['members'] as List? ?? [])
        .map((m) => ConversationMemberModel.fromJson(m as Map<String, dynamic>))
        .toList();

    final otherUserJson = json['otherUser'] as Map<String, dynamic>?;
    final fallbackOther = members.isNotEmpty
        ? ChatUserModel(
            id: members.first.id,
            username: members.first.username,
            avatar: members.first.avatar,
          )
        : const ChatUserModel(id: '', username: 'Unknown');

    return ConversationModel(
      id: json['id'] ?? '',
      otherUser:
          otherUserJson != null ? ChatUserModel.fromJson(otherUserJson) : fallbackOther,
      lastMessage: json['lastMessage'] != null
          ? MessageModel.fromJson(json['lastMessage'] as Map<String, dynamic>)
          : null,
      unreadCount: json['unreadCount'] ?? 0,
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.parse(json['lastMessageAt'])
          : DateTime.now(),
      lastMessagePreview: json['lastMessagePreview'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      isGroup: json['isGroup'] ?? false,
      name: json['name'],
      avatar: json['avatar'],
      memberCount: json['memberCount'] ?? members.length,
      members: members,
      isMuted: json['isMuted'] ?? false,
      mutedUntil:
          json['mutedUntil'] != null ? DateTime.parse(json['mutedUntil']) : null,
    );
  }

  String get displayName =>
      isGroup ? ((name?.isNotEmpty ?? false) ? name! : 'Group') : otherUser.username;

  String? get displayAvatar => isGroup ? avatar : otherUser.avatar;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'otherUser': otherUser.toJson(),
      'lastMessage': lastMessage?.toJson(),
      'unreadCount': unreadCount,
      'lastMessageAt': lastMessageAt.toIso8601String(),
      'lastMessagePreview': lastMessagePreview,
      'createdAt': createdAt.toIso8601String(),
      'isGroup': isGroup,
      'name': name,
      'avatar': avatar,
      'memberCount': memberCount,
      'members': members.map((m) => m.toJson()).toList(),
      'isMuted': isMuted,
      'mutedUntil': mutedUntil?.toIso8601String(),
    };
  }

  ConversationModel copyWith({
    String? id,
    ChatUserModel? otherUser,
    MessageModel? lastMessage,
    int? unreadCount,
    DateTime? lastMessageAt,
    String? lastMessagePreview,
    DateTime? createdAt,
    bool? isGroup,
    String? name,
    String? avatar,
    int? memberCount,
    List<ConversationMemberModel>? members,
    bool? isMuted,
    DateTime? mutedUntil,
  }) {
    return ConversationModel(
      id: id ?? this.id,
      otherUser: otherUser ?? this.otherUser,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      createdAt: createdAt ?? this.createdAt,
      isGroup: isGroup ?? this.isGroup,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      memberCount: memberCount ?? this.memberCount,
      members: members ?? this.members,
      isMuted: isMuted ?? this.isMuted,
      mutedUntil: mutedUntil ?? this.mutedUntil,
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
        isGroup,
        name,
        avatar,
        memberCount,
        members,
        isMuted,
        mutedUntil,
      ];
}

class ConversationMemberModel extends Equatable {
  final String id;
  final String username;
  final String? avatar;
  final String role;
  final DateTime? lastSeenAt;

  const ConversationMemberModel({
    required this.id,
    required this.username,
    this.avatar,
    this.role = 'member',
    this.lastSeenAt,
  });

  factory ConversationMemberModel.fromJson(Map<String, dynamic> json) {
    return ConversationMemberModel(
      id: json['id'] ?? json['userId'] ?? '',
      username: json['username'] ?? 'Unknown',
      avatar: json['avatar'],
      role: json['role'] ?? 'member',
      lastSeenAt: json['lastSeenAt'] != null
          ? DateTime.parse(json['lastSeenAt'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'avatar': avatar,
      'role': role,
      'lastSeenAt': lastSeenAt?.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [id, username, avatar, role, lastSeenAt];
}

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

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'avatar': avatar,
    };
  }

  @override
  List<Object?> get props => [id, username, avatar];
}

class SeenByModel extends Equatable {
  final String userId;
  final String username;
  final String? avatar;
  final DateTime? seenAt;

  const SeenByModel({
    required this.userId,
    required this.username,
    this.avatar,
    this.seenAt,
  });

  factory SeenByModel.fromJson(Map<String, dynamic> json) {
    return SeenByModel(
      userId: json['userId'] ?? '',
      username: json['username'] ?? 'Unknown',
      avatar: json['avatar'],
      seenAt: json['seenAt'] != null ? DateTime.parse(json['seenAt']) : null,
    );
  }

  @override
  List<Object?> get props => [userId, username, avatar, seenAt];
}

class ForwardedMessageModel extends Equatable {
  final String id;
  final String senderId;
  final String senderName;
  final String type;
  final String content;

  const ForwardedMessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.type,
    required this.content,
  });

  factory ForwardedMessageModel.fromJson(Map<String, dynamic> json) {
    return ForwardedMessageModel(
      id: json['id'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? 'Unknown',
      type: json['type'] ?? 'text',
      content: json['content'] ?? '',
    );
  }

  @override
  List<Object?> get props => [id, senderId, senderName, type, content];
}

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
  final DateTime? editedAt;
  final String? imageUrl;
  final String? audioUrl;
  final int? durationMs;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final String? forwardedFromMessageId;
  final ForwardedMessageModel? forwardedFrom;
  final List<SeenByModel> seenBy;
  final bool isPending;
  final DateTime createdAt;
  final DateTime? updatedAt;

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
    this.editedAt,
    this.imageUrl,
    this.audioUrl,
    this.durationMs,
    this.latitude,
    this.longitude,
    this.locationName,
    this.forwardedFromMessageId,
    this.forwardedFrom,
    this.seenBy = const [],
    this.isPending = false,
    required this.createdAt,
    this.updatedAt,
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
      editedAt: json['editedAt'] != null ? DateTime.parse(json['editedAt']) : null,
      imageUrl: json['imageUrl'],
      audioUrl: json['audioUrl'],
      durationMs: json['durationMs'],
      latitude: json['latitude']?.toDouble(),
      longitude: json['longitude']?.toDouble(),
      locationName: json['locationName'],
      forwardedFromMessageId: json['forwardedFromMessageId'],
      forwardedFrom: json['forwardedFrom'] != null
          ? ForwardedMessageModel.fromJson(
              json['forwardedFrom'] as Map<String, dynamic>,
            )
          : null,
      seenBy: (json['seenBy'] as List? ?? [])
          .map((s) => SeenByModel.fromJson(s as Map<String, dynamic>))
          .toList(),
      isPending: json['isPending'] ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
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
      'editedAt': editedAt?.toIso8601String(),
      'imageUrl': imageUrl,
      'audioUrl': audioUrl,
      'durationMs': durationMs,
      'latitude': latitude,
      'longitude': longitude,
      'locationName': locationName,
      'forwardedFromMessageId': forwardedFromMessageId,
      'forwardedFrom': forwardedFrom == null
          ? null
          : {
              'id': forwardedFrom!.id,
              'senderId': forwardedFrom!.senderId,
              'senderName': forwardedFrom!.senderName,
              'type': forwardedFrom!.type,
              'content': forwardedFrom!.content,
            },
      'seenBy': seenBy
          .map(
            (entry) => {
              'userId': entry.userId,
              'username': entry.username,
              'avatar': entry.avatar,
              'seenAt': entry.seenAt?.toIso8601String(),
            },
          )
          .toList(),
      'isPending': isPending,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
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
    DateTime? editedAt,
    String? imageUrl,
    String? audioUrl,
    int? durationMs,
    double? latitude,
    double? longitude,
    String? locationName,
    String? forwardedFromMessageId,
    ForwardedMessageModel? forwardedFrom,
    List<SeenByModel>? seenBy,
    bool? isPending,
    DateTime? createdAt,
    DateTime? updatedAt,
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
      editedAt: editedAt ?? this.editedAt,
      imageUrl: imageUrl ?? this.imageUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      durationMs: durationMs ?? this.durationMs,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName,
      forwardedFromMessageId:
          forwardedFromMessageId ?? this.forwardedFromMessageId,
      forwardedFrom: forwardedFrom ?? this.forwardedFrom,
      seenBy: seenBy ?? this.seenBy,
      isPending: isPending ?? this.isPending,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static MessageType _parseMessageType(String? type) {
    switch (type) {
      case 'image':
        return MessageType.image;
      case 'location':
        return MessageType.location;
      case 'voice':
        return MessageType.voice;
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
        editedAt,
        imageUrl,
        audioUrl,
        durationMs,
        latitude,
        longitude,
        locationName,
        forwardedFromMessageId,
        forwardedFrom,
        seenBy,
        isPending,
        createdAt,
        updatedAt,
      ];
}

enum MessageType { text, image, location, voice }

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
