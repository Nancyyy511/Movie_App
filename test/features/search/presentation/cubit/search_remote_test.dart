import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';

import '../../../../helpers/fake_yts_server.dart';

/// Search against the YTS API, through the PRODUCTION wiring:
/// SearchCubit -> SearchMoviesUseCase -> repository
/// -> MovieRemoteDataSource -> MovieApiService -> Dio -> fake YTS server.
///
/// These tests call [SearchCubit.search] / [SearchCubit.submit] directly
/// (no debounce); typing + debounce is tested in search_cubit_test.dart
/// and search_screen_remote_test.dart.
void main() {
  const repositoryMessage = 'Could not load movies. Please try again.';

  late FakeYtsServer server;
  late SearchCubit cubit;
  late List<SearchState> states;
  late StreamSubscription<SearchState> subscription;

  setUp(() {
    server = FakeYtsServer();
    final deps = AppDependencies.remote(dio: server.createDio());
    cubit = SearchCubit(searchMovies: deps.searchMovies);
    states = [];
    subscription = cubit.stream.listen(states.add);
  });

  tearDown(() async {
    await subscription.cancel();
    await cubit.close();
  });

  List<int> ids() => [
    for (final m in (cubit.state as SearchLoaded).results) m.id,
  ];
  Map<String, dynamic> queryOf(int requestIndex) =>
      server.requests[requestIndex].queryParameters;

  // ===========================================================================
  group('request parameters', () {
    test(
      'exactly query_term (trimmed) + limit + page; no genre/sort',
      () async {
        server.on('search:matrix', FakeYtsAnswer.movies([1]));

        await cubit.search('  matrix  ');

        expect(queryOf(0), {
          'query_term': 'matrix',
          'limit': MovieDataSource.pageSize,
          'page': 1,
        });
        expect(server.requests[0].uri.path, endsWith('/list_movies.json'));
      },
    );

    for (final (query, encoded) in [
      ('amélie', 'query_term=am%C3%A9lie'),
      ('a&b=c?d#e', 'query_term=a%26b%3Dc%3Fd%23e'),
      ('spider-man', 'query_term=spider-man'),
      ('star wars', 'query_term=star+wars'),
    ]) {
      test('"$query" is URL-encoded and arrives unchanged', () async {
        server.on('search:$query', FakeYtsAnswer.movies([1]));

        await cubit.search(query);

        expect(server.requests[0].uri.query, contains(encoded));
        expect(queryOf(0)['query_term'], query);
        expect(cubit.state, isA<SearchLoaded>());
      });
    }

    test('a blank query sends NO request', () async {
      await cubit.search('   ');
      await cubit.submit('');

      expect(cubit.state, isA<SearchInitial>());
      expect(server.requestLog, isEmpty);
    });
  });

  // ===========================================================================
  group('results', () {
    test('results are mapped to movies -> SearchLoaded', () async {
      server.on(
        'search:matrix',
        FakeYtsAnswer.movies([
          {'id': 7, 'title': 'The Matrix', 'year': 1999, 'rating': 8.7},
          8,
        ]),
      );

      await cubit.search('matrix');

      final results = (cubit.state as SearchLoaded).results;
      expect(ids(), [7, 8]);
      expect(results.first.title, 'The Matrix');
      expect(results.first.year, 1999);
      expect(results.first.rating, 8.7);
      expect(results.first.posterUrl, 'https://img.test/7-large.jpg');
    });

    test('no "movies" key (YTS no results) -> SearchEmpty', () async {
      server.on('search:zzqq', FakeYtsAnswer.noMovies());

      await cubit.search('zzqq');

      expect(cubit.state, isA<SearchEmpty>());
    });
  });

  // ===========================================================================
  group('page-1 errors -> SearchError with the repository message', () {
    final cases = {
      'HTTP 500': FakeYtsAnswer.httpError(500),
      'YTS "status": "error" (HTTP 200)': FakeYtsAnswer.ytsError(),
      'network error': FakeYtsAnswer.networkError(),
      'malformed movie (title null)': FakeYtsAnswer.movies([
        1,
        {'id': 2, 'title': null},
      ]),
    };
    for (final MapEntry(key: name, value: answer) in cases.entries) {
      test(name, () async {
        server.on('search:matrix', answer);

        await cubit.search('matrix');

        expect(cubit.state, isA<SearchError>());
        expect((cubit.state as SearchError).message, repositoryMessage);
        expect(states.whereType<SearchLoaded>(), isEmpty);
      });
    }

    test('"Try Again" (retry) recovers with the same query', () async {
      server.on('search:matrix', FakeYtsAnswer.networkError());
      await cubit.search('matrix');
      expect(cubit.state, isA<SearchError>());

      server.on('search:matrix', FakeYtsAnswer.movies([1]));
      await cubit.retry();

      expect(ids(), [1]);
      expect(server.requestLog, ['search:matrix/1', 'search:matrix/1']);
    });

    test('a page-1 error replaces the PREVIOUS query\'s results', () async {
      server
        ..on('search:matrix', FakeYtsAnswer.movies([1]))
        ..on('search:star', FakeYtsAnswer.httpError());
      await cubit.search('matrix');

      await cubit.search('star');

      expect(cubit.state, isA<SearchError>());
    });
  });

  // ===========================================================================
  group('pagination', () {
    test('page 2 and 3 of the SAME query; appended', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies([1, 2]))
        ..on('search:the', FakeYtsAnswer.movies([3, 4]), page: 2)
        ..on('search:the', FakeYtsAnswer.movies([5]), page: 3);
      await cubit.search('the');

      await cubit.loadMore();
      await cubit.loadMore();

      expect(ids(), [1, 2, 3, 4, 5]);
      expect(queryOf(1), {'query_term': 'the', 'limit': 20, 'page': 2});
      expect(queryOf(2), {'query_term': 'the', 'limit': 20, 'page': 3});
    });

    test('duplicate ids across pages are added once; paging goes on', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies([1, 2, 3]))
        ..on('search:the', FakeYtsAnswer.movies([3, 4]), page: 2);
      await cubit.search('the');

      await cubit.loadMore();

      expect(ids(), [1, 2, 3, 4]);
      expect((cubit.state as SearchLoaded).feed.hasMore, isTrue);
    });

    test('an empty page ends paging; later loadMore sends nothing', () async {
      server
        ..on('search:matrix', FakeYtsAnswer.movies([1]))
        ..on('search:matrix', FakeYtsAnswer.noMovies(), page: 2);
      await cubit.search('matrix');

      await cubit.loadMore();
      await cubit.loadMore();

      expect((cubit.state as SearchLoaded).feed.hasMore, isFalse);
      expect(server.requestLog, ['search:matrix/1', 'search:matrix/2']);
    });

    test('load-more failure keeps the results; loadMore does not retry; '
        'retryLoadMore asks the SAME page and recovers', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies([1, 2]))
        ..on('search:the', FakeYtsAnswer.ytsError(), page: 2);
      await cubit.search('the');

      await cubit.loadMore();
      final failed = (cubit.state as SearchLoaded).feed;
      expect(failed.loadMoreError, repositoryMessage);
      expect(ids(), [1, 2]);

      await cubit.loadMore(); // scrolling again: blocked
      expect(server.requestLog, ['search:the/1', 'search:the/2']);

      server.on('search:the', FakeYtsAnswer.movies([3]), page: 2);
      await cubit.retryLoadMore();

      expect(ids(), [1, 2, 3]);
      expect(server.requestLog, [
        'search:the/1',
        'search:the/2',
        'search:the/2',
      ]);
    });

    test('a new query restarts at page 1; its load-more asks page 2', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies([1]))
        ..on('search:the', FakeYtsAnswer.movies([2]), page: 2)
        ..on('search:star', FakeYtsAnswer.movies([50]))
        ..on('search:star', FakeYtsAnswer.movies([51]), page: 2);
      await cubit.search('the');
      await cubit.loadMore();

      await cubit.search('star');
      await cubit.loadMore();

      expect(ids(), [50, 51]);
      expect(server.requestLog.last, 'search:star/2');
    });
  });

  // ===========================================================================
  group('stale responses', () {
    test('an older "mat" answer arriving AFTER "matrix" is ignored', () async {
      final hold = Completer<void>();
      server
        ..on(
          'search:mat',
          FakeYtsAnswer.movies(List.generate(20, (i) => i + 100)),
          waitFor: hold.future,
        )
        ..on('search:matrix', FakeYtsAnswer.movies([1, 2]));
      final old = cubit.search('mat');
      await pumpEventQueue();

      await cubit.search('matrix');
      hold.complete();
      await old;

      expect(ids(), [1, 2]);
    });

    test('the SAME query searched again: the first answer, arriving last, '
        'is ignored', () async {
      final hold = Completer<void>();
      server.on(
        'search:matrix',
        FakeYtsAnswer.movies([1]),
        waitFor: hold.future,
      );
      final first = cubit.search('matrix');
      await pumpEventQueue();

      server.on('search:matrix', FakeYtsAnswer.movies([2]));
      await cubit.submit('matrix');
      hold.complete();
      await first;

      expect(ids(), [2]);
    });

    test('an old load-more is not appended to a new query, and the new '
        'results are not left "loading more"', () async {
      final hold = Completer<void>();
      server
        ..on('search:the', FakeYtsAnswer.movies([1]))
        ..on(
          'search:the',
          FakeYtsAnswer.movies([2]),
          page: 2,
          waitFor: hold.future,
        )
        ..on('search:star', FakeYtsAnswer.movies([50]));
      await cubit.search('the');
      final oldMore = cubit.loadMore();
      await pumpEventQueue();

      await cubit.search('star');
      hold.complete();
      await oldMore;

      expect(ids(), [50]);
      expect((cubit.state as SearchLoaded).feed.isLoadingMore, isFalse);
    });

    test('an old FAILURE arriving late does not replace new results', () async {
      final hold = Completer<void>();
      server
        ..on('search:mat', FakeYtsAnswer.networkError(), waitFor: hold.future)
        ..on('search:matrix', FakeYtsAnswer.movies([1]));
      final old = cubit.search('mat');
      await pumpEventQueue();

      await cubit.search('matrix');
      hold.complete();
      await old;

      expect(ids(), [1]);
    });

    test('clearing the field drops a running search\'s answer', () async {
      final hold = Completer<void>();
      server.on(
        'search:matrix',
        FakeYtsAnswer.movies([1]),
        waitFor: hold.future,
      );
      final running = cubit.search('matrix');
      await pumpEventQueue();

      cubit.queryChanged('');
      hold.complete();
      await running;

      expect(cubit.state, isA<SearchInitial>());
    });
  });

  // ===========================================================================
  group('no duplicate requests', () {
    test('concurrent loadMore calls -> ONE request', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies([1]))
        ..on('search:the', FakeYtsAnswer.movies([2]), page: 2);
      await cubit.search('the');

      await Future.wait([cubit.loadMore(), cubit.loadMore(), cubit.loadMore()]);

      expect(server.requestLog, ['search:the/1', 'search:the/2']);
    });

    test('concurrent retryLoadMore calls -> ONE request', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies([1]))
        ..on('search:the', FakeYtsAnswer.httpError(), page: 2);
      await cubit.search('the');
      await cubit.loadMore();

      server.on('search:the', FakeYtsAnswer.movies([2]), page: 2);
      await Future.wait([cubit.retryLoadMore(), cubit.retryLoadMore()]);

      expect(server.requestLog, [
        'search:the/1',
        'search:the/2',
        'search:the/2',
      ]);
    });

    test('no load-more in Initial, Loading, Empty or Error', () async {
      await cubit.loadMore(); // Initial

      final hold = Completer<void>();
      server.on('search:a', FakeYtsAnswer.noMovies(), waitFor: hold.future);
      final loading = cubit.search('a');
      await cubit.loadMore(); // Loading
      hold.complete();
      await loading;
      await cubit.loadMore(); // Empty

      server.on('search:b', FakeYtsAnswer.httpError());
      await cubit.search('b');
      await cubit.loadMore(); // Error
      await cubit.retryLoadMore();

      expect(server.requestLog, ['search:a/1', 'search:b/1']);
    });
  });

  // ===========================================================================
  // Phase 6: optional page size (production passes 20 via AppRouter).
  group('page size (a short result list ends)', () {
    List<Object> ids(int from, int count) => [
      for (var i = 0; i < count; i++) from + i,
    ];

    SearchCubit sized() => SearchCubit(
      searchMovies: AppDependencies.remote(
        dio: server.createDio(),
      ).searchMovies,
      pageSize: MovieDataSource.pageSize,
    );

    test('"matrix" with 8 results: no page-2 request', () async {
      server.on('search:matrix', FakeYtsAnswer.movies(ids(1, 8)));
      final search = sized();
      addTearDown(search.close);

      await search.search('matrix');
      await search.loadMore();

      expect((search.state as SearchLoaded).feed.hasMore, isFalse);
      expect(server.requestLog, ['search:matrix/1']);
    });

    test('20 results: page 2 is requested; a short page 2 ends', () async {
      server
        ..on('search:the', FakeYtsAnswer.movies(ids(1, 20)))
        ..on('search:the', FakeYtsAnswer.movies(ids(21, 10)), page: 2);
      final search = sized();
      addTearDown(search.close);

      await search.search('the');
      await search.loadMore();
      await search.loadMore();

      expect((search.state as SearchLoaded).results, hasLength(30));
      expect(server.requestLog, ['search:the/1', 'search:the/2']);
    });

    test('without a page size (default): a short list keeps paging (as '
        'before)', () async {
      server.on('search:matrix', FakeYtsAnswer.movies(ids(1, 8)));

      await cubit.search('matrix');

      expect((cubit.state as SearchLoaded).feed.hasMore, isTrue);
    });
  });
}
