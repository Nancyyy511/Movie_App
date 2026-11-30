/// Every local image path in one place.
///
/// Keep image paths here so fixed design assets can be replaced without
/// changing the widgets that use them.
///
/// Image sources:
/// - App logo, Route logo, headline images ("Available Now", "Watch Now"),
///   empty popcorn and forgot-password illustrations: exported from the
///   course Figma design.
/// - Avatars: generated with DiceBear (dicebear.com) using the "Adventurer"
///   style by Lisa Wischofsky
///   (https://www.figma.com/community/file/1184595184137881796),
///   licensed under CC BY 4.0
///   (https://creativecommons.org/licenses/by/4.0/).
///   The creator does not endorse this project.
/// - Flags: flagcdn.com.
/// - Google "G" logo: Google brand asset, used for Sign in with Google.
class AppAssets {
  AppAssets._();

  static const String _images = 'assets/images';

  static const String emptyPopcorn = '$_images/empty_popcorn.png';
  static const String forgotPassword = '$_images/forgot_password.png';
  static const String googleLogo = '$_images/google_logo.png';
  static const String routeLogo = '$_images/route_logo.png';
  static const String availableNow = '$_images/available_now.png';
  static const String watchNow = '$_images/watch_now.png';
  static const String logo = 'assets/images/movie_app_logo.png';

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
