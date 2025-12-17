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