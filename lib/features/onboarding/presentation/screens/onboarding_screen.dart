import 'package:flutter/material.dart';

import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/onboarding/presentation/onboarding_data.dart';
import 'package:movie/features/onboarding/presentation/onboarding_image_preloader.dart';
import 'package:movie/features/onboarding/presentation/widgets/onboarding_intro_page.dart';
import 'package:movie/features/onboarding/presentation/widgets/onboarding_page.dart';

/// All 6 onboarding pages live in ONE [PageView].
///
/// Buttons per page (from Figma):
///   page 1: Explore Now
///   page 2: Next
///   pages 3-5: Next + Back
///   page 6: Finish + Back  -> goes to Login
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.preloader});

  /// Splash preloaded the images with it; Onboarding releases them from the
  /// image cache when it closes (it is not shown again in this run).
  final OnboardingPreloader? preloader;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();

  // Always dispose controllers to free memory when the screen closes.
  @override
  void dispose() {
    _controller.dispose();
    widget.preloader?.release();
    super.dispose();
  }

  void _next() => _controller.nextPage(
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeInOut,
  );

  void _back() => _controller.previousPage(
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeInOut,
  );

  void _finish() => Navigator.pushReplacementNamed(context, AppRoutes.login);

  @override
  Widget build(BuildContext context) {
    final pages = OnboardingData.pages;

    return Scaffold(
      body: PageView.builder(
        controller: _controller,
        itemCount: pages.length + 1, // +1 for the intro page
        itemBuilder: (context, index) {
          if (index == 0) return OnboardingIntroPage(onExplore: _next);

          final isLast = index == pages.length;
          return OnboardingPage(
            item: pages[index - 1],
            primaryText: isLast ? 'Finish' : 'Next',
            onPrimary: isLast ? _finish : _next,
            // The first poster page (index 1) has no Back button in Figma.
            onBack: index == 1 ? null : _back,
          );
        },
      ),
    );
  }
}
