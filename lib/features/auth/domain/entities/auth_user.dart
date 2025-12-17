class AuthUser {
  final String id;
  final String email;
  final String name;
  final String? photoUrl;

  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    this.photoUrl,
  });

  // Helper pentru a vedea dacă e gol
  static const empty = AuthUser(id: '', email: '', name: '');
  bool get isEmpty => this == AuthUser.empty;
  bool get isNotEmpty => this != AuthUser.empty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthUser && other.id == id && other.email == email;
  }

  @override
  int get hashCode => id.hashCode ^ email.hashCode;
}