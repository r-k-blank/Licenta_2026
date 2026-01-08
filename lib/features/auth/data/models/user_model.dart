import '../../domain/entities/auth_user.dart';

class UserModel extends AuthUser {
  final bool isPrivate; // 👈 Câmp nou

  const UserModel({
    required super.id,
    required super.email,
    required super.name,
    super.photoUrl,
    this.isPrivate = false, // Default e Public
  });

  factory UserModel.fromJson(Map<String, dynamic> json, String id) {
    return UserModel(
      id: id,
      email: json['email'] ?? '',
      name: json['name'] ?? 'No Name',
      photoUrl: json['photoUrl'],
      isPrivate: json['isPrivate'] ?? false, // Citim din DB
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'isPrivate': isPrivate, // Scriem în DB
      'lastSeen': DateTime.now().toIso8601String(),
    };
  }
  
  // Helper pentru a crea UserModel din entitatea AuthUser
  factory UserModel.fromEntity(AuthUser user) {
    return UserModel(
      id: user.id,
      email: user.email,
      name: user.name,
      photoUrl: user.photoUrl,
    );
  }
}