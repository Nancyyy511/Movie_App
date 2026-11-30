import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/theme/app_text_styles.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/app_image.dart';
import 'package:movie/features/onboarding/presentation/onboarding_data.dart';

/// Onboarding pages 2-6: full-bleed poster, a gradient that fades into the
/// background, and a rounded bottom sheet with title, text and buttons.
///
/// [onBack] is null on the first of these pages, so "Back" is hidden there.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({
    super.key,
    required this.item,
    required this.primaryText,
    required this.onPrimary,
    this.onBack,
  });

  final OnboardingItem item;
  final String primaryText;
  final VoidCallback onPrimary;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Stack(
      children: [
        // 1) Poster covering the top ~75% of the screen.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: screenHeight * 0.75,
          child: AppImage(
            item.imageUrl,
            alignment: Alignment.topCenter,
            // Preloaded by Splash: no spinner over the design.
            showLoadingIndicator: false,
          ),
        ),
        // 2) Gradient that fades the poster into the background color.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 0.75],
                colors: [
                  Colors.transparent,
                  AppColors.background.withValues(alpha: 0.4),
                  AppColors.background,
                ],
              ),
            ),
          ),
        ),
        // 3) Rounded bottom sheet.
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            // Never taller than 70% of the screen.
            constraints: BoxConstraints(maxHeight: screenHeight * 0.7),
            decoration: const BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppDimens.sheetRadius),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Only the text scrolls (on tiny phones); the buttons
                    // below always stay visible.
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Text(
                              item.title,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.title,
                            ),
                            if (item.description != null) ...[
                              const SizedBox(height: 24),
                              Text(
                                item.description!,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.description,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    AppButton(text: primaryText, onPressed: onPrimary),
                    if (onBack != null) ...[
                      const SizedBox(height: 16),
                      AppButton.outlined(text: 'Back', onPressed: onBack),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
