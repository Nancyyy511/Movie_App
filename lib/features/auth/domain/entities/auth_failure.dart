import 'package:movie/core/error/failure.dart';

/// Why an authentication action failed.
///
/// A code (not only a message) so the UI can react to specific cases (for
/// example, stay silent when the user cancels Google Sign-In) and so the
/// messages can be translated in the Arabic localization phase.
enum AuthErrorCode {
  emailAlreadyInUse,
  invalidEmail,
  weakPassword,
  invalidCredentials,
  userDisabled,
  tooManyRequests,
  network,
  operationNotAllowed,
  accountExistsWithDifferentCredential,
  sessionExpired,
  googleCancelled,
  googleConfiguration,
  googleUnavailable,
  googleTokenMissing,
  profileSetupFailed,
  unavailable,
  unknown,
}

/// A [Failure] from the auth feature. Its [message] is always safe to show
/// to users: raw Firebase messages are never passed through.
class AuthFailure extends Failure {
  const AuthFailure(this.code, super.message, {super.cause});

  final AuthErrorCode code;

  /// The user closed the Google account picker: not an error to display.
  bool get isCancellation => code == AuthErrorCode.googleCancelled;
}
