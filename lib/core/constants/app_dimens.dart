/// Shared sizes and spacing from the Figma frames (design size 430 x 932).
///
/// Keep "magic numbers" here instead of scattering them through the screens.
class AppDimens {
  AppDimens._();

  // Figma reference frame
  static const double designWidth = 430;
  static const double designHeight = 932;

  // Spacing
  static const double screenPadding = 16;
  static const double fieldGap = 24;
  static const double listGap = 16;

  // Components
  static const double buttonHeight = 56;
  static const double fieldHeight = 56;
  static const double appBarHeight = 64;
  static const double radius = 16;
  static const double sheetRadius = 40;
  static const double bottomNavHeight = 61;

  /// Movie posters are roughly 2:3 (width:height).
  static const double posterAspectRatio = 2 / 3;

  // Movie card widths from Figma (heights follow the 2:3 ratio).
  static const double cardCarouselCenter = 234; // 234 x 351
  static const double cardCarouselSide = 184; // 184 x 277
  static const double cardHorizontalList = 146; // 146 x 220
  static const double cardGrid2 = 189; // 189 x 279
  static const double cardGrid3 = 122; // 122 x 180
}
