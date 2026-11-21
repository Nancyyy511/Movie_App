import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/theme/app_text_styles.dart';

/// Centered popcorn illustration used when Search / Profile lists are empty.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.image = AppAssets.emptyPopcorn,
    this.message,
    this.imageSize = 124,
  });

  final String image;
  final String? message;
  final double imageSize;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(image, width: imageSize, height: imageSize),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppTextStyles.small.copyWith(color: Colors.white54),
            ),
          ],
        ],
      ),
    );
  }
}
