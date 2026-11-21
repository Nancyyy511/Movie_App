import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/core/widgets/app_image.dart';
import 'package:movie/features/movies/presentation/widgets/rating_badge.dart';

/// The poster card used everywhere (Home carousel, lists, grids, Similar).
///
/// Sizing: in Figma the same card appears at 5 sizes (234, 184, 146, 189,
/// 122 px wide) but always ~2:3. So instead of 5 widgets we have ONE widget:
/// - pass [width] for fixed-width places (horizontal lists), or
/// - pass nothing and it fills its parent (grids decide the size).
/// The height always comes from [AspectRatio], so the poster never stretches.
///
/// By default tapping opens Movie Details; pass [onTap] to override.
class MovieCard extends StatelessWidget {
  const MovieCard({
    super.key,
    required this.movie,
    this.width,
    this.onTap,
    this.showRating = true,
  });

  final Movie movie;
  final double? width;
  final VoidCallback? onTap;
  final bool showRating;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Actual width on screen, used to scale the radius and badge so that
        // small cards (3-column grid) don't get a huge badge.
        final cardWidth = width ?? constraints.maxWidth;
        final scale = (cardWidth / AppDimens.cardGrid2).clamp(0.6, 1.0);
        final radius = BorderRadius.circular(AppDimens.radius * scale);

        final handleTap =
            onTap ??
            () => Navigator.pushNamed(
              context,
              AppRoutes.movieDetails,
              arguments: movie,
            );

        // One clear label for screen readers instead of reading every child.
        return Semantics(
          button: true,
          label: '${movie.title}, rating ${movie.rating.toStringAsFixed(1)}',
          onTap: handleTap,
          excludeSemantics: true,
          child: SizedBox(
            width: width,
            child: AspectRatio(
              aspectRatio: AppDimens.posterAspectRatio,
              child: Material(
                color: Colors.transparent,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: handleTap,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppImage(movie.posterUrl),
                      if (showRating)
                        Positioned(
                          top: 10 * scale,
                          left: 10 * scale,
                          child: RatingBadge(
                            rating: movie.rating,
                            scale: scale,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
