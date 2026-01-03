import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:google_sign_in/google_sign_in.dart' as gsi;
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';
import 'dart:io'; // Pentru File
import 'package:firebase_storage/firebase_storage.dart'; // Pentru Storage

class AuthRepositoryImpl implements AuthRepository {
  final firebase_auth.FirebaseAuth _firebaseAuth;
  final gsi.GoogleSignIn _googleSignIn;
  final FirebaseFirestore _firestore;

  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    gsi.GoogleSignIn? googleSignIn,
    FirebaseFirestore? firestore,
  })  : _firebaseAuth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? gsi.GoogleSignIn(),
        _firestore = firestore ?? FirebaseFirestore.instance;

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

  // --- GOOGLE SIGN IN ---
  @override
  Future<AuthUser> signInWithGoogle() async {
    try {
      final gsi.GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      
      if (googleUser == null) {
        return AuthUser.empty; 
      }

      final gsi.GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final firebase_auth.AuthCredential credential = 
        firebase_auth.GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

      final userCredential = await _firebaseAuth.signInWithCredential(credential);
      final user = userCredential.user;

      if (user != null) {
        // Aici nu trimitem explicitName, deci ia numele din Google
        await _saveUserDataToFirestore(user);
      }

      return currentUser;
    } catch (e) {
      // ignore: avoid_print
      print("Eroare la Google Sign In: $e");
      throw Exception('Logare eșuată: $e');
    }
  }

  // --- EMAIL SIGN UP (NOU) ---
  @override
  Future<AuthUser> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      // 1. Creăm contul
      final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      final firebaseUser = userCredential.user;

      if (firebaseUser != null) {
        // 2. Actualizăm profilul Auth (ca să aibă nume și acolo)
        await firebaseUser.updateDisplayName(name);
        
        // 3. Salvăm în Firestore folosind parametrul 'explicitName'
        await _saveUserDataToFirestore(firebaseUser, explicitName: name);
        
        // Returnăm userul mapat (dar facem refresh ca să prindă numele nou)
        await firebaseUser.reload();
        return _mapFirebaseUser(_firebaseAuth.currentUser);
      }
      return AuthUser.empty;
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  // --- EMAIL LOGIN (NOU) ---
  @override
  Future<AuthUser> logIn({
    required String email, 
    required String password
  }) async {
    try {
      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email, 
        password: password
      );
      return _mapFirebaseUser(userCredential.user);
    } catch (e) {
      throw Exception('Login failed: ${e.toString()}');
    }
  }

  @override
  Future<void> signOut() async {
    await Future.wait([
      _googleSignIn.signOut(),
      _firebaseAuth.signOut(),
    ]);
  }

  // --- FUNCȚIA DE SALVARE (UNIFICATĂ) ---
  // Acum acceptă un parametru opțional {explicitName}
  // --- FUNCȚIA DE SALVARE INTELIGENTĂ ---
  Future<void> _saveUserDataToFirestore(firebase_auth.User user, {String? explicitName}) async {
    // 1. Facem referință la locul din baza de date
    final docRef = _firestore.collection('users').doc(user.uid);
    
    // 2. Citim ce e acum acolo
    final docSnapshot = await docRef.get();

    // 3. Pregătim datele noi (doar cele esențiale)
    final Map<String, dynamic> dataToSave = {
      'email': user.email ?? '',
      'lastSeen': DateTime.now().toIso8601String(),
    };

    // 4. LOGICA PENTRU NUME:
    // Dacă am primit un nume explicit (de la Register), îl punem.
    // Altfel, dacă userul NU are nume în baza de date, punem cel de la Google.
    // (Asta protejează nickname-ul custom dacă utilizatorul și l-a schimbat deja)
    if (explicitName != null) {
      dataToSave['name'] = explicitName;
    } else if (!docSnapshot.exists || !docSnapshot.data()!.containsKey('name')) {
      dataToSave['name'] = user.displayName ?? 'Explorer';
    }

    // 5. LOGICA PENTRU POZĂ (CRITICĂ!):
    // Scriem poza de la Google (photoURL) DOAR DACĂ în baza de date NU există deja o poză.
    // Astfel, dacă tu ai pus o poză Base64, Google nu o va mai atinge.
    if (!docSnapshot.exists || !docSnapshot.data()!.containsKey('photoUrl')) {
      if (user.photoURL != null) {
        dataToSave['photoUrl'] = user.photoURL;
      }
    }

    // 6. Salvăm (facem merge ca să nu ștergem alte câmpuri)
    await docRef.set(dataToSave, SetOptions(merge: true));
  }
  @override
  Future<void> updateProfile({String? name, String? photoPath}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
       print("LOG: 🛑 User e null! Nu pot face update.");
       return;
    }

    print("LOG: 1. Start Update. Name: $name, Are Poza: ${photoPath != null}");

    try {
      // 1. Încercăm întâi actualizarea numelui în Auth (Google Auth)
      if (name != null) {
        print("LOG: 1.5. Încerc updateDisplayName...");
        // AICI CRED CĂ SE BLOCHEAZĂ din cauza DEVELOPER_ERROR
        await user.updateDisplayName(name); 
        print("LOG: 1.6. updateDisplayName reușit!");
      }

      // 2. Pregătim datele pentru Firestore
      final updateData = <String, dynamic>{};
      
      if (name != null) updateData['name'] = name;
      
      if (photoPath != null) {
        print("LOG: 2. Procesez poza Base64...");
        updateData['photoUrl'] = photoPath; 
      }

      print("LOG: 3. Încerc scrierea în Firestore...");

      if (updateData.isNotEmpty) {
        await _firestore.collection('users').doc(user.uid).set(
          updateData, 
          SetOptions(merge: true)
        );
        print("LOG: 4. Scriere în Firestore reușită!");
      } else {
        print("LOG: ⚠️ Nu am avut date de scris în Firestore.");
      }

      print("LOG: 5. Fac reload la user...");
      await user.reload();
      print("LOG: ✅ GATA! Totul e ok.");
      
    } catch (e) {
      print("LOG: ❌ EROARE CRITICĂ: $e");
      // Nu dăm throw, doar printăm ca să nu crape UI-ul
    }
  }
}