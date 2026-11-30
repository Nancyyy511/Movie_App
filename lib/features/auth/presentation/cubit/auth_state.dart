import 'package:movie/features/auth/domain/entities/auth_user.dart';

/// App-wide session state ([AuthCubit]).
sealed class AuthState {
  const AuthState();
}

/// App start: waiting for Firebase to say whether a session was saved.
class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user, {required this.restored});

  final AuthUser user;

  /// True when this is a session saved from a previous run (app restart),
  /// false after an explicit Login / Register / Google sign-in. A restored
  /// session must load its profile; explicit sign-ins already did.
  final bool restored;
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({required this.signedOut});

  /// True when a signed-in user just signed out (logout, account removed,
  /// session revoked), false when nobody was signed in to begin with.
  final bool signedOut;
}
