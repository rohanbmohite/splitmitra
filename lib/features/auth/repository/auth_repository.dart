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

  /// Emits the current user whenever auth state changes (login/logout)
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
      email: email,
      password: password,
    );

    final user = credential.user;

    if (user != null) {
      await _firebaseFirestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name,
        // Stored in lowercase so "add member by email" always matches.
        'email': email.trim().toLowerCase(),
        'avatarId': 'avatar1',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await user.updateDisplayName(name);

      // NEW: ask the user to verify their email. A failure here must
      // never break signup, so it is ignored.
      try {
        await user.sendEmailVerification();
      } catch (_) {}
    }
    return user;
  }

  // ------------------------------------------------------------------
  // Login / logout / password reset
  // ------------------------------------------------------------------

  Future<User?> login({required String email, required String password}) async {
    final credential = await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credential.user;
  }

  Future<void> logout() async {
    await _firebaseAuth.signOut();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  // ------------------------------------------------------------------
  // Profile safety net
  // ------------------------------------------------------------------

  /// Ensures a Firestore profile exists for the signed-in user.
  /// Creates it if a partial signup left the account without one.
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
  // NEW: email verification
  // ------------------------------------------------------------------

  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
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

  /// CHANGED: deletes ALL data tied to the user, then the Auth account.
  /// (Before, it only removed the profile and left notifications, groups
  /// and other traces behind.)
  Future<void> deleteAccount() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;

    // 1. Remove all Firestore data for this user. This needs the live
    //    session, so it must run before the Auth account is deleted.
    await getIt<AccountDataRepository>().deleteAllUserData(user.uid);

    // 2. Delete the sign-in account itself.
    await user.delete();
  }
}
