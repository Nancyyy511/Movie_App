import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/movies/domain/entities/movie_genres.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// Owns the selected genre and its paginated movies.
///
/// Provided by MainLayout, so Home's "See More" can call [selectGenre]
/// and then switch to the Browse tab.
class BrowseCubit extends Cubit<BrowseState> {
  BrowseCubit({required this._getMoviesByGenre, this.pageSize})
    : super(
        BrowseState(
          genres: MovieGenres.all,
          selectedGenre: MovieGenres.all.first, // "Action", first tab in Figma
        ),
      );

  final GetMoviesByGenreUseCase _getMoviesByGenre;

  /// Movies requested per page. When given, a shorter page ends the feed
  /// (see [PagedMovies.firstPage]); `null`: only an empty page ends it.
  /// AppRouter passes the real size.
  final int? pageSize;

  /// Increased on every reset (genre change / reload). A request remembers
  /// the value it started with; if it changed when the answer arrives, the
  /// answer belongs to an older feed and is ignored. Safer than comparing
  /// genre names: Action -> Comedy -> Action would accept an old Action page.
  int _generation = 0;

  /// Loads the genre that is currently selected (first load / Try Again).
  Future<void> load() => selectGenre(state.selectedGenre);

  /// Selects [genre] and loads its page 1 (pagination starts over).
  Future<void> selectGenre(String genre) async {
    final generation = ++_generation;
    emit(
      state.copyWith(
        selectedGenre: genre,
        status: BrowseStatus.loading,
        feed: const PagedMovies.empty(),
      ),
    );
    try {
      final movies = await _getMoviesByGenre(genre);
      if (isClosed || generation != _generation) return; // outdated answer
      emit(
        state.copyWith(
          status: BrowseStatus.loaded,
          feed: PagedMovies.firstPage(movies, pageSize: pageSize),
        ),
      );
    } on Failure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: BrowseStatus.failure,
          errorMessage: failure.message,
        ),
      );
    }
  }

  /// Loads the next page (called when the grid is scrolled near its end).
  /// Does nothing while a page is loading, at the end, before page 1 is
  /// loaded, or after a failed load-more (that needs [retryLoadMore]).
  Future<void> loadMore() async {
    if (state.status != BrowseStatus.loaded || !state.feed.canLoadMore) return;
    await _loadNextPage();
  }

  /// Retries the page whose load-more failed (the same page number).
  Future<void> retryLoadMore() async {
    final feed = state.feed;
    if (state.status != BrowseStatus.loaded ||
        feed.loadMoreError == null ||
        feed.isLoadingMore ||
        !feed.hasMore) {
      return;
    }
    await _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    final generation = _generation;
    final genre = state.selectedGenre;
    // Emitted BEFORE the request: a second call sees isLoadingMore = true.
    final loading = state.feed.startLoadingMore();
    emit(state.copyWith(feed: loading));
    try {
      final page = await _getMoviesByGenre(genre, page: loading.nextPage);
      if (isClosed || generation != _generation) return; // other genre now
      emit(state.copyWith(feed: state.feed.appendPage(page)));
    } on Failure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(state.copyWith(feed: state.feed.failLoadMore(failure.message)));
    }
  }
}
