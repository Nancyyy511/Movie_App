import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// Loads everything the Home tab shows: the carousel + the genre rows.
///
/// Each of them is an independent paginated feed: loading or failing one
/// never changes the others.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit({
    required this._getMovies,
    required this._getMoviesByGenre,
    this.featuredPageSize,
    this.sectionPageSize,
  }) : super(const HomeLoading());

  final GetMoviesUseCase _getMovies;
  final GetMoviesByGenreUseCase _getMoviesByGenre;

  /// Movies requested per page for the carousel / for each genre row. When
  /// given, a shorter page ends that feed (see [PagedMovies.firstPage]).
  /// `null`: only an empty page ends it. AppRouter passes the real sizes.
  final int? featuredPageSize;
  final int? sectionPageSize;

  /// Genres that get their own row on Home (a Home UI choice, so it lives
  /// in this feature, not in the movies domain).
  static const List<String> sectionGenres = ['Action', 'Sci-Fi', 'Animation'];

  /// Increased only by [load], which resets ALL feeds at once. A request
  /// remembers the value it started with; if it changed when the answer
  /// arrives, the feed it belongs to no longer exists, so the answer is
  /// ignored. Load-more requests never change it, so one feed's request
  /// can never invalidate another feed's request.
  int _generation = 0;

  /// Loads page 1 of every feed AT THE SAME TIME (featured + each row in
  /// [sectionGenres]), so Home waits for the slowest request instead of the
  /// sum of all of them. Also used by "Try Again".
  ///
  /// All or nothing: [HomeLoaded] is emitted only when EVERY request
  /// succeeded. The first failure shows the Home error right away
  /// (`eagerError`); the other requests' results and errors are dropped.
  Future<void> load() async {
    final generation = ++_generation;
    emit(const HomeLoading());
    try {
      final pages = await Future.wait<List<Movie>>([
        _getMovies(),
        for (final genre in sectionGenres) _getMoviesByGenre(genre),
      ], eagerError: true);
      if (isClosed || generation != _generation) return; // outdated load
      // pages[0] = featured, pages[i + 1] = sectionGenres[i].
      final sections = [
        for (var i = 0; i < sectionGenres.length; i++)
          HomeSection(
            genre: sectionGenres[i],
            feed: PagedMovies.firstPage(
              pages[i + 1],
              pageSize: sectionPageSize,
            ),
          ),
      ];
      emit(
        HomeLoaded(
          featuredFeed: PagedMovies.firstPage(
            pages[0],
            pageSize: featuredPageSize,
          ),
          // Hide empty rows instead of showing a blank strip.
          sections: sections.where((s) => s.movies.isNotEmpty).toList(),
        ),
      );
    } on Failure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(HomeError(failure.message));
    }
  }

  // ---- Featured carousel -------------------------------------------------

  /// Loads the next page of the carousel (when it nears its last card).
  Future<void> loadMoreFeatured() => _loadMore(null);

  /// Retries the carousel page whose load-more failed (same page number).
  Future<void> retryLoadMoreFeatured() => _retryLoadMore(null);

  // ---- Genre rows ----------------------------------------------------------

  /// Loads the next page of the [genre] row (when it is scrolled near its
  /// end). Does nothing for a genre that has no row.
  Future<void> loadMoreSection(String genre) => _loadMore(genre);

  /// Retries the [genre] row page whose load-more failed (same page).
  Future<void> retryLoadMoreSection(String genre) => _retryLoadMore(genre);

  // ---- Shared paging steps -------------------------------------------------
  // A feed is identified by its row's genre; `null` means the carousel.

  Future<void> _loadMore(String? genre) async {
    final current = state;
    if (current is! HomeLoaded) return;
    final feed = _feedOf(current, genre);
    if (feed == null || !feed.canLoadMore) return;
    await _loadNextPage(genre, feed);
  }

  Future<void> _retryLoadMore(String? genre) async {
    final current = state;
    if (current is! HomeLoaded) return;
    final feed = _feedOf(current, genre);
    if (feed == null ||
        feed.loadMoreError == null ||
        feed.isLoadingMore ||
        !feed.hasMore) {
      return;
    }
    await _loadNextPage(genre, feed);
  }

  Future<void> _loadNextPage(String? genre, PagedMovies feed) async {
    final generation = _generation;
    // Emitted BEFORE the request: a second call sees isLoadingMore = true.
    final loading = feed.startLoadingMore();
    _updateFeed(genre, (_) => loading);
    try {
      final page = await (genre == null
          ? _getMovies(page: loading.nextPage)
          : _getMoviesByGenre(genre, page: loading.nextPage));
      if (isClosed || generation != _generation) return; // Home was reloaded
      _updateFeed(genre, (latest) => latest.appendPage(page));
    } on Failure catch (failure) {
      if (isClosed || generation != _generation) return;
      _updateFeed(genre, (latest) => latest.failLoadMore(failure.message));
    }
  }

  static PagedMovies? _feedOf(HomeLoaded state, String? genre) =>
      genre == null ? state.featuredFeed : state.section(genre)?.feed;

  /// Replaces ONE feed in the LATEST state; the other feeds are kept as they
  /// are now (they may have changed while this request was running).
  void _updateFeed(String? genre, PagedMovies Function(PagedMovies) change) {
    final current = state;
    if (current is! HomeLoaded) return;
    final feed = _feedOf(current, genre);
    if (feed == null) return;
    emit(
      genre == null
          ? current.copyWith(featuredFeed: change(feed))
          : current.copyWith(
              sections: [
                for (final section in current.sections)
                  section.genre == genre
                      ? section.withFeed(change(section.feed))
                      : section,
              ],
            ),
    );
  }
}
