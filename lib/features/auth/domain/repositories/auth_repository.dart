import '../entities/auth_user.dart';

abstract class AuthRepository {
  // Ascultă în timp real dacă userul e logat sau nu
  Stream<AuthUser> get user;

  // Metodele propriu-zise
  Future<AuthUser> signInWithGoogle();
  Future<void> signOut();
  
  // Returnează userul curent (dacă există)
  AuthUser get currentUser;
}