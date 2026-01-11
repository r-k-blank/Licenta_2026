/// Model pentru utilizator
class UserModel {
  final String id;
  final String email;
  final String username;
  final String? avatar;
  final String? bio;
  final bool isPrivate;
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.username,
    this.avatar,
    this.bio,
    this.isPrivate = false,
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? '',
      email: json['email'] ?? '',
      username: json['username'] ?? json['email']?.split('@')[0] ?? '',
      avatar: json['avatar'],
      bio: json['bio'],
      isPrivate: json['isPrivate'] ?? false,
      postsCount: json['postsCount'] ?? 0,
      followersCount: json['followersCount'] ?? 0,
      followingCount: json['followingCount'] ?? 0,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'username': username,
      'avatar': avatar,
      'bio': bio,
      'isPrivate': isPrivate,
      'postsCount': postsCount,
      'followersCount': followersCount,
      'followingCount': followingCount,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? username,
    String? avatar,
    String? bio,
    bool? isPrivate,
    int? postsCount,
    int? followersCount,
    int? followingCount,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      username: username ?? this.username,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      isPrivate: isPrivate ?? this.isPrivate,
      postsCount: postsCount ?? this.postsCount,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isEmpty => id.isEmpty;
  bool get isNotEmpty => id.isNotEmpty;

  static const UserModel empty = UserModel(
    id: '',
    email: '',
    username: '',
  );

  @override
  String toString() {
    return 'UserModel(id: $id, username: $username, email: $email)';
  }
}
