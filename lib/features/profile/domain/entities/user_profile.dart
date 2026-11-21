/// The user's profile shown on Profile / Update Profile.
///
/// Domain entity: plain Dart, no Flutter, no JSON.
class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    required this.phone,
    required this.avatarIndex,
  });

  final String name;
  final String email;
  final String phone;

  /// Index into `AppAssets.avatars`.
  final int avatarIndex;

  /// Returns a copy with some fields changed (the original stays untouched).
  UserProfile copyWith({
    String? name,
    String? email,
    String? phone,
    int? avatarIndex,
  }) {
    return UserProfile(
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarIndex: avatarIndex ?? this.avatarIndex,
    );
  }
}
