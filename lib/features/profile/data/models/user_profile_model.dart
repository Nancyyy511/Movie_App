import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// Converts a [UserProfile] to and from a Firestore document map.
///
/// Firestore document `users/{uid}`:
/// ```json
/// { "uid": "...", "name": "...", "email": "...", "phoneNumber": null,
///   "avatarIndex": 0, "createdAt": <server timestamp>,
///   "updatedAt": <server timestamp> }
/// ```
/// The timestamps are written by the data source with server timestamps;
/// the app does not need to read them.
class UserProfileModel {
  UserProfileModel._();

  static const String uidField = 'uid';
  static const String nameField = 'name';
  static const String emailField = 'email';
  static const String phoneField = 'phoneNumber';
  static const String avatarField = 'avatarIndex';
  static const String createdAtField = 'createdAt';
  static const String updatedAtField = 'updatedAt';

  /// Reads a document defensively: missing or wrongly typed fields get safe
  /// values instead of crashing the app (e.g. an out-of-range avatar index
  /// falls back to the default avatar).
  static UserProfile fromMap(String uid, Map<String, dynamic> map) {
    final avatar = map[avatarField];
    final avatarIndex = avatar is num ? avatar.toInt() : -1;
    final phone = map[phoneField];
    return UserProfile(
      uid: uid,
      name: map[nameField] is String ? map[nameField] as String : '',
      email: map[emailField] is String ? map[emailField] as String : '',
      phone: phone is String ? phone : '',
      avatarIndex: ProfileRules.isValidAvatarIndex(avatarIndex)
          ? avatarIndex
          : ProfileRules.defaultAvatarIndex,
    );
  }

  /// Every profile field, for creating a document. No phone is stored as
  /// `null`, not as an empty string.
  static Map<String, dynamic> toCreateMap(UserProfile profile) => {
    uidField: profile.uid,
    nameField: profile.name,
    emailField: profile.email,
    phoneField: profile.hasPhone ? profile.phone : null,
    avatarField: profile.avatarIndex,
  };

  /// Only the fields a user may edit. `uid`, `email` and `createdAt` are
  /// never sent on update (the security rules also reject changing them).
  static Map<String, dynamic> toUpdateMap(UserProfile profile) => {
    nameField: profile.name,
    phoneField: profile.hasPhone ? profile.phone : null,
    avatarField: profile.avatarIndex,
  };
}
