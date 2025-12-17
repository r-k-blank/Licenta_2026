import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
// 👇 1. AM SCOS 'show GoogleSignIn'. Acum avem acces la TOATE clasele (Account, Auth etc.)
import 'package:google_sign_in/google_sign_in.dart' as gsi; 
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final firebase_auth.FirebaseAuth _firebaseAuth;
  final gsi.GoogleSignIn _googleSignIn;

  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    gsi.GoogleSignIn? googleSignIn,
  })  : _firebaseAuth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? gsi.GoogleSignIn();

  AuthUser _mapFirebaseUser(firebase_auth.User? user) {
    if (user == null) return AuthUser.empty;
    return AuthUser(
      id: user.uid,
      email: user.email ?? '',
      name: user.displayName ?? 'Explorer',
      photoUrl: user.photoURL,
    );
  }

  @override
  Stream<AuthUser> get user {
    return _firebaseAuth.authStateChanges().map(_mapFirebaseUser);
  }

  @override
  AuthUser get currentUser {
    return _mapFirebaseUser(_firebaseAuth.currentUser);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    try {
      // 👇 Acum gsi.GoogleSignInAccount este vizibil și recunoscut
      final gsi.GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      
      if (googleUser == null) {
        return AuthUser.empty; 
      }

      // 👇 Acum gsi.GoogleSignInAuthentication este vizibil și recunoscut
      final gsi.GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final firebase_auth.AuthCredential credential = 
        firebase_auth.GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

      await _firebaseAuth.signInWithCredential(credential);

      return currentUser;
    } catch (e) {
      // ignore: avoid_print
      print("Eroare la Google Sign In: $e");
      throw Exception('Logare eșuată: $e');
    }
  }

  @override
  Future<void> signOut() async {
    await Future.wait([
      _googleSignIn.signOut(),
      _firebaseAuth.signOut(),
    ]);
  }
}