import '../entities/auth_user.dart';

abstract class AuthRepository {
  // Ascultă în timp real dacă userul e logat sau nu
  Stream<AuthUser> get user;
  AuthUser get currentUser;

  // Metodele propriu-zise
  Future<AuthUser> signInWithGoogle();
  Future<void> signOut();
  Future<AuthUser> signUp({
    required String email, 
    required String password, 
    required String name
  });
  Future<AuthUser> logIn({
    required String email, 
    required String password
  });
  Future<void> updateProfile({String? name, String? photoPath});

  // Password management
  Future<void> forgotPassword(String email);
  Future<void> resetPassword({required String token, required String newPassword});
  Future<void> changePassword({required String currentPassword, required String newPassword});
  
  // Email verification
  Future<void> resendVerificationEmail();
  
  // Username validation
  Future<bool> checkUsernameAvailability(String username);
  
  // Account management (GDPR)
  Future<void> deleteAccount(String password);
}