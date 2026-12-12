import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';

/// Result of an auth operation: either a user or a readable error message.
class AuthResult {
  const AuthResult.success(this.user) : error = null;
  const AuthResult.failure(this.error) : user = null;

  final User? user;
  final String? error;

  bool get isSuccess => user != null;
}

/// Authentication and profile bootstrap.
///
/// Contract for Hasanat:
///   * [authStateChanges] drives the auth gate.
///   * [signIn], [register], [signOut] return [AuthResult]; UI shows success
///     only after confirmation.
class AuthRepository {
  AuthRepository._();
  static final AuthRepository instance = AuthRepository._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  String get uid => _auth.currentUser!.uid;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _ensureProfile(cred.user!);
      return AuthResult.success(cred.user);
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(authErrorMessage(e));
    }
  }

  Future<AuthResult> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await cred.user!.updateDisplayName(displayName.trim());
      await _ensureProfile(cred.user!, displayName: displayName.trim());
      return AuthResult.success(cred.user);
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(authErrorMessage(e));
    }
  }

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Not signed in with Google; ignore.
    }
    await _auth.signOut();
  }

  static bool _googleInitialized = false;

  /// Google sign-in. On Android the OAuth client comes from
  /// google-services.json, so no client ID is needed here.
  Future<AuthResult> signInWithGoogle() async {
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize();
        _googleInitialized = true;
      }
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        return const AuthResult.failure(
          'Google sign-in failed: no ID token returned.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final cred = await _auth.signInWithCredential(credential);
      await _ensureProfile(cred.user!);
      return AuthResult.success(cred.user);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const AuthResult.failure('Google sign-in was cancelled.');
      }
      return AuthResult.failure('Google sign-in failed (${e.code.name}).');
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(authErrorMessage(e));
    }
  }

  /// Creates the profile document on first sign-in without resetting points.
  Future<void> _ensureProfile(User user, {String? displayName}) async {
    final ref = _db.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;

    final profile = AppUser(
      uid: user.uid,
      displayName: displayName ?? user.displayName ?? 'Student',
      dailyGoalMinutes: 60,
      totalPoints: 0,
    );
    // Transaction: never overwrite a profile that appeared in the meantime.
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists) return;
      tx.set(ref, profile.toMap());
    });
  }
}

/// Maps Firebase auth error codes to short messages students can act on.
String authErrorMessage(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'That email address is not valid.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Incorrect email or password.';
    case 'email-already-in-use':
      return 'An account already exists for this email. Try signing in.';
    case 'weak-password':
      return 'Password is too weak. Use at least 6 characters.';
    case 'too-many-requests':
      return 'Too many attempts. Wait a moment and try again.';
    case 'operation-not-allowed':
      return 'Email/password sign-in is not enabled for this project.';
    case 'network-request-failed':
      return 'Network error. Check your connection and try again.';
    default:
      return 'Sign-in failed (${e.code}). Please try again.';
  }
}
