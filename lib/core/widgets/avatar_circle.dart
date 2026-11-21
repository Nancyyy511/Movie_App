import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// A round avatar image of any [size] (Register carousel, Profile header,
/// Update Profile). Generic, so it lives in core.
class AvatarCircle extends StatelessWidget {
  const AvatarCircle({super.key, required this.imagePath, required this.size});

  final String imagePath;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(imagePath, fit: BoxFit.cover),
    );
  }
}
