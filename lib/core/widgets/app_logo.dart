import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// The gold "play" logo, drawn in code because the Figma export was not
/// available. To use the real logo later, replace the [CustomPaint] with
/// `Image.asset(AppAssets.logo)` - every screen uses this widget, so that is
/// a one-line change.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Movies logo',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _PlayLogoPainter()),
      ),
    );
  }
}

class _PlayLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Rounded play triangle.
    Path triangle(double inset) {
      final left = w * 0.18 + inset;
      final top = h * 0.10 + inset * 1.2;
      final bottom = h * 0.90 - inset * 1.2;
      final right = w * 0.92 - inset * 1.6;
      return Path()
        ..moveTo(left, top + h * 0.08)
        ..quadraticBezierTo(left, top, left + w * 0.07, top + h * 0.04)
        ..lineTo(right - w * 0.04, h / 2 - h * 0.04)
        ..quadraticBezierTo(right, h / 2, right - w * 0.04, h / 2 + h * 0.04)
        ..lineTo(left + w * 0.07, bottom - h * 0.04)
        ..quadraticBezierTo(left, bottom, left, bottom - h * 0.08)
        ..close();
    }

    final outer = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(w, h),
        const [Color(0xFFFFD54F), AppColors.primary, Color(0xFFC79100)],
        const [0, 0.5, 1],
      );
    canvas.drawPath(triangle(0), outer);

    // Inner dark triangle gives the "outlined" look of the logo.
    canvas.drawPath(triangle(w * 0.12), Paint()..color = AppColors.background);

    // Small gold dot in the middle (film reel hint).
    canvas.drawCircle(Offset(w * 0.45, h / 2), w * 0.07, outer);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
