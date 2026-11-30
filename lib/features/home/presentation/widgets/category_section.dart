import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/load_more_scroll_listener.dart';
import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';
import 'package:movie/features/movies/presentation/widgets/movie_card.dart';
import 'package:movie/core/widgets/section_title.dart';

/// "Action        See More →" + a horizontal list of posters (146x220).
///
/// With [pagination], the row loads its next page when scrolled near its
/// end (less than one screen width left), with a loading / retry tile at
/// the end.
class CategorySection extends StatelessWidget {
  const CategorySection({
    super.key,
    required this.title,
    required this.movies,
    required this.onSeeMore,
    this.pagination,
  });

  final String title;
  final List<Movie> movies;
  final VoidCallback onSeeMore;
  final PaginationConfig? pagination;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth =
        (screenWidth * AppDimens.cardHorizontalList / AppDimens.designWidth)
            .clamp(110.0, 180.0);

    final pagination = this.pagination;
    final showFooter =
        pagination != null && (pagination.isLoadingMore || pagination.hasError);

    Widget list = ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
      itemCount: movies.length + (showFooter ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(width: AppDimens.listGap),
      itemBuilder: (context, index) {
        if (index == movies.length) {
          // Loading / retry tile after the last poster.
          return SizedBox(
            width: cardWidth,
            child: LoadMoreFooter(
              isLoading: pagination!.isLoadingMore,
              hasError: pagination.hasError,
              onRetry: pagination.onRetry,
              direction: Axis.horizontal,
            ),
          );
        }
        return MovieCard(movie: movies[index], width: cardWidth);
      },
    );
    if (pagination != null) {
      list = LoadMoreScrollListener(
        canLoadMore: pagination.canLoadMore,
        onLoadMore: pagination.onLoadMore,
        itemCount: movies.length,
        child: list,
      );
    }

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
        SizedBox(height: cardWidth / AppDimens.posterAspectRatio, child: list),
      ],
    );
  }
}
