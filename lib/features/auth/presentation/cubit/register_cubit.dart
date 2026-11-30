import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/auth/domain/usecases/auth_usecases.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// States of [RegisterCubit].
sealed class RegisterState {
  const RegisterState();
}

class RegisterInitial extends RegisterState {
  const RegisterInitial();
}

class RegisterLoading extends RegisterState {
  const RegisterLoading();
}

class RegisterSuccess extends RegisterState {
  const RegisterSuccess(this.profile);

  final UserProfile profile;
}

class RegisterFailure extends RegisterState {
  const RegisterFailure(this.message);

  final String message;
}

/// Creates the account + profile from the Register form.
///
/// Form validation (including Confirm Password) happens in the screen's
/// Form before this is called; Confirm Password never reaches this layer.
class RegisterCubit extends Cubit<RegisterState> {
  RegisterCubit({required this._register}) : super(const RegisterInitial());

  final RegisterUseCase _register;

  bool get isLoading => state is RegisterLoading;

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required int avatarIndex,
  }) async {
    if (isLoading) return; // no duplicate accounts from double taps
    emit(const RegisterLoading());
    try {
      final profile = await _register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        avatarIndex: avatarIndex,
      );
      if (!isClosed) emit(RegisterSuccess(profile));
    } on Failure catch (failure) {
      if (!isClosed) emit(RegisterFailure(failure.message));
    }
  }
}
