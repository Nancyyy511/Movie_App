import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/widgets/app_image.dart';

/// Stack of wide screenshots (398x~166 in Figma, radius 16).
class ScreenshotsSection extends StatelessWidget {
  const ScreenshotsSection({super.key, required this.screenshots});

  final List<String> screenshots;

  // The sample data reuses poster art, so each image is cropped from a
  // different part to look like different scenes. Real API screenshots
  // will simply be centered.
  static const _alignments = [
    Alignment.center,
    Alignment.topCenter,
    Alignment.bottomCenter,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < screenshots.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 398 / 166,
            child: AppImage(
              screenshots[i],
              alignment: _alignments[i % _alignments.length],
              borderRadius: BorderRadius.circular(AppDimens.radius),
            ),
          ),
        ],
      ],
    );
  }
}
