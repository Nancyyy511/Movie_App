import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:movie/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/auth_state.dart';
import 'package:movie/features/onboarding/presentation/onboarding_image_preloader.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/app_logo.dart';

/// Logo in the center, "Route" branding + supervisor caption at the bottom.
/// Stays until the session is known and (for Onboarding) its images are
/// ready, at least [SplashScreen.minimumDisplay]; then replaces itself with
/// Home (saved session) or Onboarding (so "back" can't return to it).
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.preloader,
    this.minimumDisplay = defaultMinimumDisplay,
  });

  /// Prepares the onboarding images before Onboarding opens (only used when
  /// nobody is signed in). Null: go straight on (no images to prepare).
  final OnboardingPreloader? preloader;

  /// The splash is shown at least this long (the existing branding time).
  /// Preparation runs DURING it, so it only lasts longer when the images
  /// genuinely need more time (capped by the preloader's time limit).
  final Duration minimumDisplay;

  static const Duration defaultMinimumDisplay = Duration(seconds: 2);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _continue();
  }

  /// Goes to Home if a session was saved (Firebase keeps it across
  /// restarts). Otherwise prepares the onboarding images, then opens the
  /// usual logged-out flow (Onboarding) - never before they are ready or
  /// the preloader has given up (offline / time limit).
  Future<void> _continue() async {
    final minimum = Future<void>.delayed(widget.minimumDisplay);
    final authCubit = context.read<AuthCubit>();
    // Usually known almost at once; otherwise wait for Firebase's answer.
    final session = authCubit.state is AuthInitial
        ? await authCubit.stream.firstWhere((s) => s is! AuthInitial)
        : authCubit.state;
    if (!mounted) return;
    final preloader = widget.preloader;
    if (session is AuthAuthenticated || preloader == null) {
      // Signed in: Onboarding is skipped, so nothing is downloaded for it.
      await minimum;
    } else {
      // Both run at the same time: the splash lasts max(minimum, preload).
      await Future.wait([minimum, preloader.preload(context)]);
    }
    // The screen may be closed, or covered by another one, by now.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    Navigator.pushReplacementNamed(
      context,
      session is AuthAuthenticated
          ? AppRoutes.mainLayout
          : AppRoutes.onboarding,
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(child: AppLogo(size: width * 253 / 430)),
            ),
            Semantics(
              label: 'Route Training Center and Innovation Space',
              image: true,
              child: Image.asset(
                AppAssets.routeLogo,
                height: 48,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Supervised by Mohamed Nabil',
              style: TextStyle(color: AppColors.white, fontSize: 14),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
