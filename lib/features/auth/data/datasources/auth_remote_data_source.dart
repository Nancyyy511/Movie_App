import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:movie/features/auth/data/auth_error_mapper.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/domain/repositories/auth_repository.dart';

/// Talks to the authentication SDKs.
///
/// Implementations may throw the SDKs' own exceptions
/// ([FirebaseAuthException], [GoogleSignInException]) or an [AuthFailure];
/// the repository converts everything into [AuthFailure].
abstract class AuthRemoteDataSource {
  Stream<AuthUser?> authStateChanges();

  AuthUser? get currentUser;

  Future<AuthUser> createAccount({
    required String name,
    required String email,
    required String password,
  });

  Future<AuthUser> signIn({required String email, required String password});

  Future<GoogleSignInResult> signInWithGoogle();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> signOut();

  Future<void> deleteCurrentUser();
}

/// Production implementation: Firebase Auth + Google Sign-In (v7 API).
///
/// The SDK instances are only touched when a method is called, so creating
/// this object never requires Firebase to be initialized.
class FirebaseAuthRemoteDataSource implements AuthRemoteDataSource {
  FirebaseAuthRemoteDataSource({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
    : _authOverride = auth,
      _googleOverride = googleSignIn;

  final FirebaseAuth? _authOverride;
  final GoogleSignIn? _googleOverride;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  GoogleSignIn get _google => _googleOverride ?? GoogleSignIn.instance;

  /// google_sign_in 7 requires `initialize()` to be awaited exactly once
  /// before any other call.
  Future<void>? _googleInit;
  Future<void> _ensureGoogleInitialized() =>
      _googleInit ??= _google.initialize();

  static AuthUser _toAuthUser(User user, {String? displayName}) => AuthUser(
    uid: user.uid,
    email: user.email,
    displayName: displayName ?? user.displayName,
  );

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(
    (user) => user == null ? null : _toAuthUser(user),
  );

  @override
  AuthUser? get currentUser {
    final user = _auth.currentUser;
    return user == null ? null : _toAuthUser(user);
  }

  @override
  Future<AuthUser> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    try {
      await user.updateDisplayName(name);
    } on FirebaseAuthException {
      // Not fatal: the Firestore profile is the source of truth for the
      // name, and the account already exists at this point.
    }
    return _toAuthUser(user, displayName: name);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _toAuthUser(credential.user!);
  }

  @override
  Future<GoogleSignInResult> signInWithGoogle() async {
    await _ensureGoogleInitialized();
    if (!_google.supportsAuthenticate()) {
      throw const AuthFailure(
        AuthErrorCode.googleUnavailable,
        'Google sign-in is not supported on this device.',
      );
    }
    // Throws GoogleSignInException(canceled) if the user closes the picker.
    final account = await _google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw AuthErrorMapper.missingGoogleToken;

    final credential = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
    return GoogleSignInResult(
      user: _toAuthUser(credential.user!),
      isNewUser: credential.additionalUserInfo?.isNewUser ?? false,
    );
  }

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    // Also forget the Google account, so the next Google sign-in shows the
    // account picker again. Only if Google was used in this run.
    if (_googleInit != null) {
      try {
        await _google.signOut();
      } on Object {
        // Firebase is already signed out; the Google SDK is best effort.
      }
    }
  }

  @override
  Future<void> deleteCurrentUser() async {
    await _auth.currentUser?.delete();
  }
}

/// Used where Firebase is NOT configured (web, Windows, macOS) and as the
/// default in tests. No user is ever signed in, and every action fails
/// with a clear message: it never pretends to authenticate.
class UnavailableAuthRemoteDataSource implements AuthRemoteDataSource {
  const UnavailableAuthRemoteDataSource();

  static const AuthFailure _failure = AuthFailure(
    AuthErrorCode.unavailable,
    'Sign-in is not available on this device.',
  );

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(null);

  @override
  AuthUser? get currentUser => null;

  @override
  Future<AuthUser> createAccount({
    required String name,
    required String email,
    required String password,
  }) => Future.error(_failure);

  @override
  Future<AuthUser> signIn({required String email, required String password}) =>
      Future.error(_failure);

  @override
  Future<GoogleSignInResult> signInWithGoogle() => Future.error(_failure);

  @override
  Future<void> sendPasswordResetEmail(String email) => Future.error(_failure);

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteCurrentUser() async {}
}
