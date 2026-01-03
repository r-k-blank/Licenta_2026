import '../../domain/entities/auth_user.dart';

class UserModel extends AuthUser {
  const UserModel({
    required super.id,
    required super.email,
    required super.name,
    super.photoUrl,
  });

  // Convertim din Firebase (JSON) în Dart
  factory UserModel.fromJson(Map<String, dynamic> json, String id) {
    return UserModel(
      id: id,
      email: json['email'] ?? '',
      name: json['name'] ?? 'No Name',
      photoUrl: json['photoUrl'],
    );
  }

  // Convertim din Dart în Firebase (JSON)
  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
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