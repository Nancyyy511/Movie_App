/// The user's profile shown on Profile / Update Profile.
///
/// Stored in Firestore at `users/{uid}`. Domain entity: plain Dart, no
/// Flutter, no Firebase, no JSON (see `UserProfileModel` for that).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.avatarIndex,
  });

  /// Firebase Auth UID (also the Firestore document ID).
  final String uid;

  final String name;
  final String email;

  /// Unverified profile data. An empty string means "not provided"
  /// (Google users may have none); it is stored as `null` in Firestore.
  final String phone;

  /// Index into `AppAssets.avatars` (see [ProfileRules.avatarCount]).
  final int avatarIndex;

  bool get hasPhone => phone.trim().isNotEmpty;

  /// Returns a copy with some fields changed (the original stays untouched).
  /// The [uid] never changes.
  UserProfile copyWith({
    String? name,
    String? email,
    String? phone,
    int? avatarIndex,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarIndex: avatarIndex ?? this.avatarIndex,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.uid == uid &&
      other.name == name &&
      other.email == email &&
      other.phone == phone &&
      other.avatarIndex == avatarIndex;

  @override
  int get hashCode => Object.hash(uid, name, email, phone, avatarIndex);
}

/// Business rules for a profile, shared by Register, Google sign-in and
/// Update Profile (and mirrored by `firestore.rules`).
class ProfileRules {
  ProfileRules._();

  /// Number of local avatar images (`AppAssets.avatars`); a test keeps the
  /// two in sync.
  static const int avatarCount = 9;

  /// Avatar given to users who never picked one (new Google users).
  static const int defaultAvatarIndex = 0;

  static const int maxNameLength = 100;
  static const int maxPhoneLength = 20;

  static bool isValidAvatarIndex(int index) =>
      index >= 0 && index < avatarCount;

  /// Returns a user-facing problem with [profile], or null if it is valid.
  static String? validate(UserProfile profile) {
    final name = profile.name.trim();
    if (name.isEmpty) return 'Name is required.';
    if (name.length > maxNameLength) return 'Name is too long.';
    if (profile.phone.trim().length > maxPhoneLength) {
      return 'Phone number is too long.';
    }
    if (!isValidAvatarIndex(profile.avatarIndex)) {
      return 'Please choose one of the available avatars.';
    }
    return null;
  }
}
