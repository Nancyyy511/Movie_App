import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/search_movies_usecase.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';

/// One searchMovies call that the TEST decides when (and how) to answer.
class _Request {
  _Request(this.query, this.page);

  final String query;
  final int page;
  final _completer = Completer<List<Movie>>();

  void answer(List<int> ids) => _completer.complete(_movies(ids));
  void fail() => _completer.completeError(Exception('network down'));

  @override
  String toString() => '$query/$page';
}

/// A fake data source: no network, every request stays open until the test
/// answers it, so slow and out-of-order answers are easy to test.
class _ControlledDataSource implements MovieDataSource {
  final requests = <_Request>[];

  _Request get last => requests.last;

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) {
    final request = _Request(query, page);
    requests.add(request);
    return request._completer.future;
  }

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<Movie> getMovieDetails(int movieId) => throw UnimplementedError();
  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit}) =>
      throw UnimplementedError();
}

Movie _movie(int id) => Movie(
  id: id,
  title: 'Movie $id',
  year: 2020,
  posterUrl: '',
  rating: 7,
  runtimeMinutes: 100,
  likes: 0,
  genres: const ['Action'],
  summary: '',
);

List<Movie> _movies(List<int> ids) => [for (final id in ids) _movie(id)];

void main() {
  late _ControlledDataSource source;
  late SearchCubit cubit;

  setUp(() {
    source = _ControlledDataSource();
    // Real use case + repository: a failing request becomes a Failure.
    cubit = SearchCubit(
      searchMovies: SearchMoviesUseCase(MovieRepositoryImpl(source)),
    );
  });

  tearDown(() => cubit.close());

  SearchLoaded loaded() => cubit.state as SearchLoaded;
  List<int> ids() => [for (final m in loaded().results) m.id];
  List<String> requested() => [for (final r in source.requests) '$r'];

  /// Searches [query] and answers its page 1 with [pageIds].
  Future<void> searchWith(String query, List<int> pageIds) async {
    final done = cubit.search(query);
    source.last.answer(pageIds);
    await done;
  }

  /// Calls loadMore and answers the request with [pageIds].
  Future<void> loadMoreWith(List<int> pageIds) async {
    final done = cubit.loadMore();
    source.last.answer(pageIds);
    await done;
  }

  group('first page', () {
    test('starts in SearchInitial', () {
      expect(cubit.state, isA<SearchInitial>());
    });

    test('loading -> loaded with page 1', () async {
      final done = cubit.search('matrix');

      expect(cubit.state, isA<SearchLoading>());
      expect(requested(), ['matrix/1']);

      source.last.answer([1, 2, 3]);
      await done;

      expect(ids(), [1, 2, 3]);
      expect(loaded().feed.nextPage, 2);
      expect(loaded().feed.hasMore, isTrue);
      expect(loaded().results, same(loaded().feed.movies));
    });

    test('the query is trimmed before the request', () async {
      await searchWith('  matrix  ', [1]);
      expect(requested(), ['matrix/1']);
    });

    test('no results -> SearchEmpty', () async {
      await searchWith('zzqqxx', []);
      expect(cubit.state, isA<SearchEmpty>());
    });

    test(
      'page 1 failure -> SearchError; retry() searches page 1 again',
      () async {
        final failed = cubit.search('matrix');
        source.last.fail();
        await failed;
        expect(cubit.state, isA<SearchError>());
        expect((cubit.state as SearchError).message, isNotEmpty);

        final retry = cubit.retry();
        source.last.answer([1]);
        await retry;

        expect(requested(), ['matrix/1', 'matrix/1']);
        expect(ids(), [1]);
      },
    );

    for (final blank in ['', ' ', '   \t ']) {
      test('blank query "$blank" -> SearchInitial, no request', () async {
        await cubit.search(blank);

        expect(cubit.state, isA<SearchInitial>());
        expect(source.requests, isEmpty);
      });
    }

    test(
      'clearing the field while a search is pending drops its answer',
      () async {
        final done = cubit.search('matrix');
        await cubit.search('   ');

        source.last.answer([1, 2]);
        await done;

        expect(cubit.state, isA<SearchInitial>());
        expect(requested(), ['matrix/1'], reason: 'blank sent nothing');
      },
    );
  });

  group('loadMore', () {
    test('requests page 2 of the same query and appends it', () async {
      await searchWith('matrix', [1, 2]);

      await loadMoreWith([3, 4]);

      expect(requested(), ['matrix/1', 'matrix/2']);
      expect(ids(), [1, 2, 3, 4]);
      expect(loaded().feed.nextPage, 3);
      expect(loaded().feed.isLoadingMore, isFalse);
    });

    test('page numbers advance 2 -> 3 -> 4', () async {
      await searchWith('matrix', [1]);
      await loadMoreWith([2]);
      await loadMoreWith([3]);
      await loadMoreWith([4]);

      expect(requested(), ['matrix/1', 'matrix/2', 'matrix/3', 'matrix/4']);
      expect(ids(), [1, 2, 3, 4]);
      expect(loaded().feed.nextPage, 5);
    });

    test('duplicate ids are removed', () async {
      await searchWith('matrix', [1, 2, 3]);
      await loadMoreWith([2, 3, 4, 4]);

      expect(ids(), [1, 2, 3, 4]);
    });

    test('empty page stops pagination; later loadMore sends nothing', () async {
      await searchWith('matrix', [1, 2]);
      await loadMoreWith([]);

      expect(loaded().feed.hasMore, isFalse);
      expect(loaded().feed.canLoadMore, isFalse);
      expect(ids(), [1, 2], reason: 'results kept, still SearchLoaded');

      await cubit.loadMore();
      expect(requested(), ['matrix/1', 'matrix/2']);
    });

    test('no request in Initial, Loading, Empty or Error state', () async {
      await cubit.loadMore(); // Initial
      expect(source.requests, isEmpty);

      final pending = cubit.search('matrix');
      await cubit.loadMore(); // Loading
      source.last.answer([]);
      await pending;
      expect(cubit.state, isA<SearchEmpty>());
      await cubit.loadMore(); // Empty

      final failing = cubit.search('batman');
      source.last.fail();
      await failing;
      expect(cubit.state, isA<SearchError>());
      await cubit.loadMore(); // Error

      expect(requested(), ['matrix/1', 'batman/1']);
    });

    test('no duplicate request while a page is loading', () async {
      await searchWith('matrix', [1]);

      final first = cubit.loadMore();
      expect(loaded().feed.isLoadingMore, isTrue);
      final second = cubit.loadMore(); // e.g. another scroll event
      final third = cubit.loadMore();

      expect(requested(), ['matrix/1', 'matrix/2'], reason: 'ONE request');
      source.last.answer([2]);
      await Future.wait([first, second, third]);

      expect(ids(), [1, 2]);
      expect(loaded().feed.nextPage, 3);
    });
  });

  group('load-more failure and retry', () {
    Future<void> failPage2() async {
      await searchWith('matrix', [1, 2]);
      final done = cubit.loadMore();
      source.last.fail();
      await done;
    }

    test('failure keeps the results and the page number', () async {
      await failPage2();

      expect(cubit.state, isA<SearchLoaded>(), reason: 'results stay');
      expect(ids(), [1, 2]);
      expect(loaded().feed.loadMoreError, isNotEmpty);
      expect(loaded().feed.nextPage, 2);
      expect(loaded().feed.isLoadingMore, isFalse);
    });

    test('after a failure, scrolling (loadMore) does not retry', () async {
      await failPage2();

      await cubit.loadMore();
      expect(requested(), ['matrix/1', 'matrix/2']);
    });

    test('retryLoadMore requests the SAME page and clears the error', () async {
      await failPage2();

      final done = cubit.retryLoadMore();
      expect(requested(), ['matrix/1', 'matrix/2', 'matrix/2']);
      expect(loaded().feed.loadMoreError, isNull, reason: 'cleared');
      expect(loaded().feed.isLoadingMore, isTrue);

      source.last.answer([3, 4]);
      await done;

      expect(ids(), [1, 2, 3, 4]);
      expect(loaded().feed.nextPage, 3);
    });

    test('a failed retry keeps results and can be retried again', () async {
      await failPage2();

      final retry1 = cubit.retryLoadMore();
      source.last.fail();
      await retry1;
      expect(ids(), [1, 2]);
      expect(loaded().feed.loadMoreError, isNotEmpty);

      final retry2 = cubit.retryLoadMore();
      source.last.answer([3]);
      await retry2;

      expect(requested(), ['matrix/1', 'matrix/2', 'matrix/2', 'matrix/2']);
      expect(ids(), [1, 2, 3]);
    });

    test('retryLoadMore does nothing without a failure', () async {
      await searchWith('matrix', [1]);
      await cubit.retryLoadMore();
      expect(requested(), ['matrix/1']);
    });

    test('no duplicate retry while the retry is running', () async {
      await failPage2();

      final first = cubit.retryLoadMore();
      final second = cubit.retryLoadMore();
      final scroll = cubit.loadMore();
      expect(requested(), ['matrix/1', 'matrix/2', 'matrix/2']);

      source.last.answer([3]);
      await Future.wait([first, second, scroll]);
      expect(ids(), [1, 2, 3]);
    });
  });

  group('new query', () {
    test('resets to page 1; loadMore then pages the NEW query', () async {
      await searchWith('matrix', [1, 2]);
      await loadMoreWith([3]);
      expect(loaded().feed.nextPage, 3);

      final done = cubit.search('batman');
      expect(cubit.state, isA<SearchLoading>(), reason: 'old results gone');
      expect(source.last.toString(), 'batman/1');

      source.last.answer([10, 11]);
      await done;
      expect(ids(), [10, 11]);
      expect(loaded().feed.nextPage, 2);

      await loadMoreWith([12]);
      expect(source.last.toString(), 'batman/2');
      expect(ids(), [10, 11, 12]);
    });
  });

  group('stale responses are ignored', () {
    test('old page-1 success arriving AFTER the new query', () async {
      final matrix = cubit.search('matrix');
      final matrixRequest = source.last;
      await searchWith('batman', [10]);

      matrixRequest.answer([1, 2, 3]); // late answer
      await matrix;

      expect(ids(), [10]);
    });

    test(
      'old page-1 success arriving FIRST does not fill the new query',
      () async {
        final matrix = cubit.search('matrix');
        final matrixRequest = source.last;
        final batman = cubit.search('batman');

        matrixRequest.answer([1, 2, 3]);
        await matrix;
        expect(cubit.state, isA<SearchLoading>(), reason: 'still waiting');

        source.last.answer([10]);
        await batman;
        expect(ids(), [10]);
      },
    );

    test('old page-1 FAILURE does not affect the new query', () async {
      final matrix = cubit.search('matrix');
      final matrixRequest = source.last;
      await searchWith('batman', [10]);

      matrixRequest.fail();
      await matrix;

      expect(cubit.state, isA<SearchLoaded>());
      expect(ids(), [10]);
    });

    test('old load-more success cannot append to the new query', () async {
      await searchWith('matrix', [1, 2]);
      final matrixMore = cubit.loadMore();
      final matrixPage2 = source.last;

      await searchWith('batman', [10, 11]);
      matrixPage2.answer([3, 4]); // late matrix page 2
      await matrixMore;

      expect(ids(), [10, 11]);
      expect(loaded().feed.nextPage, 2, reason: 'batman still on page 2');
      expect(loaded().feed.isLoadingMore, isFalse);
    });

    test(
      'old load-more FAILURE does not mark the new query as failed',
      () async {
        await searchWith('matrix', [1]);
        final matrixMore = cubit.loadMore();
        final matrixPage2 = source.last;

        await searchWith('batman', [10]);
        matrixPage2.fail();
        await matrixMore;

        expect(loaded().feed.loadMoreError, isNull);
        expect(loaded().feed.canLoadMore, isTrue);
        expect(ids(), [10]);
      },
    );

    test(
      'loadMore of the new query works while an old one is pending',
      () async {
        await searchWith('matrix', [1]);
        final matrixMore = cubit.loadMore();
        final matrixPage2 = source.last;

        await searchWith('batman', [10]);
        await loadMoreWith([11]); // not blocked by the pending matrix page

        matrixPage2.answer([2]);
        await matrixMore;

        expect(source.requests.last.toString(), 'batman/2');
        expect(ids(), [10, 11]);
        expect(loaded().feed.nextPage, 3);
      },
    );
  });

  group('same query submitted again', () {
    test('invalidates the earlier page-1 request', () async {
      final first = cubit.search('matrix');
      final firstRequest = source.last;
      final second = cubit.search('matrix'); // same text, new request
      final secondRequest = source.last;

      firstRequest.answer([1]); // same query string, but outdated
      await first;
      expect(cubit.state, isA<SearchLoading>());

      secondRequest.answer([2]);
      await second;
      expect(ids(), [2]);
      expect(requested(), ['matrix/1', 'matrix/1']);
    });

    test('an outdated FAILURE of the same query is ignored', () async {
      final first = cubit.search('matrix');
      final firstRequest = source.last;
      final second = cubit.search('matrix');
      final secondRequest = source.last;

      secondRequest.answer([2]);
      await second;
      firstRequest.fail();
      await first;

      expect(cubit.state, isA<SearchLoaded>());
      expect(ids(), [2]);
    });

    test(
      'an old load-more page cannot append to the re-submitted search',
      () async {
        await searchWith('matrix', [1, 2]);
        final oldMore = cubit.loadMore();
        final oldPage2 = source.last;

        await searchWith('matrix', [1, 2]); // same query again: page 1
        oldPage2.answer([3, 4]);
        await oldMore;

        expect(ids(), [1, 2]);
        expect(loaded().feed.nextPage, 2);
        expect(loaded().feed.isLoadingMore, isFalse);
      },
    );
  });

  group('closing the cubit while requests are pending', () {
    test('a page-1 answer after close() is ignored', () async {
      final done = cubit.search('matrix');
      await cubit.close();

      source.last.answer([1]);
      await expectLater(done, completes);
    });

    test('a page-1 failure after close() is ignored', () async {
      final done = cubit.search('matrix');
      await cubit.close();

      source.last.fail();
      await expectLater(done, completes);
    });

    test('a load-more answer or failure after close() is ignored', () async {
      await searchWith('matrix', [1]);
      final more = cubit.loadMore();
      await cubit.close();

      source.last.fail();
      await expectLater(more, completes);
    });
  });

  // ===========================================================================
  // queryChanged (typing, debounced) and submit (keyboard "Search").
  // testWidgets runs on a FAKE clock: tester.pump(duration) moves time, so
  // the 400 ms debounce is tested exactly, without real waiting.
  group('typing: debounce (queryChanged) and submit', () {
    const debounce = SearchCubit.defaultDebounce;
    const justBefore = Duration(milliseconds: 399);
    const tick = Duration(milliseconds: 1);

    test('the default debounce is 400 ms', () {
      expect(cubit.debounce, const Duration(milliseconds: 400));
    });

    testWidgets('no request before 400 ms; exactly one at 400 ms', (
      tester,
    ) async {
      cubit.queryChanged('matrix');
      await tester.pump(justBefore);
      expect(source.requests, isEmpty);
      expect(cubit.state, isA<SearchInitial>());

      await tester.pump(tick);
      expect(requested(), ['matrix/1']);
      expect(cubit.state, isA<SearchLoading>());
    });

    testWidgets('typing "matrix" key by key (fast) -> ONE request, for '
        '"matrix"', (tester) async {
      for (final text in ['m', 'ma', 'mat', 'matr', 'matri', 'matrix']) {
        cubit.queryChanged(text);
        await tester.pump(const Duration(milliseconds: 150)); // typing speed
      }
      expect(source.requests, isEmpty, reason: 'still typing');

      await tester.pump(debounce);
      expect(requested(), ['matrix/1']);

      source.last.answer([1, 2]);
      await tester.pump();
      expect(ids(), [1, 2]);
    });

    testWidgets('a pause between words searches each word once', (
      tester,
    ) async {
      cubit.queryChanged('star');
      await tester.pump(debounce);
      cubit.queryChanged('star wars');
      await tester.pump(debounce);

      expect(requested(), ['star/1', 'star wars/1']);
    });

    testWidgets('the query sent is trimmed', (tester) async {
      cubit.queryChanged('  matrix  ');
      await tester.pump(debounce);

      expect(requested(), ['matrix/1']);
    });

    testWidgets('whitespace-only edits (same trimmed query) send nothing', (
      tester,
    ) async {
      cubit.queryChanged('matrix');
      await tester.pump(debounce);
      source.last.answer([1]);
      await tester.pump();

      for (final text in ['matrix ', 'matrix  ', ' matrix', 'matrix']) {
        cubit.queryChanged(text);
        await tester.pump(debounce);
      }

      expect(requested(), ['matrix/1']);
      expect(ids(), [1]);
    });

    testWidgets('a whitespace-only edit while the search is still loading '
        'sends nothing and keeps the running request', (tester) async {
      cubit.queryChanged('matrix');
      await tester.pump(debounce);
      cubit.queryChanged('matrix ');
      await tester.pump(debounce);
      expect(requested(), ['matrix/1']);

      source.last.answer([1]);
      await tester.pump();
      expect(ids(), [1], reason: 'the first request is still valid');
    });

    testWidgets('after an ERROR, a whitespace-only edit searches again', (
      tester,
    ) async {
      cubit.queryChanged('matrix');
      await tester.pump(debounce);
      source.last.fail();
      await tester.pump();
      expect(cubit.state, isA<SearchError>());

      cubit.queryChanged('matrix ');
      await tester.pump(debounce);
      source.last.answer([1]);
      await tester.pump();

      expect(requested(), ['matrix/1', 'matrix/1']);
      expect(ids(), [1]);
    });

    testWidgets('typing back to the shown query cancels the pending search '
        '(matrix -> matrixx -> matrix sends nothing new)', (tester) async {
      cubit.queryChanged('matrix');
      await tester.pump(debounce);
      source.last.answer([1]);
      await tester.pump();

      cubit.queryChanged('matrixx');
      await tester.pump(const Duration(milliseconds: 200));
      cubit.queryChanged('matrix');
      await tester.pump(debounce);

      expect(requested(), ['matrix/1']);
      expect(ids(), [1]);
    });

    testWidgets('the current results stay visible during the wait', (
      tester,
    ) async {
      cubit.queryChanged('matrix');
      await tester.pump(debounce);
      source.last.answer([1, 2]);
      await tester.pump();

      cubit.queryChanged('star wars');
      await tester.pump(justBefore);
      expect(cubit.state, isA<SearchLoaded>());
      expect(ids(), [1, 2]);

      await tester.pump(tick);
      expect(cubit.state, isA<SearchLoading>(), reason: 'D4: as before');
    });

    testWidgets('clearing the field -> SearchInitial AT ONCE, the pending '
        'search is cancelled', (tester) async {
      cubit.queryChanged('matrix');
      await tester.pump(const Duration(milliseconds: 200));

      cubit.queryChanged('');
      expect(cubit.state, isA<SearchInitial>());

      await tester.pump(debounce * 2);
      expect(source.requests, isEmpty);
    });

    testWidgets('clearing the field drops a RUNNING search\'s answer', (
      tester,
    ) async {
      cubit.queryChanged('matrix');
      await tester.pump(debounce);
      cubit.queryChanged('   ');
      expect(cubit.state, isA<SearchInitial>());

      source.last.answer([1]);
      await tester.pump();
      expect(cubit.state, isA<SearchInitial>());
    });

    testWidgets('submit searches AT ONCE and cancels the pending search', (
      tester,
    ) async {
      cubit.queryChanged('matri');
      await tester.pump(const Duration(milliseconds: 100));

      final done = cubit.submit('matrix');
      expect(requested(), ['matrix/1'], reason: 'no wait');
      expect(cubit.state, isA<SearchLoading>());
      source.last.answer([1]);
      await done;

      await tester.pump(debounce * 2);
      expect(requested(), ['matrix/1'], reason: '"matri" was cancelled');
      expect(ids(), [1]);
    });

    testWidgets('submit of the SAME query re-runs it (explicit, like '
        'retry)', (tester) async {
      final first = cubit.submit('matrix');
      source.last.answer([1]);
      await first;

      final second = cubit.submit('matrix');
      source.last.answer([2]);
      await second;

      expect(requested(), ['matrix/1', 'matrix/1']);
      expect(ids(), [2]);
    });

    testWidgets('submit of a blank query -> SearchInitial, no request', (
      tester,
    ) async {
      await cubit.submit('  ');

      expect(cubit.state, isA<SearchInitial>());
      expect(source.requests, isEmpty);
    });

    testWidgets('close() cancels the pending timer: no request, no error', (
      tester,
    ) async {
      // A cubit created INSIDE this fake-clock zone, so that its close()
      // completes when the test pumps (the shared one from setUp is closed
      // by tearDown, outside this zone).
      final local = SearchCubit(
        searchMovies: SearchMoviesUseCase(MovieRepositoryImpl(source)),
      );
      local.queryChanged('matrix');
      final closing = local.close();
      expect(local.isClosed, isTrue);

      await tester.pump(debounce * 2);
      await closing;
      expect(source.requests, isEmpty);
    });
  });
}
