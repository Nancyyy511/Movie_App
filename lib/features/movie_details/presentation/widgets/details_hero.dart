import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/theme/app_text_styles.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/core/widgets/app_image.dart';

/// Top part of Movie Details (645px of 932 in Figma): poster with gradient,
/// back + bookmark buttons, center play button, title and year.
class DetailsHero extends StatelessWidget {
  const DetailsHero({
    super.key,
    required this.movie,
    required this.isBookmarked,
    required this.onBookmark,
    required this.onPlay,
  });

  final Movie movie;
  final bool isBookmarked;
  final VoidCallback onBookmark;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final height =
        MediaQuery.sizeOf(context).height * 645 / AppDimens.designHeight;

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppImage(movie.posterUrl, alignment: Alignment.topCenter),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.55, 1.0],
                colors: [
                  AppColors.background.withValues(alpha: 0.2),
                  AppColors.background.withValues(alpha: 0.6),
                  AppColors.background,
                ],
              ),
            ),
          ),
          // Back + bookmark.
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(
                        Icons.arrow_back_ios_new,
                        color: AppColors.white,
                      ),
                    ),
                    IconButton(
                      tooltip: isBookmarked
                          ? 'Remove from watch list'
                          : 'Add to watch list',
                      onPressed: onBookmark,
                      icon: Icon(
                        isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                        color: isBookmarked
                            ? AppColors.primary
                            : AppColors.white,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Play button in the middle.
          Center(child: _PlayButton(onTap: onPlay)),
          // Title + year at the bottom.
          Positioned(
            left: AppDimens.screenPadding,
            right: AppDimens.screenPadding,
            bottom: 8,
            child: Column(
              children: [
                Text(
                  movie.title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title,
                ),
                const SizedBox(height: 12),
                Text(
                  '${movie.year}',
                  style: AppTextStyles.title.copyWith(
                    color: AppColors.hint,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Play',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 97,
          height: 97,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.white.withValues(alpha: 0.9),
          ),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
            ),
            child: Icon(
              Icons.play_arrow_rounded,
              color: AppColors.white,
              size: 52,
            ),
          ),
        ),
      ),
    );
  }
}
