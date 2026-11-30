import 'package:movie/core/error/failure.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';

/// Trims text fields and applies [ProfileRules]; throws a [Failure] if the
/// profile is invalid.
UserProfile _cleanAndValidate(UserProfile profile) {
  final cleaned = profile.copyWith(
    name: profile.name.trim(),
    email: profile.email.trim(),
    phone: profile.phone.trim(),
  );
  final problem = ProfileRules.validate(cleaned);
  if (problem != null) throw Failure(problem);
  return cleaned;
}

/// Loads the profile of a user, or null if it has none yet.
class GetProfileUseCase {
  const GetProfileUseCase(this._repository);

  final ProfileRepository _repository;

  Future<UserProfile?> call(String uid) => _repository.getProfile(uid);
}

/// Creates a NEW user's profile (Register). An existing profile is never
/// overwritten; the stored one is returned instead.
class CreateProfileUseCase {
  const CreateProfileUseCase(this._repository);

  final ProfileRepository _repository;

  Future<UserProfile> call(UserProfile profile) =>
      _repository.createProfileIfAbsent(_cleanAndValidate(profile));
}

/// Returns the user's profile, creating a default one ONLY when the user
/// has none (first Google sign-in, an account whose profile was never
/// saved, a session restored at app start).
///
/// An existing profile is returned as is: data the user customized is never
/// replaced by Google/Auth data on login.
class EnsureProfileUseCase {
  const EnsureProfileUseCase(this._repository);

  final ProfileRepository _repository;

  Future<UserProfile> call({
    required String uid,
    String? email,
    String? displayName,
  }) async {
    final existing = await _repository.getProfile(uid);
    if (existing != null) return existing;
    return _repository.createProfileIfAbsent(
      _cleanAndValidate(
        UserProfile(
          uid: uid,
          name: defaultName(displayName: displayName, email: email),
          email: email ?? '',
          phone: '', // optional; Google does not provide one
          avatarIndex: ProfileRules.defaultAvatarIndex,
        ),
      ),
    );
  }

  /// The account's display name, else the part of the email before "@",
  /// else a generic name (a profile always needs a non-empty name).
  static String defaultName({String? displayName, String? email}) {
    final name = displayName?.trim() ?? '';
    if (name.isNotEmpty) {
      return name.length > ProfileRules.maxNameLength
          ? name.substring(0, ProfileRules.maxNameLength)
          : name;
    }
    final local = (email ?? '').split('@').first.trim();
    return local.isNotEmpty ? local : 'Movie Fan';
  }
}

/// Saves profile changes (Update Profile).
///
/// Rules: text is trimmed; the avatar must be one of the local avatars.
class UpdateProfileUseCase {
  const UpdateProfileUseCase(this._repository);

  final ProfileRepository _repository;

  Future<UserProfile> call(UserProfile profile) async {
    final cleaned = _cleanAndValidate(profile);
    await _repository.updateProfile(cleaned);
    return cleaned;
  }
}
