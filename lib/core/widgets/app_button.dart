import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/theme/app_text_styles.dart';

/// The 56px rounded button used on every screen.
///
/// Variants from Figma:
/// - gold filled (default)            `AppButton(text: 'Login', ...)`
/// - red filled                       `backgroundColor: AppColors.red, textColor: AppColors.white`
/// - gold outlined ("Back")           `AppButton.outlined(text: 'Back', ...)`
/// - with an icon (Google)            `icon: Image.asset(...)`
///
/// [isLoading] shows a spinner instead of the label (same size and colours)
/// and ignores taps, so a request can't be sent twice.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.backgroundColor = AppColors.primary,
    this.textColor = AppColors.background,
    this.borderColor,
    this.icon,
    this.height = AppDimens.buttonHeight,
    this.textStyle,
    this.isLoading = false,
  });

  /// Transparent button with a gold border and gold text.
  const AppButton.outlined({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.height = AppDimens.buttonHeight,
    this.textStyle,
    this.isLoading = false,
  }) : backgroundColor = Colors.transparent,
       textColor = AppColors.primary,
       borderColor = AppColors.primary;

  final String text;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final Widget? icon;
  final double height;
  final TextStyle? textStyle;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(
        // While loading: a no-op (not null) keeps the enabled colours; a
        // null onPressed would grey the button out.
        onPressed: isLoading ? () {} : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: textColor,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radius),
            side: borderColor == null
                ? BorderSide.none
                : BorderSide(color: borderColor!, width: 2),
          ),
        ),
        child: isLoading
            ? SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: textColor,
                  semanticsLabel: 'Loading',
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[icon!, const SizedBox(width: 10)],
                  Flexible(
                    child: Text(
                      text,
                      overflow: TextOverflow.ellipsis,
                      style: (textStyle ?? AppTextStyles.button).copyWith(
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
