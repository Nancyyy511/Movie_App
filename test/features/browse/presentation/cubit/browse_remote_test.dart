import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie_genres.dart';

import '../../../../helpers/fake_yts_server.dart';

/// Browse against the YTS API, through the PRODUCTION wiring:
/// BrowseCubit -> GetMoviesByGenreUseCase -> repository
/// -> MovieRemoteDataSource -> MovieApiService -> Dio -> fake YTS server.
void main() {
  const repositoryMessage = 'Could not load movies. Please try again.';

  late FakeYtsServer server;
  late BrowseCubit cubit;
  late List<BrowseState> states;
  late StreamSubscription<BrowseState> subscription;

  setUp(() {
    server = FakeYtsServer();
    final deps = AppDependencies.remote(dio: server.createDio());
    cubit = BrowseCubit(getMoviesByGenre: deps.getMoviesByGenre);
    states = [];
    subscription = cubit.stream.listen(states.add);
  });

  tearDown(() async {
    await subscription.cancel();
    await cubit.close();
  });

  List<int> ids() => [for (final m in cubit.state.movies) m.id];
  Map<String, dynamic> queryOf(int requestIndex) =>
      server.requests[requestIndex].queryParameters;

  // ===========================================================================
  group('genre requests', () {
    test(
      'initial load: Action page 1 with genre + limit + page only',
      () async {
        server.on('Action', FakeYtsAnswer.movies([1, 2]));

        await cubit.load();

        expect(cubit.state.status, BrowseStatus.loaded);
        expect(cubit.state.selectedGenre, 'Action');
        expect(ids(), [1, 2]);
        expect(cubit.state.movies.first.title, 'Movie 1');
        expect(server.requestLog, ['Action/1']);
        expect(queryOf(0), {
          'genre': 'Action',
          'limit': MovieDataSource.pageSize,
          'page': 1,
        });
      },
    );

    test('each of the 11 genres sends its EXACT name (YTS silently ignores '
        'an unknown genre)', () async {
      expect(MovieGenres.all, hasLength(11));
      for (final (i, genre) in MovieGenres.all.indexed) {
        server.on(genre, FakeYtsAnswer.movies([100 + i]));

        await cubit.selectGenre(genre);

        expect(queryOf(i)['genre'], genre);
        expect(cubit.state.selectedGenre, genre);
        expect(ids(), [100 + i]);
      }
      expect(server.requestLog, [for (final g in MovieGenres.all) '$g/1']);
    });
  });

  // ===========================================================================
  group('switching genres', () {
    test(
      'emits loading with an EMPTY feed, then the new genre page 1',
      () async {
        server
          ..on('Action', FakeYtsAnswer.movies([1, 2]))
          ..on('Comedy', FakeYtsAnswer.movies([50, 51]));
        await cubit.load();
        await pumpEventQueue(); // stream events arrive asynchronously
        states.clear();

        await cubit.selectGenre('Comedy');

        expect(states.first.status, BrowseStatus.loading);
        expect(states.first.selectedGenre, 'Comedy');
        expect(states.first.movies, isEmpty);
        expect(ids(), [50, 51]);
        expect(cubit.state.feed.nextPage, 2);
      },
    );

    test('pagination restarts: Action paged to 3, Comedy then asks page 2 '
        '(not 4)', () async {
      server
        ..on('Action', FakeYtsAnswer.movies([1]))
        ..on('Action', FakeYtsAnswer.movies([2]), page: 2)
        ..on('Action', FakeYtsAnswer.movies([3]), page: 3)
        ..on('Comedy', FakeYtsAnswer.movies([50]))
        ..on('Comedy', FakeYtsAnswer.movies([51]), page: 2);
      await cubit.load();
      await cubit.loadMore();
      await cubit.loadMore();
      expect(ids(), [1, 2, 3]);

      await cubit.selectGenre('Comedy');
      await cubit.loadMore();

      expect(ids(), [50, 51]);
      expect(server.requestLog, [
        'Action/1',
        'Action/2',
        'Action/3',
        'Comedy/1',
        'Comedy/2',
      ]);
      expect(queryOf(4), {'genre': 'Comedy', 'limit': 20, 'page': 2});
    });
  });

  // ===========================================================================
  group('pagination', () {
    test('pages 2 and 3 use the selected genre; movies appended', () async {
      server
        ..on('Sci-Fi', FakeYtsAnswer.movies([1, 2]))
        ..on('Sci-Fi', FakeYtsAnswer.movies([3, 4]), page: 2)
        ..on('Sci-Fi', FakeYtsAnswer.movies([5]), page: 3);
      await cubit.selectGenre('Sci-Fi');

      await cubit.loadMore();
      await cubit.loadMore();

      expect(ids(), [1, 2, 3, 4, 5]);
      expect(queryOf(1), {'genre': 'Sci-Fi', 'limit': 20, 'page': 2});
      expect(queryOf(2), {'genre': 'Sci-Fi', 'limit': 20, 'page': 3});
      expect(cubit.state.feed.nextPage, 4);
    });

    test('an empty page ends the feed; later loadMore sends nothing', () async {
      server
        ..on('Action', FakeYtsAnswer.movies([1]))
        ..on('Action', FakeYtsAnswer.noMovies(), page: 2);
      await cubit.load();

      await cubit.loadMore();
      await cubit.loadMore();

      expect(cubit.state.feed.hasMore, isFalse);
      expect(ids(), [1]);
      expect(server.requestLog, ['Action/1', 'Action/2']);
    });

    test('an empty page 1 -> loaded, no movies, nothing more', () async {
      server.on('Action', FakeYtsAnswer.noMovies());

      await cubit.load();
      await cubit.loadMore();

      expect(cubit.state.status, BrowseStatus.loaded);
      expect(cubit.state.movies, isEmpty);
      expect(server.requestLog, ['Action/1']);
    });
  });

  // ===========================================================================
  group('duplicate ids across pages (seen live on Comedy)', () {
    test(
      'a partly repeated page adds only new ids; paging continues',
      () async {
        server
          ..on('Comedy', FakeYtsAnswer.movies([1, 2, 3]))
          ..on('Comedy', FakeYtsAnswer.movies([2, 3, 4]), page: 2);
        await cubit.selectGenre('Comedy');

        await cubit.loadMore();

        expect(ids(), [1, 2, 3, 4]);
        expect(cubit.state.feed.hasMore, isTrue);
        expect(cubit.state.feed.nextPage, 3);
      },
    );

    test('a page of ONLY repeats adds nothing but still moves to the next '
        'page', () async {
      server
        ..on('Comedy', FakeYtsAnswer.movies([1, 2]))
        ..on('Comedy', FakeYtsAnswer.movies([1, 2]), page: 2)
        ..on('Comedy', FakeYtsAnswer.movies([3]), page: 3);
      await cubit.selectGenre('Comedy');

      await cubit.loadMore();
      expect(ids(), [1, 2]);
      expect(cubit.state.feed.hasMore, isTrue);

      await cubit.loadMore();
      expect(ids(), [1, 2, 3]);
      expect(server.requestsOf('Comedy'), ['Comedy/1', 'Comedy/2', 'Comedy/3']);
    });
  });

  // ===========================================================================
  group('stale responses', () {
    test('old Action page 1 arriving AFTER Comedy loaded is ignored', () async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies([1, 2]), waitFor: hold.future)
        ..on('Comedy', FakeYtsAnswer.movies([50]));
      final oldLoad = cubit.load();
      await pumpEventQueue();

      await cubit.selectGenre('Comedy');
      hold.complete();
      await oldLoad;

      expect(cubit.state.selectedGenre, 'Comedy');
      expect(ids(), [50]);
    });

    test('Action -> Comedy -> Action: the FIRST Action answer, arriving '
        'last, is ignored (same genre name, older feed)', () async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies([1, 2]), waitFor: hold.future)
        ..on('Comedy', FakeYtsAnswer.movies([50]));
      final firstAction = cubit.load();
      await pumpEventQueue();

      await cubit.selectGenre('Comedy');
      server.on('Action', FakeYtsAnswer.movies([3, 4]));
      await cubit.selectGenre('Action');
      expect(ids(), [3, 4]);

      hold.complete();
      await firstAction;

      expect(cubit.state.selectedGenre, 'Action');
      expect(ids(), [3, 4]);
      expect(server.requestLog, ['Action/1', 'Comedy/1', 'Action/1']);
    });

    test('an old Action load-more is not appended after switching genre, '
        'and the new feed is not left "loading more"', () async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies([1, 2]))
        ..on('Action', FakeYtsAnswer.movies([3]), page: 2, waitFor: hold.future)
        ..on('Comedy', FakeYtsAnswer.movies([50]));
      await cubit.load();
      final oldLoadMore = cubit.loadMore();
      await pumpEventQueue();
      expect(cubit.state.feed.isLoadingMore, isTrue);

      await cubit.selectGenre('Comedy');
      hold.complete();
      await oldLoadMore;

      expect(ids(), [50]);
      expect(cubit.state.feed.isLoadingMore, isFalse);
      expect(cubit.state.feed.nextPage, 2);
      expect(cubit.state.feed.canLoadMore, isTrue);
    });

    test('an old page-1 FAILURE arriving late does not affect the new '
        'genre', () async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.httpError(), waitFor: hold.future)
        ..on('Comedy', FakeYtsAnswer.movies([50]));
      final oldLoad = cubit.load();
      await pumpEventQueue();

      await cubit.selectGenre('Comedy');
      hold.complete();
      await oldLoad;

      expect(cubit.state.status, BrowseStatus.loaded);
      expect(ids(), [50]);
    });

    test('an old load-more FAILURE arriving late does not set an error on '
        'the new genre', () async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies([1]))
        ..on(
          'Action',
          FakeYtsAnswer.networkError(),
          page: 2,
          waitFor: hold.future,
        )
        ..on('Comedy', FakeYtsAnswer.movies([50]));
      await cubit.load();
      final oldLoadMore = cubit.loadMore();
      await pumpEventQueue();

      await cubit.selectGenre('Comedy');
      hold.complete();
      await oldLoadMore;

      expect(cubit.state.feed.loadMoreError, isNull);
      expect(ids(), [50]);
    });
  });

  // ===========================================================================
  group('page-1 errors -> failure status with the repository message', () {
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
        server.on('Action', answer);

        await cubit.load();

        expect(cubit.state.status, BrowseStatus.failure);
        expect(cubit.state.errorMessage, repositoryMessage);
        expect(cubit.state.movies, isEmpty);
        expect(states.where((s) => s.status == BrowseStatus.loaded), isEmpty);
      });
    }
  });

  // ===========================================================================
  group('retry', () {
    test('"Try Again" (load) after a page-1 failure reloads the SELECTED '
        'genre page 1', () async {
      server.on('Drama', FakeYtsAnswer.networkError());
      await cubit.selectGenre('Drama');
      expect(cubit.state.status, BrowseStatus.failure);

      server.on('Drama', FakeYtsAnswer.movies([7]));
      await cubit.load();

      expect(cubit.state.status, BrowseStatus.loaded);
      expect(cubit.state.selectedGenre, 'Drama');
      expect(ids(), [7]);
      expect(server.requestLog, ['Drama/1', 'Drama/1']);
    });

    test('load-more failure keeps the movies; loadMore does not retry; '
        'retryLoadMore asks the SAME page and recovers', () async {
      server
        ..on('Action', FakeYtsAnswer.movies([1, 2]))
        ..on('Action', FakeYtsAnswer.ytsError(), page: 2);
      await cubit.load();

      await cubit.loadMore();
      expect(cubit.state.feed.loadMoreError, repositoryMessage);
      expect(ids(), [1, 2]);
      expect(cubit.state.status, BrowseStatus.loaded);

      await cubit.loadMore(); // scrolling again: blocked
      expect(server.requestLog, ['Action/1', 'Action/2']);

      server.on('Action', FakeYtsAnswer.movies([3]), page: 2);
      await cubit.retryLoadMore();

      expect(server.requestLog, ['Action/1', 'Action/2', 'Action/2']);
      expect(ids(), [1, 2, 3]);
      expect(cubit.state.feed.loadMoreError, isNull);
      expect(cubit.state.feed.nextPage, 3);
    });
  });

  // ===========================================================================
  group('no duplicate requests', () {
    test('concurrent loadMore calls -> ONE request', () async {
      server
        ..on('Action', FakeYtsAnswer.movies([1]))
        ..on('Action', FakeYtsAnswer.movies([2]), page: 2);
      await cubit.load();

      await Future.wait([cubit.loadMore(), cubit.loadMore(), cubit.loadMore()]);

      expect(server.requestLog, ['Action/1', 'Action/2']);
      expect(ids(), [1, 2]);
    });

    test('concurrent retryLoadMore calls -> ONE request', () async {
      server
        ..on('Action', FakeYtsAnswer.movies([1]))
        ..on('Action', FakeYtsAnswer.httpError(), page: 2);
      await cubit.load();
      await cubit.loadMore();

      server.on('Action', FakeYtsAnswer.movies([2]), page: 2);
      await Future.wait([cubit.retryLoadMore(), cubit.retryLoadMore()]);

      expect(server.requestLog, ['Action/1', 'Action/2', 'Action/2']);
    });

    test(
      'no load-more request before page 1 loaded or after it failed',
      () async {
        final hold = Completer<void>();
        server.on('Action', FakeYtsAnswer.httpError(), waitFor: hold.future);
        final load = cubit.load();
        await cubit.loadMore();
        await cubit.retryLoadMore();

        hold.complete();
        await load;
        await cubit.loadMore();
        await cubit.retryLoadMore();

        expect(server.requestLog, ['Action/1']);
      },
    );
  });

  // ===========================================================================
  // Phase 6: optional page size (production passes 20 via AppRouter).
  group('page size (a short page ends the feed)', () {
    List<Object> ids(int from, int count) => [
      for (var i = 0; i < count; i++) from + i,
    ];

    BrowseCubit sized() => BrowseCubit(
      getMoviesByGenre: AppDependencies.remote(
        dio: server.createDio(),
      ).getMoviesByGenre,
      pageSize: MovieDataSource.pageSize,
    );

    test('a short page 1: loaded, nothing more (no extra request)', () async {
      server.on('Action', FakeYtsAnswer.movies(ids(1, 5)));
      final browse = sized();
      addTearDown(browse.close);

      await browse.load();
      await browse.loadMore();

      expect(browse.state.feed.hasMore, isFalse);
      expect(server.requestLog, ['Action/1']);
    });

    test('full page 1, short page 2: ends after page 2', () async {
      server
        ..on('Action', FakeYtsAnswer.movies(ids(1, 20)))
        ..on('Action', FakeYtsAnswer.movies(ids(21, 4)), page: 2);
      final browse = sized();
      addTearDown(browse.close);

      await browse.load();
      await browse.loadMore();
      await browse.loadMore();

      expect(browse.state.movies, hasLength(24));
      expect(server.requestLog, ['Action/1', 'Action/2']);
    });

    test('a FULL page of duplicates keeps paging', () async {
      server
        ..on('Action', FakeYtsAnswer.movies(ids(1, 20)))
        ..on('Action', FakeYtsAnswer.movies(ids(1, 20)), page: 2)
        ..on('Action', FakeYtsAnswer.movies(ids(21, 3)), page: 3);
      final browse = sized();
      addTearDown(browse.close);

      await browse.load();
      await browse.loadMore();
      expect(browse.state.feed.hasMore, isTrue);
      await browse.loadMore();

      expect(browse.state.movies, hasLength(23));
      expect(browse.state.feed.hasMore, isFalse);
    });

    test('the page size survives genre changes', () async {
      server
        ..on('Action', FakeYtsAnswer.movies(ids(1, 20)))
        ..on('Comedy', FakeYtsAnswer.movies(ids(50, 2)));
      final browse = sized();
      addTearDown(browse.close);

      await browse.load();
      await browse.selectGenre('Comedy');

      expect(browse.state.feed.pageSize, 20);
      expect(browse.state.feed.hasMore, isFalse);
    });
  });
}
