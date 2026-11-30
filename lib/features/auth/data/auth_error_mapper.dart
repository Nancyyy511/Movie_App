import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:movie/features/auth/domain/entities/auth_failure.dart';

/// Converts Firebase Auth / Google Sign-In errors into [AuthFailure]s with
/// safe, user-facing messages. Raw SDK messages are kept only as `cause`
/// (for debugging), never shown.
class AuthErrorMapper {
  AuthErrorMapper._();

  static const String _unknownMessage =
      'Something went wrong. Please try again.';

  static AuthFailure fromFirebaseAuth(FirebaseAuthException error) {
    final (code, message) = switch (error.code) {
      'email-already-in-use' => (
        AuthErrorCode.emailAlreadyInUse,
        'An account already exists for this email.',
      ),
      'invalid-email' || 'missing-email' => (
        AuthErrorCode.invalidEmail,
        'Enter a valid email address.',
      ),
      'weak-password' || 'password-does-not-meet-requirements' => (
        AuthErrorCode.weakPassword,
        'Password is too weak. Use at least 6 characters.',
      ),
      // With email enumeration protection (the default for new projects)
      // Firebase returns invalid-credential for BOTH unknown emails and
      // wrong passwords, so the message must not say which one it was.
      'invalid-credential' ||
      'invalid-login-credentials' ||
      'wrong-password' ||
      'user-not-found' => (
        AuthErrorCode.invalidCredentials,
        'Email or password is incorrect.',
      ),
      'user-disabled' => (
        AuthErrorCode.userDisabled,
        'This account has been disabled.',
      ),
      'too-many-requests' => (
        AuthErrorCode.tooManyRequests,
        'Too many attempts. Please wait a moment and try again.',
      ),
      'network-request-failed' => (
        AuthErrorCode.network,
        'No internet connection. Check your connection and try again.',
      ),
      'operation-not-allowed' => (
        AuthErrorCode.operationNotAllowed,
        'This sign-in method is not enabled yet.',
      ),
      'account-exists-with-different-credential' ||
      'credential-already-in-use' => (
        AuthErrorCode.accountExistsWithDifferentCredential,
        'An account already exists for this email with a different '
            'sign-in method. Sign in with your email and password.',
      ),
      'requires-recent-login' || 'user-token-expired' => (
        AuthErrorCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      ),
      _ => (AuthErrorCode.unknown, _unknownMessage),
    };
    return AuthFailure(code, message, cause: error);
  }

  static AuthFailure fromGoogle(GoogleSignInException error) {
    final (code, message) = switch (error.code) {
      GoogleSignInExceptionCode.canceled => (
        AuthErrorCode.googleCancelled,
        'Google sign-in was cancelled.',
      ),
      GoogleSignInExceptionCode.interrupted => (
        AuthErrorCode.googleCancelled,
        'Google sign-in was interrupted. Please try again.',
      ),
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError => (
        AuthErrorCode.googleConfiguration,
        'Google sign-in is not configured correctly for this app.',
      ),
      GoogleSignInExceptionCode.uiUnavailable => (
        AuthErrorCode.googleUnavailable,
        'Google sign-in is not available right now.',
      ),
      _ => (AuthErrorCode.unknown, _unknownMessage),
    };
    return AuthFailure(code, message, cause: error);
  }

  static const AuthFailure missingGoogleToken = AuthFailure(
    AuthErrorCode.googleTokenMissing,
    'Google did not return a sign-in token. Please try again.',
  );

  static AuthFailure unknown(Object error) =>
      AuthFailure(AuthErrorCode.unknown, _unknownMessage, cause: error);
}
