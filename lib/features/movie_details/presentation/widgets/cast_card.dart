import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/movies/domain/entities/cast.dart';
import 'package:movie/core/widgets/app_image.dart';

/// One actor row in Movie Details (Figma: 398x92 with a 70x70 photo).
class CastCard extends StatelessWidget {
  const CastCard({super.key, required this.cast});

  final Cast cast;

  @override
  Widget build(BuildContext context) {
    const labelStyle = TextStyle(color: AppColors.white, fontSize: 18);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radius),
      ),
      child: Row(
        children: [
          AppImage(
            cast.imageUrl,
            width: 70,
            height: 70,
            borderRadius: BorderRadius.circular(10),
            fallbackIcon: Icons.person,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Name : ${cast.name}',
                  style: labelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  'Character : ${cast.character}',
                  style: labelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
