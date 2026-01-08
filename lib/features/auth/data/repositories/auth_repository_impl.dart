import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:google_sign_in/google_sign_in.dart' as gsi;
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

import '../../../../core/services/cloudinary_service.dart';

class AuthRepositoryImpl implements AuthRepository {
  final firebase_auth.FirebaseAuth _firebaseAuth;
  final gsi.GoogleSignIn _googleSignIn;
  final FirebaseFirestore _firestore;

  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    gsi.GoogleSignIn? googleSignIn,
    FirebaseFirestore? firestore,
  }) : _firebaseAuth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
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

      final gsi.GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final firebase_auth.AuthCredential credential =
          firebase_auth.GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );

      final userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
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
    required String password,
  }) async {
    try {
      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _mapFirebaseUser(userCredential.user);
    } catch (e) {
      throw Exception('Login failed: ${e.toString()}');
    }
  }

  @override
  Future<void> signOut() async {
    await Future.wait([_googleSignIn.signOut(), _firebaseAuth.signOut()]);
  }

  // --- FUNCȚIA DE SALVARE (UNIFICATĂ) ---
  // Acum acceptă un parametru opțional {explicitName}
  // --- FUNCȚIA DE SALVARE INTELIGENTĂ ---
  Future<void> _saveUserDataToFirestore(
    firebase_auth.User user, {
    String? explicitName,
  }) async {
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
    } else if (!docSnapshot.exists ||
        !docSnapshot.data()!.containsKey('name')) {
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
    if (user == null) return;

    final cloudinary = CloudinaryService();
    String? finalPhotoUrl;

    try {
      // 1. Dacă avem un path de fișier local, îl urcăm pe Cloudinary
      if (photoPath != null && !photoPath.startsWith('http')) {
        print("LOG: ☁️ Încep upload-ul pe Cloudinary...");
        finalPhotoUrl = await cloudinary.uploadImage(File(photoPath));
      } else {
        finalPhotoUrl =
            photoPath; // Păstrăm url-ul vechi dacă nu am ales poză nouă
      }

      // 2. Pregătim datele pentru Firestore
      final updateData = <String, dynamic>{};
      if (name != null) updateData['name'] = name;
      if (finalPhotoUrl != null) updateData['photoUrl'] = finalPhotoUrl;

      // 3. Salvăm în Firestore (link-ul, nu Base64!)
      if (updateData.isNotEmpty) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .set(updateData, SetOptions(merge: true));
        print("LOG: ✅ Firestore actualizat cu link-ul Cloudinary");
      }

      if (name != null) await user.updateDisplayName(name);
      if (finalPhotoUrl != null) await user.updatePhotoURL(finalPhotoUrl);

      await user.reload();
    } catch (e) {
      print("LOG: ❌ Eroare la updateProfile: $e");
    }
  }

  Future<void> setPrivacy(bool isPrivate) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;

    // 1. Actualizăm Profilul Utilizatorului
    await _firestore.collection('users').doc(user.uid).update({
      'isPrivate': isPrivate,
    });

    // 2. Sincronizăm TOATE postările anterioare (Batch Update)
    // Căutăm toate postările acestui user
    final userPostsSnapshot = await _firestore
        .collection('posts')
        .where('userId', isEqualTo: user.uid)
        .get();

    // Firestore permite operațiuni "Batch" (în calup) pentru eficiență
    // Nota: Un batch are limita de 500 operațiuni. Pentru licență e suficient.
    // Dacă ai avea mii de postări, s-ar face cu un loop.
    WriteBatch batch = _firestore.batch();

    for (var doc in userPostsSnapshot.docs) {
      batch.update(doc.reference, {'isPrivate': isPrivate});
    }

    await batch.commit();
    print(
      "✅ Privacy updated for User and ${userPostsSnapshot.docs.length} Posts.",
    );
  }
}
