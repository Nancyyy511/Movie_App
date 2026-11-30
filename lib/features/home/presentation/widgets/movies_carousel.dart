import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/widgets/movie_card.dart';

/// Home poster carousel: big center card (234x351 in Figma) and smaller
/// side cards (184x277) peeking in from both sides.
///
/// Same technique as the Register avatar carousel: a [PageView] with a
/// `viewportFraction`, plus a scale based on distance from the center page.
class MoviesCarousel extends StatefulWidget {
  const MoviesCarousel({
    super.key,
    required this.movies,
    required this.onPageChanged,
    this.initialIndex = 0,
    this.onNearEnd,
  });

  final List<Movie> movies;
  final ValueChanged<int> onPageChanged;

  /// Start on this page (1 = a card is visible on BOTH sides, like Figma).
  final int initialIndex;

  /// Called when the user reaches one of the last [nearEndDistance] cards,
  /// to prefetch the next page before the end (optional).
  final VoidCallback? onNearEnd;

  static const int nearEndDistance = 3;

  @override
  State<MoviesCarousel> createState() => _MoviesCarouselState();
}

class _MoviesCarouselState extends State<MoviesCarousel> {
  static const double _sideScale =
      AppDimens.cardCarouselSide / AppDimens.cardCarouselCenter;

  late final _controller = PageController(
    viewportFraction: 0.58,
    initialPage: widget.initialIndex,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Scale the Figma size (234 of 430) to the real screen width.
        final cardWidth =
            constraints.maxWidth *
            AppDimens.cardCarouselCenter /
            AppDimens.designWidth;
        final cardHeight = cardWidth / AppDimens.posterAspectRatio;

        return SizedBox(
          height: cardHeight,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.movies.length,
            onPageChanged: (index) {
              widget.onPageChanged(index);
              if (index >=
                  widget.movies.length - MoviesCarousel.nearEndDistance) {
                widget.onNearEnd?.call();
              }
            },
            itemBuilder: (context, index) {
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final page =
                      _controller.hasClients &&
                          _controller.position.haveDimensions
                      ? _controller.page ?? widget.initialIndex.toDouble()
                      : widget.initialIndex.toDouble();
                  final distance = (page - index).abs().clamp(0.0, 1.0);
                  final scale = 1 - (1 - _sideScale) * distance;
                  return Transform.scale(scale: scale, child: child);
                },
                child: Center(
                  child: MovieCard(
                    movie: widget.movies[index],
                    width: cardWidth,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
