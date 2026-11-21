import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';

/// Holds the user's profile for the whole app.
///
/// Provided ABOVE MaterialApp because several routes use it:
/// Register (saves it), Profile tab (shows it), Update Profile (edits it).
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({required this._getProfile, required this._updateProfile})
    : super(const ProfileLoading());

  final GetProfileUseCase _getProfile;
  final UpdateProfileUseCase _updateProfile;

  /// The profile if it is loaded, otherwise null.
  UserProfile? get profile => switch (state) {
    ProfileLoaded(:final profile) => profile,
    _ => null,
  };

  Future<void> load() async {
    emit(const ProfileLoading());
    try {
      emit(ProfileLoaded(await _getProfile()));
    } on Failure catch (failure) {
      emit(ProfileError(failure.message));
    }
  }

  /// Saves [newProfile]. Returns null on success, or an error message the
  /// screen can show (the current profile stays on screen).
  Future<String?> updateProfile(UserProfile newProfile) async {
    try {
      emit(ProfileLoaded(await _updateProfile(newProfile)));
      return null;
    } on Failure catch (failure) {
      return failure.message;
    }
  }
}
