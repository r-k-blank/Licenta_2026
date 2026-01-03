// lib/features/auth/presentation/bloc/auth_event.dart
import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object> get props => [];
}

// 1. Aplicația pornește și vrea să asculte dacă userul e deja logat
class AuthSubscriptionRequested extends AuthEvent {}

// 2. Utilizatorul apasă butonul "Google"
class AuthGoogleLoginPressed extends AuthEvent {}

// 3. Utilizatorul apasă "Logout"
class AuthLogoutPressed extends AuthEvent {}

class AuthSignUpPressed extends AuthEvent {
  final String email;
  final String password;
  final String name;

  AuthSignUpPressed({required this.email, required this.password, required this.name});
}

// Eveniment când apasă pe butonul "Login"
class AuthLoginPressed extends AuthEvent {
  final String email;
  final String password;

  AuthLoginPressed({required this.email, required this.password});
}

class AuthUpdateProfile extends AuthEvent {
  final String? name;
  final String? photoPath;

  AuthUpdateProfile({this.name, this.photoPath});
}