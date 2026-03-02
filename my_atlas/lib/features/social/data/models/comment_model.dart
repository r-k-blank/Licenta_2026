import 'package:equatable/equatable.dart';

/// Model pentru un comentariu
class CommentModel extends Equatable {
  final String id;
  final String content;
  final String userId;
  final String userName;
  final String userAvatar;
  final String postId;
  final String? parentId;
  final int likesCount;
  final int repliesCount;
  final bool isLiked;
  final bool isOwn;
  final List<CommentModel> replies;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CommentModel({
    required this.id,
    required this.content,
    required this.userId,
    required this.userName,
    this.userAvatar = '',
    required this.postId,
    this.parentId,
    this.likesCount = 0,
    this.repliesCount = 0,
    this.isLiked = false,
    this.isOwn = false,
    this.replies = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    List<CommentModel> parsedReplies = [];
    if (json['replies'] != null && json['replies'] is List) {
      parsedReplies = (json['replies'] as List)
          .map((r) => CommentModel.fromJson(r as Map<String, dynamic>))
          .toList();
    }

    return CommentModel(
      id: json['id'] ?? '',
      content: json['content'] ?? '',
      userId: json['userId'] ?? '',
      userName: json['userName'] ?? 'Unknown',
      userAvatar: json['userAvatar'] ?? '',
      postId: json['postId'] ?? '',
      parentId: json['parentId'],
      likesCount: json['likesCount'] ?? 0,
      repliesCount: json['repliesCount'] ?? 0,
      isLiked: json['isLiked'] ?? false,
      isOwn: json['isOwn'] ?? false,
      replies: parsedReplies,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'userId': userId,
      'userName': userName,
      'userAvatar': userAvatar,
      'postId': postId,
      'parentId': parentId,
      'likesCount': likesCount,
      'repliesCount': repliesCount,
      'isLiked': isLiked,
      'isOwn': isOwn,
      'replies': replies.map((r) => r.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  CommentModel copyWith({
    String? id,
    String? content,
    String? userId,
    String? userName,
    String? userAvatar,
    String? postId,
    String? parentId,
    int? likesCount,
    int? repliesCount,
    bool? isLiked,
    bool? isOwn,
    List<CommentModel>? replies,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CommentModel(
      id: id ?? this.id,
      content: content ?? this.content,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAvatar: userAvatar ?? this.userAvatar,
      postId: postId ?? this.postId,
      parentId: parentId ?? this.parentId,
      likesCount: likesCount ?? this.likesCount,
      repliesCount: repliesCount ?? this.repliesCount,
      isLiked: isLiked ?? this.isLiked,
      isOwn: isOwn ?? this.isOwn,
      replies: replies ?? this.replies,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        content,
        userId,
        userName,
        userAvatar,
        postId,
        parentId,
        likesCount,
        repliesCount,
        isLiked,
        isOwn,
        replies,
        createdAt,
        updatedAt,
      ];
}

/// Response pentru paginarea comentariilor
class CommentsResponse {
  final List<CommentModel> comments;
  final int total;
  final int page;
  final int totalPages;

  CommentsResponse({
    required this.comments,
    required this.total,
    required this.page,
    required this.totalPages,
  });

  factory CommentsResponse.fromJson(Map<String, dynamic> json) {
    return CommentsResponse(
      comments: (json['comments'] as List? ?? [])
          .map((c) => CommentModel.fromJson(c as Map<String, dynamic>))
          .toList(),
      total: json['total'] ?? 0,
      page: json['page'] ?? 1,
      totalPages: json['totalPages'] ?? 1,
    );
  }

  bool get hasMore => page < totalPages;
}
