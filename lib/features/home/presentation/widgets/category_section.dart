import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/widgets/movie_card.dart';
import 'package:movie/core/widgets/section_title.dart';

/// "Action        See More →" + a horizontal list of posters (146x220).
class CategorySection extends StatelessWidget {
  const CategorySection({
    super.key,
    required this.title,
    required this.movies,
    required this.onSeeMore,
  });

  final String title;
  final List<Movie> movies;
  final VoidCallback onSeeMore;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth =
        (screenWidth * AppDimens.cardHorizontalList / AppDimens.designWidth)
            .clamp(110.0, 180.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.screenPadding,
          ),
          child: SectionTitle(title: title, onSeeMore: onSeeMore),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: cardWidth / AppDimens.posterAspectRatio,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.screenPadding,
            ),
            itemCount: movies.length,
            separatorBuilder: (_, _) =>
                const SizedBox(width: AppDimens.listGap),
            itemBuilder: (context, index) =>
                MovieCard(movie: movies[index], width: cardWidth),
          ),
        ),
      ],
    );
  }
}
