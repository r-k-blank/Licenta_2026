import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../../../core/services/secure_storage_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  String? _cachedToken; // Cache token pentru WebSocket

  AuthBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthState.unknown()) {
    
    // 1. Ascultăm stream-ul de la Firebase (Verifică dacă e logat la start)
    on<AuthSubscriptionRequested>(_onSubscriptionRequested);
    
    // 2. Google Login
    on<AuthGoogleLoginPressed>(_onGoogleLoginPressed);
    
    // 3. Logout
    on<AuthLogoutPressed>(_onLogoutPressed);

    // 👇 4. ACESTEA LIPSEAU! (Înregistrarea evenimentelor de Email)
    on<AuthSignUpPressed>(_onSignUpPressed);
    on<AuthLoginPressed>(_onLoginPressed);
    on<AuthUpdateProfile>(_onUpdateProfile);
    
    // Preîncarcă token-ul
    _loadToken();
  }
  
  Future<void> _loadToken() async {
    _cachedToken = await SecureStorageService.getAccessToken();
  }

  // --- HANDLERS ---

  Future<void> _onSubscriptionRequested(
    AuthSubscriptionRequested event,
    Emitter<AuthState> emit,
  ) async {
    // Reîncarcă token-ul la fiecare subscription
    _cachedToken = await SecureStorageService.getAccessToken();
    
    await emit.forEach(
      _authRepository.user,
      onData: (user) {
        if (user.isNotEmpty) {
          return AuthState.authenticated(user, token: _cachedToken);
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
    emit(const AuthState.loading());
    try {
      await _authRepository.signInWithGoogle();
    } catch (e) {
      emit(AuthState.error(e.toString()));
      emit(const AuthState.unauthenticated());
    }
  }

  Future<void> _onLogoutPressed(
    AuthLogoutPressed event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.signOut();
  }

  // 👇 LOGICA PENTRU SIGN UP
  Future<void> _onSignUpPressed(
    AuthSignUpPressed event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      await _authRepository.signUp(
        email: event.email,
        password: event.password,
        name: event.name,
      );
      // Nu emitem "Authenticated" aici, pentru că _onSubscriptionRequested
      // va simți automat că s-a creat userul și va actualiza starea.
    } catch (e) {
      emit(AuthState.error(e.toString()));
      emit(const AuthState.unauthenticated());
    }
  }

  // 👇 LOGICA PENTRU LOGIN
  Future<void> _onLoginPressed(
    AuthLoginPressed event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      await _authRepository.logIn(
        email: event.email,
        password: event.password,
      );
    } catch (e) {
      emit(AuthState.error(e.toString()));
      emit(const AuthState.unauthenticated());
    }
  }

  Future<void> _onUpdateProfile(
  AuthUpdateProfile event,
  Emitter<AuthState> emit,
) async {
  // Nu dăm emit(loading) aici ca să nu blocăm tot ecranul, 
  // dar putem gestiona loading-ul local în ecranul de editare.
  try {
    await _authRepository.updateProfile(
      name: event.name,
      photoPath: event.photoPath,
    );
    // După update, cerem o reîmprospătare a datelor
    add(AuthSubscriptionRequested());
  } catch (e) {
    emit(AuthState.error(e.toString()));
  }
}
}