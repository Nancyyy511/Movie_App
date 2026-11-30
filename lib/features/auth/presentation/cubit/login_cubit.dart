import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/usecases/auth_usecases.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// Which Login-screen action is running.
enum LoginMethod { email, google }

/// States of [LoginCubit].
sealed class LoginState {
  const LoginState();
}

class LoginInitial extends LoginState {
  const LoginInitial();
}

class LoginLoading extends LoginState {
  const LoginLoading(this.method);

  /// Tells the screen which button shows the spinner.
  final LoginMethod method;
}

class LoginSuccess extends LoginState {
  const LoginSuccess(this.profile);

  final UserProfile profile;
}

class LoginFailure extends LoginState {
  const LoginFailure(this.message);

  final String message;
}

/// Email/password login and Google sign-in on the Login screen.
///
/// Only one sign-in runs at a time: calls made while one is loading are
/// ignored (no duplicate requests from double taps).
class LoginCubit extends Cubit<LoginState> {
  LoginCubit({required this._login, required this._googleSignIn})
    : super(const LoginInitial());

  final LoginUseCase _login;
  final GoogleSignInUseCase _googleSignIn;

  bool get isLoading => state is LoginLoading;

  Future<void> loginWithEmail({
    required String email,
    required String password,
  }) => _run(LoginMethod.email, () => _login(email: email, password: password));

  Future<void> loginWithGoogle() =>
      _run(LoginMethod.google, () => _googleSignIn());

  Future<void> _run(
    LoginMethod method,
    Future<UserProfile> Function() signIn,
  ) async {
    if (isLoading) return;
    emit(LoginLoading(method));
    try {
      final profile = await signIn();
      if (!isClosed) emit(LoginSuccess(profile));
    } on AuthFailure catch (failure) {
      if (isClosed) return;
      // Closing the Google account picker is not an error.
      emit(
        failure.isCancellation
            ? const LoginInitial()
            : LoginFailure(failure.message),
      );
    } on Failure catch (failure) {
      if (!isClosed) emit(LoginFailure(failure.message));
    }
  }
}
