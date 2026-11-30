/// The signed-in account, as the app needs it.
///
/// Domain entity: plain Dart. The data layer converts Firebase's `User`
/// into this, so nothing above the data layer depends on Firebase.
class AuthUser {
  const AuthUser({required this.uid, this.email, this.displayName});

  /// Firebase Auth UID. Also the ID of the user's Firestore profile.
  final String uid;

  /// May be null for some providers; email/password and Google always
  /// provide one.
  final String? email;

  final String? displayName;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.email == email &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(uid, email, displayName);
}
