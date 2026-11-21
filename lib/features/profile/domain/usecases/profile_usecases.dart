import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';

/// Loads the current profile.
class GetProfileUseCase {
  const GetProfileUseCase(this._repository);

  final ProfileRepository _repository;

  Future<UserProfile> call() => _repository.getProfile();
}

/// Saves profile changes (Register, Update Profile).
///
/// Business rule: names and phone numbers are stored trimmed.
class UpdateProfileUseCase {
  const UpdateProfileUseCase(this._repository);

  final ProfileRepository _repository;

  Future<UserProfile> call(UserProfile profile) async {
    final cleaned = profile.copyWith(
      name: profile.name.trim(),
      email: profile.email.trim(),
      phone: profile.phone.trim(),
    );
    await _repository.saveProfile(cleaned);
    return cleaned;
  }
}
