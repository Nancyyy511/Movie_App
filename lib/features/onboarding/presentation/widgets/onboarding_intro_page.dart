import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/theme/app_text_styles.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/app_image.dart';
import 'package:movie/features/onboarding/presentation/onboarding_data.dart';

/// Onboarding page 1: a tilted collage of posters fading into black,
/// headline, subtitle and the "Explore Now" button.
class OnboardingIntroPage extends StatelessWidget {
  const OnboardingIntroPage({super.key, required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: _PosterCollage()),
        // Gradient: transparent at the top, solid background at the bottom.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 0.7],
                colors: [
                  AppColors.background.withValues(alpha: 0.1),
                  AppColors.background.withValues(alpha: 0.75),
                  AppColors.background,
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // FittedBox shrinks the 36px headline on narrow phones.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    OnboardingData.intro.title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.onboardingHeadline,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  OnboardingData.intro.description,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.description,
                ),
                const SizedBox(height: 24),
                AppButton(text: 'Explore Now', onPressed: onExplore),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Rows of posters, rotated a little, overflowing the screen edges.
class _PosterCollage extends StatelessWidget {
  const _PosterCollage();

  @override
  Widget build(BuildContext context) {
    final posters = OnboardingData.collagePosters;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 5 posters of width/3.6 (+10px gaps) fit inside the 1.6x box.
        final posterWidth = constraints.maxWidth / 3.6;
        final posterHeight = posterWidth * 1.5;
        const rows = 5;
        const perRow = 5;

        return ClipRect(
          child: OverflowBox(
            maxWidth: constraints.maxWidth * 1.6,
            maxHeight: constraints.maxHeight * 1.4,
            child: Transform.rotate(
              angle: -0.18, // ~10 degrees
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var r = 0; r < rows; r++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var c = 0; c < perRow; c++)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: AppImage(
                                posters[(r * perRow + c) % posters.length],
                                width: posterWidth,
                                height: posterHeight,
                                borderRadius: BorderRadius.circular(12),
                                // Preloaded by Splash: no spinner overlay.
                                showLoadingIndicator: false,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
