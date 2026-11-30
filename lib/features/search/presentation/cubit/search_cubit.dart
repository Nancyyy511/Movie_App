import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/usecases/search_movies_usecase.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';

/// Searches movies as the user types, page by page.
///
/// The Search feature has no data/domain layer of its own: it reuses the
/// movies feature's [SearchMoviesUseCase].
///
/// Entry points:
/// - [queryChanged]: every keystroke; waits [debounce] before searching.
/// - [submit]: the keyboard "Search" button; searches at once.
/// - [search]: searches at once (also used by [retry]).
class SearchCubit extends Cubit<SearchState> {
  SearchCubit({
    required this._searchMovies,
    this.debounce = defaultDebounce,
    this.pageSize,
  }) : super(const SearchInitial());

  final SearchMoviesUseCase _searchMovies;

  /// Movies requested per page. When given, a shorter page ends the
  /// results (no extra empty page-2 request for a short result list; see
  /// [PagedMovies.firstPage]). `null`: only an empty page ends them.
  /// AppRouter passes the real size.
  final int? pageSize;

  /// How long typing must pause before [queryChanged] searches. One request
  /// per pause instead of one per keystroke (YTS search is not prefix
  /// based, so half-typed words often give misleading results).
  final Duration debounce;

  static const Duration defaultDebounce = Duration(milliseconds: 400);

  /// The pending search of [queryChanged], if any.
  Timer? _debounceTimer;

  /// The latest query (used by "Try Again" and by load-more).
  String _latestQuery = '';

  /// Increased on every new [search] call, even for the SAME text. A
  /// request remembers the value it started with; if it changed when the
  /// answer arrives, the answer is outdated and ignored. (Comparing query
  /// strings is not enough: "matrix" typed again must cancel the older
  /// "matrix" request.)
  int _generation = 0;

  /// The text field changed (each keystroke).
  ///
  /// - Blank text: back to [SearchInitial] AT ONCE (nothing to wait for);
  ///   a pending search is cancelled and a running one is ignored.
  /// - Same trimmed text as the latest search (e.g. a space typed or
  ///   removed): nothing happens, unless that search failed (then it is
  ///   searched again, like a retry).
  /// - Otherwise: searches after [debounce]; each new keystroke restarts
  ///   the wait. The current results stay on screen while waiting.
  void queryChanged(String query) {
    _debounceTimer?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      search(query);
      return;
    }
    final unchanged = trimmed == _latestQuery.trim();
    if (unchanged && state is! SearchError && state is! SearchInitial) return;
    _debounceTimer = Timer(debounce, () => search(query));
  }

  /// The keyboard "Search" button: searches [query] at once (no debounce).
  Future<void> submit(String query) {
    _debounceTimer?.cancel();
    return search(query);
  }

  /// Re-runs the latest query from page 1 (used by "Try Again").
  Future<void> retry() => search(_latestQuery);

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }

  /// Starts a new search: pagination starts over at page 1.
  Future<void> search(String query) async {
    final generation = ++_generation;
    _latestQuery = query;
    if (query.trim().isEmpty) {
      emit(const SearchInitial()); // no request for a blank query
      return;
    }
    emit(const SearchLoading());
    try {
      final results = await _searchMovies(query);
      if (isClosed || generation != _generation) return; // outdated answer
      emit(
        results.isEmpty
            ? const SearchEmpty()
            : SearchLoaded(PagedMovies.firstPage(results, pageSize: pageSize)),
      );
    } on Failure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(SearchError(failure.message));
    }
  }

  /// Loads the next page of the current results (called when the grid is
  /// scrolled near its end). Does nothing unless results are shown and
  /// [PagedMovies.canLoadMore] is true (not loading, not at the end, no
  /// failed load-more waiting for [retryLoadMore]).
  Future<void> loadMore() async {
    final current = state;
    if (current is! SearchLoaded || !current.feed.canLoadMore) return;
    await _loadNextPage(current.feed);
  }

  /// Retries the page whose load-more failed (the same page number).
  Future<void> retryLoadMore() async {
    final current = state;
    if (current is! SearchLoaded) return;
    final feed = current.feed;
    if (feed.loadMoreError == null || feed.isLoadingMore || !feed.hasMore) {
      return;
    }
    await _loadNextPage(feed);
  }

  Future<void> _loadNextPage(PagedMovies feed) async {
    final generation = _generation;
    final query = _latestQuery;
    // Emitted BEFORE the request: a second call sees isLoadingMore = true.
    final loading = feed.startLoadingMore();
    emit(SearchLoaded(loading));
    try {
      final page = await _searchMovies(query, page: loading.nextPage);
      if (isClosed || generation != _generation) return; // newer search now
      final latest = state;
      if (latest is! SearchLoaded) return;
      emit(SearchLoaded(latest.feed.appendPage(page)));
    } on Failure catch (failure) {
      if (isClosed || generation != _generation) return;
      final latest = state;
      if (latest is! SearchLoaded) return;
      emit(SearchLoaded(latest.feed.failLoadMore(failure.message)));
    }
  }
}
