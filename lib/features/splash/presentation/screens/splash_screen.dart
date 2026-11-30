import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:movie/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/auth_state.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/app_logo.dart';

/// Logo in the center, "Route" branding + supervisor caption at the bottom.
/// After 2 seconds it replaces itself with Home (saved session) or
/// Onboarding (so "back" can't return to the splash).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _continue();
  }

  /// After the 2-second splash, goes to Home if a session was saved
  /// (Firebase keeps it across restarts), otherwise to the usual logged-out
  /// flow (Onboarding).
  Future<void> _continue() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    final authCubit = context.read<AuthCubit>();
    // Usually already known by now; otherwise wait for Firebase's answer.
    final session = authCubit.state is AuthInitial
        ? await authCubit.stream.firstWhere((s) => s is! AuthInitial)
        : authCubit.state;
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
            const _RouteBranding(),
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

/// "Route" text logo (the Figma "routegold" image, recreated as text).
class _RouteBranding extends StatelessWidget {
  const _RouteBranding();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Route',
      style: TextStyle(
        color: AppColors.primary,
        fontSize: 40,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        letterSpacing: 1.5,
      ),
    );
  }
}
