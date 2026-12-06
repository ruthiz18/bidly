import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

/// The only file that knows Firebase Auth exists.
class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// Emits the signed-in user's uid, or null when signed out.
  Stream<String?> authStateChanges() =>
      _auth.authStateChanges().map((u) => u?.uid);

  String? get currentUid => _auth.currentUser?.uid;

  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = AppUser(
      uid: cred.user!.uid,
      name: name.trim(),
      email: email.trim(),
      role: role,
    );
    await cred.user!.updateDisplayName(user.name);
    await _db.collection('users').doc(user.uid).set(user.toMap());
    try {
      await cred.user!.sendEmailVerification();
    } catch (_) {
      // Not fatal: they can resend it from Profile.
    }
    return user;
  }

  Future<void> logIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> logOut() => _auth.signOut();

  /// Revokes every session (needs the signOutEverywhere Cloud Function), then
  /// signs this device out as well.
  Future<void> signOutEverywhere() async {
    await FirebaseFunctions.instance.httpsCallable('signOutEverywhere').call();
    await _auth.signOut();
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  bool get emailVerified => _auth.currentUser?.emailVerified ?? true;

  Future<void> sendVerificationEmail() async =>
      _auth.currentUser?.sendEmailVerification();

  /// Re-reads the account so [emailVerified] reflects a click on the link.
  Future<bool> refreshVerified() async {
    await _auth.currentUser?.reload();
    return emailVerified;
  }

  /// Changes the display name (auth profile and users/{uid}).
  Future<void> updateName(String uid, String name) async {
    final clean = name.trim();
    await _db.collection('users').doc(uid).update({'name': clean});
    await _auth.currentUser?.updateDisplayName(clean);
  }

  /// Deletes the account. Needs the password again (Firebase asks for a
  /// recent sign-in). Listings and bids stay for the other people in them.
  Future<void> deleteAccount(String password) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final email = user.email;
    if (email == null) return;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
    await _db.collection('users').doc(user.uid).delete();
    await user.delete();
  }

  /// Remembers this phone's push token on the user's profile.
  Future<void> saveFcmToken(String uid, String token) =>
      _db.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayUnion([token]),
      });

  Future<void> removeFcmToken(String uid, String token) =>
      _db.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayRemove([token]),
      });

  Future<AppUser?> fetchUser(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return doc.exists ? AppUser.fromDoc(doc) : null;
  }

  /// Saves (or, with null, removes) the profile picture URL. The rules let a
  /// person update their own users/{uid} document.
  Future<void> updatePhoto(String uid, String? url) =>
      _db.collection('users').doc(uid).update({
        'photoUrl': url ?? FieldValue.delete(),
      });

  /// Turns Firebase error codes into sentences a person can act on.
  static String messageFor(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'An account with this email already exists. Try logging in.';
        case 'invalid-email':
          return 'That email address does not look right.';
        case 'weak-password':
          return 'Choose a stronger password (at least 6 characters).';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email or password is incorrect.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment and try again.';
        case 'network-request-failed':
          return 'No connection. Check your internet and try again.';
        case 'requires-recent-login':
          return 'Please sign in again, then retry.';
      }
      return 'Something went wrong signing you in. Please try again.';
    }
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'The database refused that request. Please try again later.';
    }
    return 'Something went wrong. Please try again.';
  }
}
