import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/theme/app_text_styles.dart';

/// Section header: title on the left and an optional gold "See More →".
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.onSeeMore,
    this.fontSize = 20,
  });

  final String title;
  final VoidCallback? onSeeMore;

  /// 20 on Home sections, 24 on Movie Details sections.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.title.copyWith(fontSize: fontSize),
          ),
        ),
        if (onSeeMore != null)
          InkWell(
            onTap: onSeeMore,
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Text(
                    'See More',
                    style: TextStyle(color: AppColors.primary, fontSize: 16),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward, color: AppColors.primary, size: 18),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
