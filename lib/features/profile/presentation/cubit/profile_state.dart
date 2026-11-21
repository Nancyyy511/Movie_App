import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// States of [ProfileCubit].
///
/// `sealed` lets Dart check that a `switch` handles every state.
sealed class ProfileState {
  const ProfileState();
}

class ProfileLoading extends ProfileState {
  const ProfileLoading();
}

class ProfileLoaded extends ProfileState {
  const ProfileLoaded(this.profile);

  final UserProfile profile;
}

class ProfileError extends ProfileState {
  const ProfileError(this.message);

  final String message;
}
