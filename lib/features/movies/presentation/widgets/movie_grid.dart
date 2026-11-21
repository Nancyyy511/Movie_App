import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/widgets/movie_card.dart';

/// A grid of [MovieCard]s used by Search, Browse, Profile and "Similar".
///
/// - [crossAxisCount] is 2 (Search/Browse/Similar) or 3 (Profile).
/// - Card width comes from the screen width, and height from the 2:3
///   ratio, so the grid looks the same on any phone size.
/// - Set [shrinkWrap] when the grid sits inside another scroll view
///   (Movie Details); it then stops scrolling by itself.
class MovieGrid extends StatelessWidget {
  const MovieGrid({
    super.key,
    required this.movies,
    this.crossAxisCount = 2,
    this.shrinkWrap = false,
    this.padding = const EdgeInsets.all(AppDimens.screenPadding),
  });

  final List<Movie> movies;
  final int crossAxisCount;
  final bool shrinkWrap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isThreeCols = crossAxisCount == 3;
    return GridView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: padding,
      // Scrolling the results hides the keyboard (nice on Search).
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: movies.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: AppDimens.posterAspectRatio,
        crossAxisSpacing: isThreeCols ? 16 : 20,
        mainAxisSpacing: isThreeCols ? 16 : 8,
      ),
      itemBuilder: (context, index) => MovieCard(movie: movies[index]),
    );
  }
}
