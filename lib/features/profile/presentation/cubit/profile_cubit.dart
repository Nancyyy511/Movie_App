import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';

/// Holds the SIGNED-IN user's profile for the whole app.
///
/// Provided above MaterialApp because several routes use it. How it gets
/// its profile:
/// - after Login / Register / Google sign-in: the screen passes the profile
///   the sign-in returned ([setProfile]);
/// - when a saved session is restored at app start: [restore];
/// - on logout: [clear].
///
/// [ProfileInitial] means nobody is signed in; [ProfileLoading] is shown
/// only while a profile is actually being loaded.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({required this._ensureProfile, required this._updateProfile})
    : super(const ProfileInitial());

  final EnsureProfileUseCase _ensureProfile;
  final UpdateProfileUseCase _updateProfile;

  /// The account being restored, remembered for "Try Again" ([load]).
  ({String uid, String? email, String? displayName})? _identity;

  /// The profile if it is loaded, otherwise null.
  UserProfile? get profile => switch (state) {
    ProfileLoaded(:final profile) => profile,
    _ => null,
  };

  /// Loads the profile of a restored session (creates a default one if the
  /// account has none; an existing profile is never changed).
  Future<void> restore({
    required String uid,
    String? email,
    String? displayName,
  }) {
    _identity = (uid: uid, email: email, displayName: displayName);
    return load();
  }

  /// Loads (again) the profile of the current account; used by "Try Again".
  Future<void> load() async {
    final identity = _identity;
    if (identity == null) {
      emit(const ProfileError('You are not signed in.'));
      return;
    }
    emit(const ProfileLoading());
    try {
      final loaded = await _ensureProfile(
        uid: identity.uid,
        email: identity.email,
        displayName: identity.displayName,
      );
      // Ignore the answer if the user signed out or switched meanwhile.
      if (isClosed || _identity?.uid != identity.uid) return;
      emit(ProfileLoaded(loaded));
    } on Failure catch (failure) {
      if (isClosed || _identity?.uid != identity.uid) return;
      emit(ProfileError(failure.message));
    }
  }

  /// Uses a profile that a sign-in flow already loaded or created.
  void setProfile(UserProfile profile) {
    _identity = (uid: profile.uid, email: profile.email, displayName: null);
    emit(ProfileLoaded(profile));
  }

  /// Forgets the profile (logout).
  void clear() {
    _identity = null;
    emit(const ProfileInitial());
  }

  /// Saves [newProfile]. Returns null on success, or an error message the
  /// screen can show (the current profile stays on screen).
  Future<String?> updateProfile(UserProfile newProfile) async {
    try {
      final saved = await _updateProfile(newProfile);
      if (!isClosed) emit(ProfileLoaded(saved));
      return null;
    } on Failure catch (failure) {
      return failure.message;
    }
  }
}
