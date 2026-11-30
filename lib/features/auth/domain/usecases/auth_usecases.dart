import 'package:movie/core/error/failure.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/domain/repositories/auth_repository.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';

/// Creates an email/password account and its Firestore profile.
///
/// Rules:
/// - The profile is validated BEFORE the account is created, so an invalid
///   avatar never leaves an account behind.
/// - Confirm Password is a UI check only: it never reaches this layer.
/// - If the profile cannot be saved, the new account is deleted again so
///   the user can simply retry (otherwise every retry would fail with
///   "email already in use"). If even that deletion fails, the next login
///   creates a default profile (see [LoginUseCase]).
class RegisterUseCase {
  const RegisterUseCase(this._auth, this._createProfile);

  final AuthRepository _auth;
  final CreateProfileUseCase _createProfile;

  Future<UserProfile> call({
    required String name,
    required String email,
    required String password,
    required String phone,
    required int avatarIndex,
  }) async {
    final problem = ProfileRules.validate(
      UserProfile(
        uid: 'pending',
        name: name,
        email: email,
        phone: phone,
        avatarIndex: avatarIndex,
      ),
    );
    if (problem != null) {
      throw AuthFailure(AuthErrorCode.profileSetupFailed, problem);
    }

    final user = await _auth.register(
      name: name.trim(),
      email: email.trim(),
      password: password,
    );
    try {
      return await _createProfile(
        UserProfile(
          uid: user.uid,
          name: name,
          email: user.email ?? email,
          phone: phone,
          avatarIndex: avatarIndex,
        ),
      );
    } on Failure catch (failure) {
      try {
        await _auth.deleteCurrentUser();
      } on Failure {
        // Best effort; see the class comment.
      }
      throw AuthFailure(
        AuthErrorCode.profileSetupFailed,
        'Could not finish creating your account. Please try again.',
        cause: failure,
      );
    }
  }
}

/// Signs in with email/password and returns the user's profile.
///
/// The existing profile is loaded, never overwritten. A missing profile (an
/// account created before its profile was saved) is created with defaults.
/// If the profile cannot be loaded, the user is signed out again so the app
/// never stays signed in without a profile.
class LoginUseCase {
  const LoginUseCase(this._auth, this._ensureProfile);

  final AuthRepository _auth;
  final EnsureProfileUseCase _ensureProfile;

  Future<UserProfile> call({
    required String email,
    required String password,
  }) async {
    final user = await _auth.login(email: email.trim(), password: password);
    return _profileOrSignOut(_auth, _ensureProfile, user);
  }
}

/// Signs in with Google, for new AND existing users.
///
/// - New user: Firebase creates the account; a profile is created from the
///   Google name and email, with no phone and the default avatar.
/// - Existing user: the stored profile is returned unchanged (Google data
///   never overwrites what the user customized).
///
/// The profile is created when it is MISSING, not only when Firebase says
/// "new user", so an account whose first profile write failed is repaired.
/// Documents are keyed by UID, so a duplicate profile is impossible.
class GoogleSignInUseCase {
  const GoogleSignInUseCase(this._auth, this._ensureProfile);

  final AuthRepository _auth;
  final EnsureProfileUseCase _ensureProfile;

  Future<UserProfile> call() async {
    final result = await _auth.signInWithGoogle();
    return _profileOrSignOut(_auth, _ensureProfile, result.user);
  }
}

Future<UserProfile> _profileOrSignOut(
  AuthRepository auth,
  EnsureProfileUseCase ensureProfile,
  AuthUser user,
) async {
  try {
    return await ensureProfile(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
  } on Failure catch (failure) {
    try {
      await auth.logout();
    } on Failure {
      // Best effort: the profile error is the one to report.
    }
    // Failure messages are user-facing by convention (e.g. "No internet").
    throw AuthFailure(
      AuthErrorCode.profileSetupFailed,
      failure.message,
      cause: failure,
    );
  }
}

/// Sends a password reset email.
class ForgotPasswordUseCase {
  const ForgotPasswordUseCase(this._auth);

  final AuthRepository _auth;

  Future<void> call(String email) => _auth.sendPasswordResetEmail(email.trim());
}

class LogoutUseCase {
  const LogoutUseCase(this._auth);

  final AuthRepository _auth;

  Future<void> call() => _auth.logout();
}

class GetCurrentUserUseCase {
  const GetCurrentUserUseCase(this._auth);

  final AuthRepository _auth;

  AuthUser? call() => _auth.currentUser;
}

/// Sign-in / sign-out events, including the session restored at app start.
class WatchAuthStateUseCase {
  const WatchAuthStateUseCase(this._auth);

  final AuthRepository _auth;

  Stream<AuthUser?> call() => _auth.authStateChanges();
}
