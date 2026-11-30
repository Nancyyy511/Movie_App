import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/features/home/presentation/cubit/home_cubit.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';

import '../../../../helpers/fake_yts_server.dart';

/// Home against the YTS API, through the PRODUCTION wiring:
/// HomeCubit -> use cases -> repository -> MovieRemoteDataSource
/// -> MovieApiService -> Dio (DioFactory) -> fake YTS server.
void main() {
  late FakeYtsServer server;
  late HomeCubit cubit;
  late List<HomeState> states;
  late StreamSubscription<HomeState> subscription;

  setUp(() {
    server = FakeYtsServer();
    final deps = AppDependencies.remote(dio: server.createDio());
    cubit = HomeCubit(
      getMovies: deps.getMovies,
      getMoviesByGenre: deps.getMoviesByGenre,
    );
    states = [];
    subscription = cubit.stream.listen(states.add);
  });

  tearDown(() async {
    await subscription.cancel();
    await cubit.close();
  });

  /// Configures page 1 of the four Home feeds.
  void serveHome({
    FakeYtsAnswer? featured,
    FakeYtsAnswer? action,
    FakeYtsAnswer? sciFi,
    FakeYtsAnswer? animation,
  }) {
    server
      ..on('featured', featured ?? FakeYtsAnswer.movies([1, 2, 3]))
      ..on('Action', action ?? FakeYtsAnswer.movies([10, 11]))
      ..on('Sci-Fi', sciFi ?? FakeYtsAnswer.movies([20, 21]))
      ..on('Animation', animation ?? FakeYtsAnswer.movies([30, 31]));
  }

  HomeLoaded loaded() => cubit.state as HomeLoaded;
  List<int> ids(List<Movie> movies) => [for (final m in movies) m.id];
  List<int> featuredIds() => ids(loaded().featured);
  List<int> sectionIds(String genre) => ids(loaded().section(genre)!.movies);
  Map<String, dynamic> queryOf(String request) =>
      server.requests[server.requestLog.indexOf(request)].queryParameters;

  const firstPages = ['featured/1', 'Action/1', 'Sci-Fi/1', 'Animation/1'];

  // ===========================================================================
  group('first load', () {
    test('starts all four requests concurrently, before any answer', () async {
      serveHome();
      server.gate = Completer<void>();

      final done = cubit.load();
      await pumpEventQueue();

      // Every request reached the "server" while none was answered yet.
      expect(server.requestLog, unorderedEquals(firstPages));
      expect(cubit.state, isA<HomeLoading>());

      server.gate!.complete();
      await done;
      expect(cubit.state, isA<HomeLoaded>());
    });

    test('featured + three genre rows load from the API, exactly 4 requests '
        'with the expected parameters', () async {
      serveHome();

      await cubit.load();

      expect(featuredIds(), [1, 2, 3]);
      expect(loaded().sections.map((s) => s.genre), HomeCubit.sectionGenres);
      expect(sectionIds('Action'), [10, 11]);
      expect(sectionIds('Sci-Fi'), [20, 21]);
      expect(sectionIds('Animation'), [30, 31]);
      expect(server.requestLog, unorderedEquals(firstPages));

      expect(queryOf('featured/1'), {
        'limit': GetMoviesUseCase.defaultLimit,
        'page': 1,
        'sort_by': 'like_count',
      });
      for (final genre in HomeCubit.sectionGenres) {
        expect(queryOf('$genre/1'), {'genre': genre, 'limit': 20, 'page': 1});
      }
    });

    test('API fields are mapped to Movie entities', () async {
      serveHome(
        featured: FakeYtsAnswer.movies([
          {
            'id': 7,
            'title': 'Avengers: Endgame',
            'year': 2019,
            'rating': 8.4,
            'runtime': 181,
            'genres': ['Action', 'Sci-Fi'],
            'summary': '',
            'description_full': 'Full description',
            'large_cover_image': null,
            'medium_cover_image': 'https://img.test/medium.jpg',
          },
          {'id': 8, 'rating': null, 'runtime': null, 'genres': null},
        ]),
      );

      await cubit.load();

      final movie = loaded().featured.first;
      expect(movie.id, 7);
      expect(movie.title, 'Avengers: Endgame');
      expect(movie.year, 2019);
      expect(movie.rating, 8.4);
      expect(movie.runtimeMinutes, 181);
      expect(movie.genres, ['Action', 'Sci-Fi']);
      expect(
        movie.posterUrl,
        'https://img.test/medium.jpg',
        reason: 'fallback',
      );
      expect(movie.summary, 'Full description', reason: 'fallback');
      expect(movie.backdropUrl, 'https://img.test/7-bg.jpg');

      final defaults = loaded().featured[1];
      expect(defaults.rating, 0);
      expect(defaults.runtimeMinutes, 0);
      expect(defaults.genres, isEmpty);
    });
  });

  // ===========================================================================
  group('empty responses', () {
    test('featured with no "movies" key -> HomeLoaded, empty carousel, '
        'no more featured pages', () async {
      serveHome(featured: FakeYtsAnswer.noMovies());

      await cubit.load();

      expect(loaded().featured, isEmpty);
      expect(loaded().featuredFeed.hasMore, isFalse);
      await cubit.loadMoreFeatured();
      expect(server.requestsOf('featured'), ['featured/1']);
    });

    test('an empty genre row is hidden; the other rows are intact', () async {
      serveHome(sciFi: FakeYtsAnswer.noMovies());

      await cubit.load();

      expect(loaded().sections.map((s) => s.genre), ['Action', 'Animation']);
      expect(sectionIds('Action'), [10, 11]);
      expect(sectionIds('Animation'), [30, 31]);
      expect(featuredIds(), [1, 2, 3]);
    });
  });

  // ===========================================================================
  group('API failures (all or nothing)', () {
    test('HTTP 500 on featured -> HomeError with the repository message, '
        'no partial HomeLoaded', () async {
      serveHome(featured: FakeYtsAnswer.httpError(500));

      await cubit.load();
      await pumpEventQueue();

      expect(cubit.state, isA<HomeError>());
      expect(
        (cubit.state as HomeError).message,
        'Could not load movies. Please try again.',
      );
      expect(states.whereType<HomeLoaded>(), isEmpty);
    });

    test('YTS "status": "error" (HTTP 200) on one row -> HomeError, '
        'no partial HomeLoaded', () async {
      serveHome(animation: FakeYtsAnswer.ytsError());

      await cubit.load();
      await pumpEventQueue();

      expect(cubit.state, isA<HomeError>());
      expect(states.whereType<HomeLoaded>(), isEmpty);
    });

    test('one malformed movie in one row fails the WHOLE Home (strict '
        'parsing + all-or-nothing: documented current behavior)', () async {
      serveHome(
        action: FakeYtsAnswer.movies([
          10,
          {'id': 11, 'title': null},
        ]),
      );

      await cubit.load();
      await pumpEventQueue();

      expect(cubit.state, isA<HomeError>());
      expect(states.whereType<HomeLoaded>(), isEmpty);
    });

    test('"Try Again" after a failure loads all four again', () async {
      serveHome(featured: FakeYtsAnswer.httpError());
      await cubit.load();
      expect(cubit.state, isA<HomeError>());

      serveHome();
      await cubit.load();

      expect(featuredIds(), [1, 2, 3]);
      expect(server.requestLog, hasLength(8));
      expect(server.requestsOf('featured'), ['featured/1', 'featured/1']);
    });
  });

  // ===========================================================================
  group('pagination', () {
    setUp(serveHome);

    test('loadMoreFeatured -> page 2 with the same limit and sort; appended; '
        'rows unchanged', () async {
      server.on('featured', FakeYtsAnswer.movies([4, 5]), page: 2);
      await cubit.load();

      await cubit.loadMoreFeatured();

      expect(queryOf('featured/2'), {
        'limit': GetMoviesUseCase.defaultLimit,
        'page': 2,
        'sort_by': 'like_count',
      });
      expect(featuredIds(), [1, 2, 3, 4, 5]);
      expect(loaded().featuredFeed.nextPage, 3);
      expect(sectionIds('Action'), [10, 11]);
    });

    test('loadMoreSection -> that genre\'s page 2 only', () async {
      server.on('Sci-Fi', FakeYtsAnswer.movies([22, 23]), page: 2);
      await cubit.load();

      await cubit.loadMoreSection('Sci-Fi');

      expect(queryOf('Sci-Fi/2'), {'genre': 'Sci-Fi', 'limit': 20, 'page': 2});
      expect(sectionIds('Sci-Fi'), [20, 21, 22, 23]);
      expect(sectionIds('Action'), [10, 11]);
      expect(featuredIds(), [1, 2, 3]);
    });

    test('an empty page ends the feed: no further requests', () async {
      server.on('Action', FakeYtsAnswer.noMovies(), page: 2);
      await cubit.load();

      await cubit.loadMoreSection('Action');
      await cubit.loadMoreSection('Action');

      expect(loaded().section('Action')!.feed.hasMore, isFalse);
      expect(sectionIds('Action'), [10, 11]);
      expect(server.requestsOf('Action'), ['Action/1', 'Action/2']);
    });

    test('a failed page keeps the movies; scrolling does not retry, '
        'retry asks for the SAME page', () async {
      server.on('featured', FakeYtsAnswer.httpError(), page: 2);
      await cubit.load();

      await cubit.loadMoreFeatured();
      expect(loaded().featuredFeed.loadMoreError, isNotNull);
      expect(featuredIds(), [1, 2, 3]);

      await cubit.loadMoreFeatured(); // scrolling again: blocked
      expect(server.requestsOf('featured'), ['featured/1', 'featured/2']);

      server.on('featured', FakeYtsAnswer.movies([4]), page: 2);
      await cubit.retryLoadMoreFeatured();

      expect(server.requestsOf('featured'), [
        'featured/1',
        'featured/2',
        'featured/2',
      ]);
      expect(featuredIds(), [1, 2, 3, 4]);
      expect(loaded().featuredFeed.loadMoreError, isNull);
    });

    test('a failed row page does not affect other feeds; retrySection '
        'recovers it', () async {
      server.on('Animation', FakeYtsAnswer.ytsError(), page: 2);
      await cubit.load();

      await cubit.loadMoreSection('Animation');
      expect(loaded().section('Animation')!.feed.loadMoreError, isNotNull);
      expect(loaded().section('Action')!.feed.loadMoreError, isNull);
      expect(loaded().featuredFeed.loadMoreError, isNull);

      server.on('Animation', FakeYtsAnswer.movies([32]), page: 2);
      await cubit.retryLoadMoreSection('Animation');
      expect(sectionIds('Animation'), [30, 31, 32]);
    });

    test('no duplicate requests: concurrent load-more calls for one feed '
        'send ONE request', () async {
      server
        ..on('featured', FakeYtsAnswer.movies([4]), page: 2)
        ..on('Action', FakeYtsAnswer.movies([12]), page: 2);
      await cubit.load();

      await Future.wait([
        cubit.loadMoreFeatured(),
        cubit.loadMoreFeatured(),
        cubit.loadMoreSection('Action'),
        cubit.loadMoreSection('Action'),
      ]);

      expect(server.requestLog, hasLength(6));
      expect(server.requestLog.take(4), unorderedEquals(firstPages));
      expect(server.requestLog.skip(4), ['featured/2', 'Action/2']);
      expect(featuredIds(), [1, 2, 3, 4]);
      expect(sectionIds('Action'), [10, 11, 12]);
    });
  });

  // ===========================================================================
  // Phase 6: optional page sizes (production passes 8 / 20 via AppRouter).
  group('page sizes (a short page ends its feed)', () {
    List<Object> ids(int from, int count) => [
      for (var i = 0; i < count; i++) from + i,
    ];

    HomeCubit sized() {
      final deps = AppDependencies.remote(dio: server.createDio());
      return HomeCubit(
        getMovies: deps.getMovies,
        getMoviesByGenre: deps.getMoviesByGenre,
        featuredPageSize: GetMoviesUseCase.defaultLimit, // 8
        sectionPageSize: 20,
      );
    }

    test('full pages continue; short pages end, per feed', () async {
      server
        ..on('featured', FakeYtsAnswer.movies(ids(1, 8))) // full (8)
        ..on('Action', FakeYtsAnswer.movies(ids(100, 20))) // full (20)
        ..on('Sci-Fi', FakeYtsAnswer.movies(ids(200, 7))) // short
        ..on('Animation', FakeYtsAnswer.movies(ids(300, 20)));
      final home = sized();
      addTearDown(home.close);

      await home.load();
      final state = home.state as HomeLoaded;

      expect(state.featuredFeed.hasMore, isTrue);
      expect(state.section('Action')!.feed.hasMore, isTrue);
      expect(state.section('Sci-Fi')!.feed.hasMore, isFalse);
      await home.loadMoreSection('Sci-Fi');
      expect(server.requestsOf('Sci-Fi'), ['Sci-Fi/1'], reason: 'ended');
    });

    test('featured: a short page 2 (< 8) ends the carousel', () async {
      server
        ..on('featured', FakeYtsAnswer.movies(ids(1, 8)))
        ..on('featured', FakeYtsAnswer.movies(ids(9, 3)), page: 2)
        ..on('Action', FakeYtsAnswer.movies([100]))
        ..on('Sci-Fi', FakeYtsAnswer.movies([200]))
        ..on('Animation', FakeYtsAnswer.movies([300]));
      final home = sized();
      addTearDown(home.close);
      await home.load();

      await home.loadMoreFeatured();
      await home.loadMoreFeatured();

      expect((home.state as HomeLoaded).featured, hasLength(11));
      expect(server.requestsOf('featured'), ['featured/1', 'featured/2']);
    });

    test('without page sizes (default): a short page keeps paging (as '
        'before)', () async {
      serveHome(); // featured [1, 2, 3]
      await cubit.load();

      expect(loaded().featuredFeed.hasMore, isTrue);
    });
  });
}
