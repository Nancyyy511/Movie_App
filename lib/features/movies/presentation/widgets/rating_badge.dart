import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// Small "7.7 ★" pill shown at the top-left of every movie card (58x28).
///
/// [scale] lets the badge shrink on small cards (3-column grid).
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.rating, this.scale = 1});

  final double rating;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * scale, vertical: 4 * scale),
      decoration: BoxDecoration(
        color: AppColors.badgeBackground,
        borderRadius: BorderRadius.circular(10 * scale),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            rating.toStringAsFixed(1),
            style: TextStyle(
              color: AppColors.white,
              fontSize: 16 * scale,
              fontWeight: FontWeight.w400,
            ),
          ),
          SizedBox(width: 4 * scale),
          Icon(Icons.star_rounded, color: AppColors.primary, size: 18 * scale),
        ],
      ),
    );
  }
}
