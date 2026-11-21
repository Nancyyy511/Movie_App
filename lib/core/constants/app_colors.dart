import 'package:flutter/material.dart';

/// All colors used in the app live here.
///
/// NOTE: these values are *estimates* taken from Figma screenshots (the Figma
/// API was not available). If you confirm the exact values in Figma Dev Mode,
/// change them here and the whole app updates automatically.
class AppColors {
  AppColors._(); // private constructor: this class is only a namespace.

  static const Color background = Color(0xFF121312);
  static const Color primary = Color(0xFFF6BD00); // gold
  static const Color surface = Color(0xFF282A28); // fields, nav bar, cards
  static const Color red = Color(0xFFE82626);
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color hint = Color(0xFFADADAD);

  /// Rating badge background: the scaffold color at ~70% opacity.
  static const Color badgeBackground = Color(0xB3121312);

  /// Slightly lighter surface used behind the profile header.
  static const Color profileHeader = Color(0xFF212121);
}
