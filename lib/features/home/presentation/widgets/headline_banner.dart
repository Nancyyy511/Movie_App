import 'package:flutter/material.dart';
import 'package:movie/core/constants/app_assets.dart';

/// Big faded headline image on Home ("Available Now" / "Watch Now").
class HeadlineBanner extends StatelessWidget {
  const HeadlineBanner.available({super.key})
    : asset = AppAssets.availableNow,
      label = 'Available Now';
  const HeadlineBanner.watch({super.key})
    : asset = AppAssets.watchNow,
      label = 'Watch Now';

  final String asset;

  /// The text shown in the image, read aloud by screen readers.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Image.asset(
        asset,
        height: 56,
        fit: BoxFit.contain,
        semanticLabel: label,
      ),
    );
  }
}
