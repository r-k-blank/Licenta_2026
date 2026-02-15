// lib/features/auth/presentation/bloc/auth_state.dart
import 'package:equatable/equatable.dart';
import '../../domain/entities/auth_user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated, loading, error }

class AuthState extends Equatable {
  final AuthStatus status;
  final AuthUser user;
  final String? errorMessage;
  final String? token; // Token pentru WebSocket connection

  const AuthState._({
    this.status = AuthStatus.unknown,
    this.user = AuthUser.empty,
    this.errorMessage,
    this.token,
  });

  // Starea inițială (nu știm nimic)
  const AuthState.unknown() : this._();

  // Starea când userul e logat
  const AuthState.authenticated(AuthUser user, {String? token})
      : this._(status: AuthStatus.authenticated, user: user, token: token);

  // Starea când userul NU e logat
  const AuthState.unauthenticated()
      : this._(status: AuthStatus.unauthenticated);

  // Starea de încărcare (când se învârte rotița)
  const AuthState.loading() : this._(status: AuthStatus.loading);

  // Starea de eroare
  const AuthState.error(String message)
      : this._(status: AuthStatus.error, errorMessage: message);

  @override
  List<Object?> get props => [status, user, errorMessage, token];
}