import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/usecases/auth_usecases.dart';

/// States of [ForgotPasswordCubit].
sealed class ForgotPasswordState {
  const ForgotPasswordState();
}

class ForgotPasswordInitial extends ForgotPasswordState {
  const ForgotPasswordInitial();
}

class ForgotPasswordLoading extends ForgotPasswordState {
  const ForgotPasswordLoading();
}

class ForgotPasswordSuccess extends ForgotPasswordState {
  const ForgotPasswordSuccess(this.message);

  final String message;
}

class ForgotPasswordFailure extends ForgotPasswordState {
  const ForgotPasswordFailure(this.message);

  final String message;
}

/// Sends the password reset email from the Forget Password screen.
class ForgotPasswordCubit extends Cubit<ForgotPasswordState> {
  ForgotPasswordCubit({required this._forgotPassword})
    : super(const ForgotPasswordInitial());

  final ForgotPasswordUseCase _forgotPassword;

  /// Shown on success. Generic on purpose: it never reveals whether an
  /// account exists for the email (Firebase's email enumeration protection
  /// does not reveal it either).
  static const String successMessage =
      'If an account exists for this email, a password reset link has been '
      'sent. Check your inbox.';

  bool get isLoading => state is ForgotPasswordLoading;

  Future<void> sendResetEmail(String email) async {
    if (isLoading) return;
    emit(const ForgotPasswordLoading());
    try {
      await _forgotPassword(email);
      if (!isClosed) emit(const ForgotPasswordSuccess(successMessage));
    } on AuthFailure catch (failure) {
      if (isClosed) return;
      // Even with protection off, never confirm that an email is unknown.
      emit(
        failure.code == AuthErrorCode.invalidCredentials
            ? const ForgotPasswordSuccess(successMessage)
            : ForgotPasswordFailure(failure.message),
      );
    } on Failure catch (failure) {
      if (!isClosed) emit(ForgotPasswordFailure(failure.message));
    }
  }
}
