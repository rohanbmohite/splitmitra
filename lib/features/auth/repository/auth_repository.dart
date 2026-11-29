import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/features/profile/repository/account_data_repository.dart';

class AuthRepository {
  final FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firebaseFirestore;

  AuthRepository({
    required FirebaseAuth firebaseAuth,
    required FirebaseFirestore firestore,
  }) : _firebaseAuth = firebaseAuth,
       _firebaseFirestore = firestore;

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  // ------------------------------------------------------------------
  // Sign up
  // ------------------------------------------------------------------

  Future<User?> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user != null) {
      await _firebaseFirestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name,
        'email': email.trim().toLowerCase(),
        'avatarId': 'avatar1',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await user.updateDisplayName(name);

      // Send the initial verification email.
      // If sending fails, the user can retry from the verification screen.
      try {
        await user.sendEmailVerification();
      } on FirebaseAuthException {
        // Do not treat account creation as failed.
      }
    }

    return user;
  }

  // ------------------------------------------------------------------
  // Login / logout / password reset
  // ------------------------------------------------------------------

  Future<User?> login({required String email, required String password}) async {
    final credential = await _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    return credential.user;
  }

  Future<void> logout() async {
    await _firebaseAuth.signOut();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
  }

  // ------------------------------------------------------------------
  // Email verification
  // ------------------------------------------------------------------

  /// Reloads the Firebase user and returns the latest user instance.
  Future<User?> reloadCurrentUser() async {
    final user = _firebaseAuth.currentUser;

    if (user == null) return null;

    await user.reload();

    return _firebaseAuth.currentUser;
  }

  /// Sends another verification email to the current user.
  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;

    if (user == null) {
      throw Exception('No user is currently signed in.');
    }

    if (user.emailVerified) {
      return;
    }

    await user.sendEmailVerification();
  }

  // ------------------------------------------------------------------
  // Profile safety net
  // ------------------------------------------------------------------

  Future<void> ensureUserProfileExists(User user) async {
    final docRef = _firebaseFirestore.collection('users').doc(user.uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      await docRef.set({
        'uid': user.uid,
        'name': user.displayName ?? user.email?.split('@').first ?? 'User',
        'email': (user.email ?? '').toLowerCase(),
        'avatarId': 'avatar1',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // ------------------------------------------------------------------
  // Account deletion
  // ------------------------------------------------------------------

  /// Firebase requires a recent login before deleting an account.
  Future<void> reauthenticate(String password) async {
    final user = _firebaseAuth.currentUser;

    if (user == null || user.email == null) {
      throw Exception('No user logged in');
    }

    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: password,
    );

    await user.reauthenticateWithCredential(credential);
  }

  /// Deletes all data tied to the user, then the Auth account.
  Future<void> deleteAccount() async {
    final user = _firebaseAuth.currentUser;

    if (user == null) return;

    await getIt<AccountDataRepository>().deleteAllUserData(user.uid);

    await user.delete();
  }
}
