import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/domain/usecases/auth_usecases.dart';
import 'package:movie/features/auth/presentation/cubit/auth_state.dart';

/// The app-wide session: who is signed in, if anyone.
///
/// It only MIRRORS Firebase's auth state stream (Firebase keeps the session
/// across restarts); sign-in actions live in the Login/Register cubits.
/// The app layer reacts to its states (restore the profile, clear data and
/// return to Login on logout).
class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required WatchAuthStateUseCase watchAuthState,
    required this._logout,
  }) : super(const AuthInitial()) {
    _subscription = watchAuthState().listen(_onUserChanged);
  }

  final LogoutUseCase _logout;
  late final StreamSubscription<AuthUser?> _subscription;

  AuthUser? get user => switch (state) {
    AuthAuthenticated(:final user) => user,
    _ => null,
  };

  void _onUserChanged(AuthUser? user) {
    final previous = state;
    if (user == null) {
      emit(AuthUnauthenticated(signedOut: previous is AuthAuthenticated));
    } else {
      emit(AuthAuthenticated(user, restored: previous is AuthInitial));
    }
  }

  /// Signs out (Firebase + Google). The resulting [AuthUnauthenticated]
  /// arrives through the auth stream. Returns an error message, or null.
  Future<String?> logout() async {
    try {
      await _logout();
      return null;
    } on Failure catch (failure) {
      return failure.message;
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
