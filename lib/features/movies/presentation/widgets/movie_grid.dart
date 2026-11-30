import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/load_more_scroll_listener.dart';
import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';
import 'package:movie/features/movies/presentation/widgets/movie_card.dart';

/// A grid of [MovieCard]s used by Search, Browse, Profile and "Similar".
///
/// - [crossAxisCount] is 2 (Search/Browse/Similar) or 3 (Profile).
/// - Card width comes from the screen width, and height from the 2:3
///   ratio, so the grid looks the same on any phone size.
/// - Set [shrinkWrap] when the grid sits inside another scroll view
///   (Movie Details); it then stops scrolling by itself.
/// - Set [pagination] (Browse, Search) to load the next page when the
///   grid is scrolled near its end, with a loading / retry footer. Without
///   it (Profile, Similar) the grid is a plain [GridView], as before.
class MovieGrid extends StatelessWidget {
  const MovieGrid({
    super.key,
    required this.movies,
    this.crossAxisCount = 2,
    this.shrinkWrap = false,
    this.padding = const EdgeInsets.all(AppDimens.screenPadding),
    this.pagination,
  }) : assert(
         !(shrinkWrap && pagination != null),
         'A shrink-wrapped grid does not scroll by itself, so it cannot '
         'paginate',
       );

  final List<Movie> movies;
  final int crossAxisCount;
  final bool shrinkWrap;
  final EdgeInsetsGeometry padding;
  final PaginationConfig? pagination;

  SliverGridDelegate get _gridDelegate {
    final isThreeCols = crossAxisCount == 3;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      childAspectRatio: AppDimens.posterAspectRatio,
      crossAxisSpacing: isThreeCols ? 16 : 20,
      mainAxisSpacing: isThreeCols ? 16 : 8,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pagination = this.pagination;
    if (pagination == null) {
      return GridView.builder(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: padding,
        // Scrolling the results hides the keyboard (nice on Search).
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: movies.length,
        gridDelegate: _gridDelegate,
        itemBuilder: (context, index) => MovieCard(movie: movies[index]),
      );
    }

    // Paginated: the same grid as slivers, followed by the footer. The
    // bottom padding goes AFTER the footer so it is not hidden behind the
    // floating nav bar.
    final insets = padding.resolve(Directionality.of(context));
    return LoadMoreScrollListener(
      canLoadMore: pagination.canLoadMore,
      onLoadMore: pagination.onLoadMore,
      itemCount: movies.length,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: insets.copyWith(bottom: 0),
            sliver: SliverGrid(
              gridDelegate: _gridDelegate,
              delegate: SliverChildBuilderDelegate(
                (context, index) => MovieCard(movie: movies[index]),
                childCount: movies.length,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: LoadMoreFooter(
              isLoading: pagination.isLoadingMore,
              hasError: pagination.hasError,
              onRetry: pagination.onRetry,
            ),
          ),
          SliverPadding(padding: EdgeInsets.only(bottom: insets.bottom)),
        ],
      ),
    );
  }
}
