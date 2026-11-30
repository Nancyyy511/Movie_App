import 'package:movie/features/movies/domain/entities/movie.dart';

/// One paginated list of movies (a "feed") and where its paging stands.
///
/// Used by every paginated list: Home featured, each Home genre row,
/// Browse and Search. Each feed has its own [PagedMovies].
///
/// Immutable: every change returns a NEW object, and [movies] is an
/// unmodifiable copy, so a state emitted by a Cubit can never change later.
///
/// Typical flow in a Cubit:
/// ```dart
/// var feed = PagedMovies.firstPage(await getPage(1));
/// // user scrolls near the end:
/// if (feed.canLoadMore) {
///   feed = feed.startLoadingMore();             // emit BEFORE awaiting
///   try {
///     feed = feed.appendPage(await getPage(feed.nextPage));
///   } on Failure catch (f) {
///     feed = feed.failLoadMore(f.message);      // movies kept
///   }
/// }
/// // "Retry" after a failure: startLoadingMore() again -> same nextPage.
/// ```
class PagedMovies {
  /// Nothing loaded yet: page 1 is next.
  const PagedMovies.empty()
    : movies = const [],
      nextPage = 1,
      hasMore = true,
      isLoadingMore = false,
      loadMoreError = null,
      pageSize = null;

  const PagedMovies._({
    required this.movies,
    required this.nextPage,
    required this.hasMore,
    required this.pageSize,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  /// A feed whose page 1 is [page]. Duplicate ids are removed (first
  /// occurrence kept). An empty page 1 means there is nothing more.
  ///
  /// [pageSize]: how many movies were REQUESTED per page. When given, a
  /// page with fewer movies is the last one (verified on YTS: only the
  /// last page is ever short), so no extra empty page is requested. When
  /// `null`, only an empty page ends the feed.
  factory PagedMovies.firstPage(List<Movie> page, {int? pageSize}) {
    assert(pageSize == null || pageSize > 0, 'pageSize must be positive');
    return PagedMovies._(
      movies: _withNewMovies(const [], page),
      nextPage: 2,
      hasMore: _hasMoreAfter(page, pageSize),
      pageSize: pageSize,
    );
  }

  /// Everything loaded so far, in order, each id once. Unmodifiable.
  final List<Movie> movies;

  /// The page to request next (1-based). Only a successful [appendPage]
  /// moves it forward, so a retry asks for the same page again.
  final int nextPage;

  /// `false` once the API returned an empty page (or, with [pageSize], a
  /// page shorter than [pageSize]).
  final bool hasMore;

  /// Movies requested per page, or `null` if unknown (see [firstPage]).
  final int? pageSize;

  /// A load-more request is running.
  final bool isLoadingMore;

  /// Message of the last failed load-more. [movies] are kept.
  final String? loadMoreError;

  /// Scrolling may start the next page: there is more, nothing is running,
  /// and the last attempt did not fail (after a failure only an explicit
  /// retry, i.e. [startLoadingMore], tries again).
  bool get canLoadMore => hasMore && !isLoadingMore && loadMoreError == null;

  /// Marks the request for [nextPage] as running and clears a previous
  /// error. Used for a normal load-more AND for a retry.
  PagedMovies startLoadingMore() {
    assert(hasMore, 'There are no more pages to load');
    assert(!isLoadingMore, 'A page is already loading');
    return PagedMovies._(
      movies: movies,
      nextPage: nextPage,
      hasMore: hasMore,
      pageSize: pageSize,
      isLoadingMore: true,
    );
  }

  /// Adds the movies of the page that was just loaded ([page] = the raw API
  /// page). Only new ids are added. [hasMore] depends on the RAW page
  /// length (before removing duplicates): a FULL page keeps paging even if
  /// all its movies were duplicates.
  PagedMovies appendPage(List<Movie> page) => PagedMovies._(
    movies: _withNewMovies(movies, page),
    nextPage: nextPage + 1,
    hasMore: _hasMoreAfter(page, pageSize),
    pageSize: pageSize,
  );

  /// The load-more failed: keep the movies and the page number, remember
  /// the message. [canLoadMore] stays false until a retry.
  PagedMovies failLoadMore(String message) => PagedMovies._(
    movies: movies,
    nextPage: nextPage,
    hasMore: hasMore,
    pageSize: pageSize,
    loadMoreError: message,
  );

  /// Whether another page may follow [page] (the RAW API page).
  static bool _hasMoreAfter(List<Movie> page, int? pageSize) =>
      page.isNotEmpty && (pageSize == null || page.length >= pageSize);

  /// [existing] followed by the movies of [page] whose id is not seen yet,
  /// as a new unmodifiable list. Neither input list is changed.
  static List<Movie> _withNewMovies(List<Movie> existing, List<Movie> page) {
    final seenIds = {for (final movie in existing) movie.id};
    return List.unmodifiable([
      ...existing,
      for (final movie in page)
        if (seenIds.add(movie.id)) movie,
    ]);
  }
}
