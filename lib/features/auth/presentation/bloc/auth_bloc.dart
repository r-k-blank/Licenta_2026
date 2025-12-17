// lib/features/auth/presentation/bloc/auth_bloc.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;

  AuthBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthState.unknown()) {
    
    // 1. Ascultăm stream-ul de la Firebase (Real-time auth)
    on<AuthSubscriptionRequested>(_onSubscriptionRequested);
    
    // 2. Gestionăm click-ul pe Google Login
    on<AuthGoogleLoginPressed>(_onGoogleLoginPressed);
    
    // 3. Gestionăm Logout
    on<AuthLogoutPressed>(_onLogoutPressed);
  }

  Future<void> _onSubscriptionRequested(
    AuthSubscriptionRequested event,
    Emitter<AuthState> emit,
  ) async {
    // Magia BLoC: emit.forEach ascultă stream-ul din Repository
    // De fiecare dată când Firebase zice "s-a schimbat userul", noi emitem o stare nouă
    await emit.forEach(
      _authRepository.user,
      onData: (user) {
        if (user.isNotEmpty) {
          return AuthState.authenticated(user);
        }
        return const AuthState.unauthenticated();
      },
      onError: (_, __) => const AuthState.error("Eroare la verificarea autentificării"),
    );
  }

  Future<void> _onGoogleLoginPressed(
    AuthGoogleLoginPressed event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading()); // Arătăm spinner-ul
    try {
      await _authRepository.signInWithGoogle();
      // Nu trebuie să emitem "Authenticated" aici manual.
      // Stream-ul de la _onSubscriptionRequested va detecta schimbarea automat!
    } catch (e) {
      emit(AuthState.error(e.toString()));
      // Dacă eșuează, revenim la starea de neautentificat după puțin timp
      emit(const AuthState.unauthenticated()); 
    }
  }

  Future<void> _onLogoutPressed(
    AuthLogoutPressed event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.signOut();
  }
}