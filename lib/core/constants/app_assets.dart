/// Every local image path in one place.
///
/// Why? If a designer sends the real Figma export later, you replace the file
/// (or change one string here) instead of hunting through all screens.
///
/// Replacement notes (Figma export was not available):
/// - avatars: DiceBear "adventurer" illustrations (api.dicebear.com)
/// - popcorn / lock: OpenMoji emoji (CC BY-SA 4.0, openmoji.org)
/// - flags: flagcdn.com
/// - app logo and "Route" branding are drawn in Flutter (see AppLogo widget)
class AppAssets {
  AppAssets._();

  static const String _images = 'assets/images';

  static const String emptyPopcorn = '$_images/empty_popcorn.png';
  static const String forgotPassword = '$_images/forgot_password.png';
  static const String googleLogo = '$_images/google_logo.png';

  static const String flagUs = '$_images/flags/us.png';
  static const String flagEg = '$_images/flags/eg.png';

  /// The 9 selectable avatars (Register carousel + Update Profile sheet).
  static const List<String> avatars = [
    '$_images/avatars/avatar_1.png',
    '$_images/avatars/avatar_2.png',
    '$_images/avatars/avatar_3.png',
    '$_images/avatars/avatar_4.png',
    '$_images/avatars/avatar_5.png',
    '$_images/avatars/avatar_6.png',
    '$_images/avatars/avatar_7.png',
    '$_images/avatars/avatar_8.png',
    '$_images/avatars/avatar_9.png',
  ];
}
