import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// Every text style of the design in one place.
///
/// The Figma font could not be confirmed (it looks like Roboto/Inter), so we
/// use Flutter's default font (Roboto on Android). To switch fonts later, add
/// the font files to pubspec.yaml and set [fontFamily] - nothing else changes.
class AppTextStyles {
  AppTextStyles._();

  static const String? fontFamily = null; // null = platform default (Roboto)

  static const TextStyle onboardingHeadline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 36,
    fontWeight: FontWeight.w500,
    color: AppColors.white,
  );

  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: AppColors.white,
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.background,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.white,
  );

  static const TextStyle description = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w400,
    color: Color(0xB3FFFFFF), // white ~70%
  );

  static const TextStyle small = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.white,
  );

  static const TextStyle hint = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: AppColors.hint,
  );

  static const TextStyle link = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
  );
}
