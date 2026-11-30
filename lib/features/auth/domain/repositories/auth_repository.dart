import 'package:movie/features/auth/domain/entities/auth_user.dart';

/// Result of a Google sign-in.
class GoogleSignInResult {
  const GoogleSignInResult({required this.user, required this.isNewUser});

  final AuthUser user;

  /// True the first time this Google account signs in to the app.
  final bool isNewUser;
}

/// CONTRACT for authentication, written by the domain layer and
/// implemented by the data layer (Firebase Auth + Google Sign-In).
///
/// Every method may throw an `AuthFailure` (never a raw Firebase error).
abstract class AuthRepository {
  /// Emits the current user (or null) when listened to, then every change:
  /// sign-in, sign-out, and the session restored at app start.
  Stream<AuthUser?> authStateChanges();

  /// The signed-in user right now, or null.
  AuthUser? get currentUser;

  /// Creates an email/password account and sets its display name.
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  });

  Future<AuthUser> login({required String email, required String password});

  Future<GoogleSignInResult> signInWithGoogle();

  Future<void> sendPasswordResetEmail(String email);

  /// Signs out of Firebase and of the Google SDK.
  Future<void> logout();

  /// Deletes the account that was JUST created. Only used to undo a
  /// registration whose profile could not be saved.
  Future<void> deleteCurrentUser();
}
