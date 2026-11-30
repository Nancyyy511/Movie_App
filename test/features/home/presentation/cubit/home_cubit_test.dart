import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/home/presentation/cubit/home_cubit.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';

/// One request that the TEST decides when (and how) to answer.
/// [feed] is "featured" for getMovies, otherwise the genre.
class _Request {
  _Request(this.feed, this.page, {this.limit});

  final String feed;
  final int page;
  final int? limit;
  final _completer = Completer<List<Movie>>();

  bool get isOpen => !_completer.isCompleted;

  void answer(List<int> ids) => _completer.complete(_movies(ids));
  void fail() => _completer.completeError(Exception('network down'));

  @override
  String toString() => '$feed/$page';
}

/// A fake data source: no network, every request stays open until the test
/// answers it, so slow and out-of-order answers are easy to test.
class _ControlledDataSource implements MovieDataSource {
  final requests = <_Request>[];

  _Request get last => requests.last;

  /// The oldest request that has not been answered yet.
  _Request get firstOpen => requests.firstWhere((r) => r.isOpen);

  /// The latest request of [feed].
  _Request lastOf(String feed) => requests.lastWhere((r) => r.feed == feed);

  Future<List<Movie>> _add(_Request request) {
    requests.add(request);
    return request._completer.future;
  }

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) =>
      _add(_Request('featured', page, limit: limit));

  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) =>
      _add(_Request(genre, page));

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) =>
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

/// Lets the cubit run until it is waiting for the next request.
Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late _ControlledDataSource source;
  late HomeCubit cubit;

  setUp(() {
    source = _ControlledDataSource();
    // Real use cases + repository: a failing request becomes a Failure.
    final repository = MovieRepositoryImpl(source);
    cubit = HomeCubit(
      getMovies: GetMoviesUseCase(repository),
      getMoviesByGenre: GetMoviesByGenreUseCase(repository),
    );
  });

  tearDown(() => cubit.close());

  HomeLoaded loaded() => cubit.state as HomeLoaded;
  List<int> idsOf(List<Movie> movies) => [for (final m in movies) m.id];
  List<int> featuredIds() => idsOf(loaded().featured);
  List<int> sectionIds(String genre) => idsOf(loaded().section(genre)!.movies);
  List<String> requested() => [for (final r in source.requests) '$r'];

  /// Starts load() and returns its 4 page-1 requests (featured, Action,
  /// Sci-Fi, Animation). The load starts them all at once, synchronously,
  /// so they are the 4 newest requests (older load-more requests may still
  /// be open).
  ({Future<void> done, List<_Request> requests}) startLoad() {
    final done = cubit.load();
    final all = source.requests;
    return (done: done, requests: all.sublist(all.length - 4));
  }

  /// Answers the 4 page-1 requests of one load (in any order: the load
  /// waits for all of them).
  void answerLoad(
    List<_Request> requests, {
    List<int> featured = const [1, 2],
    List<int> action = const [10, 11],
    List<int> sciFi = const [20, 21],
    List<int> animation = const [30, 31],
  }) {
    final answers = [featured, action, sciFi, animation];
    for (var i = 0; i < 4; i++) {
      requests[i].answer(answers[i]);
    }
  }

  /// Runs load() and answers page 1 of every feed.
  Future<void> loadHome({
    List<int> featured = const [1, 2],
    List<int> action = const [10, 11],
    List<int> sciFi = const [20, 21],
    List<int> animation = const [30, 31],
  }) async {
    final load = startLoad();
    answerLoad(
      load.requests,
      featured: featured,
      action: action,
      sciFi: sciFi,
      animation: animation,
    );
    await load.done;
  }

  /// Answers the open request of [feed] with [ids].
  void answerFeed(String feed, List<int> ids) =>
      source.lastOf(feed).answer(ids);

  /// Calls [loadMore] and answers its request with [ids].
  Future<void> loadMoreWith(
    Future<void> Function() loadMore,
    String feed,
    List<int> ids,
  ) async {
    final done = loadMore();
    answerFeed(feed, ids);
    await done;
  }

  // ===========================================================================
  group('initial loading', () {
    test('starts in HomeLoading', () {
      expect(cubit.state, isA<HomeLoading>());
    });

    test('page 1 of all four feeds starts at once (parallel)', () async {
      final done = cubit.load();
      // All four requests exist before ANY answer: they run concurrently.
      expect(requested(), [
        'featured/1',
        'Action/1',
        'Sci-Fi/1',
        'Animation/1',
      ], reason: 'parallel, not sequential');
      expect(cubit.state, isA<HomeLoading>());

      // Answers arrive in reverse order; each goes to its own feed.
      source.lastOf('Animation').answer([30, 31]);
      source.lastOf('Sci-Fi').answer([20, 21]);
      await _flush();
      expect(cubit.state, isA<HomeLoading>(), reason: 'waits for ALL four');
      source.lastOf('Action').answer([10, 11]);
      source.lastOf('featured').answer([1, 2]);
      await done;

      expect(requested(), [
        'featured/1',
        'Action/1',
        'Sci-Fi/1',
        'Animation/1',
      ]);
      expect(featuredIds(), [1, 2]);
      expect(loaded().sections.map((s) => s.genre), HomeCubit.sectionGenres);
      expect(sectionIds('Action'), [10, 11]);
      expect(sectionIds('Sci-Fi'), [20, 21]);
      expect(sectionIds('Animation'), [30, 31]);
      expect(loaded().featuredFeed.nextPage, 2);
      for (final section in loaded().sections) {
        expect(section.feed.nextPage, 2);
        expect(section.feed.hasMore, isTrue);
      }
    });

    test('featured uses GetMoviesUseCase.defaultLimit on every page', () async {
      await loadHome();
      await loadMoreWith(cubit.loadMoreFeatured, 'featured', [3]);

      final featuredRequests = source.requests.where(
        (r) => r.feed == 'featured',
      );
      expect(
        [for (final r in featuredRequests) r.limit],
        [GetMoviesUseCase.defaultLimit, GetMoviesUseCase.defaultLimit],
      );
      expect([for (final r in featuredRequests) r.page], [1, 2]);
    });

    test('empty featured page 1 -> HomeLoaded with no featured movies '
        '(the screen shows its empty message), no more pages', () async {
      await loadHome(featured: []);

      expect(loaded().featured, isEmpty);
      expect(loaded().featuredFeed.hasMore, isFalse);
      await cubit.loadMoreFeatured();
      expect(requested().where((r) => r.startsWith('featured')), [
        'featured/1',
      ]);
    });

    test('an empty row is hidden (as before) and cannot load more', () async {
      await loadHome(sciFi: []);

      expect(loaded().sections.map((s) => s.genre), ['Action', 'Animation']);
      expect(loaded().section('Sci-Fi'), isNull);

      await cubit.loadMoreSection('Sci-Fi');
      expect(requested(), hasLength(4), reason: 'no request for a hidden row');
    });

    test('featured failure -> HomeError at once, even with rows still '
        'running; their late answers never emit HomeLoaded', () async {
      final states = <HomeState>[];
      final sub = cubit.stream.listen(states.add);
      final load = startLoad();

      load.requests[0].fail(); // featured
      await load.done;
      expect(cubit.state, isA<HomeError>());
      expect((cubit.state as HomeError).message, isNotEmpty);

      // The rows answer AFTER the error: nothing changes.
      for (final row in load.requests.sublist(1)) {
        row.answer([10]);
      }
      await _flush();
      await sub.cancel();

      expect(cubit.state, isA<HomeError>());
      expect(states.whereType<HomeLoaded>(), isEmpty, reason: 'no partial');
      expect(requested(), [
        'featured/1',
        'Action/1',
        'Sci-Fi/1',
        'Animation/1',
      ]);
    });

    for (final (index, genre) in HomeCubit.sectionGenres.indexed) {
      test('a $genre row failure -> HomeError, never a partial HomeLoaded '
          '(the other three succeed)', () async {
        final states = <HomeState>[];
        final sub = cubit.stream.listen(states.add);
        final load = startLoad();

        for (var i = 0; i < 4; i++) {
          if (i == index + 1) continue;
          load.requests[i].answer([i * 10 + 1]);
        }
        await _flush();
        expect(cubit.state, isA<HomeLoading>());
        load.requests[index + 1].fail();
        await load.done;
        await _flush();
        await sub.cancel();

        expect(cubit.state, isA<HomeError>());
        expect(states.whereType<HomeLoaded>(), isEmpty);
      });
    }

    test('"Try Again" (load) after an error loads everything again', () async {
      final failed = cubit.load();
      source.firstOpen.fail();
      await failed;

      await loadHome();

      expect(cubit.state, isA<HomeLoaded>());
      expect(requested().first, 'featured/1');
      expect(requested().where((r) => r == 'featured/1'), hasLength(2));
    });

    test('no load-more request while HomeLoading or HomeError', () async {
      const firstPages = ['featured/1', 'Action/1', 'Sci-Fi/1', 'Animation/1'];
      final pending = cubit.load();
      await cubit.loadMoreFeatured();
      await cubit.loadMoreSection('Action');
      expect(requested(), firstPages);

      source.firstOpen.fail();
      await pending;
      await cubit.loadMoreFeatured();
      await cubit.retryLoadMoreSection('Action');
      expect(requested(), firstPages);
    });
  });

  // ===========================================================================
  group('independent pagination', () {
    test('featured page 2 appends; rows unchanged', () async {
      await loadHome();
      final before = loaded();

      await loadMoreWith(cubit.loadMoreFeatured, 'featured', [3, 4]);

      expect(source.last.toString(), 'featured/2');
      expect(featuredIds(), [1, 2, 3, 4]);
      expect(loaded().featuredFeed.nextPage, 3);
      for (var i = 0; i < before.sections.length; i++) {
        expect(loaded().sections[i], same(before.sections[i]));
      }
    });

    for (final (genre, page1, page2) in [
      ('Action', [10, 11], [12, 13]),
      ('Sci-Fi', [20, 21], [22, 23]),
      ('Animation', [30, 31], [32, 33]),
    ]) {
      test('$genre page 2 appends; the other feeds unchanged', () async {
        await loadHome();
        final before = loaded();

        await loadMoreWith(() => cubit.loadMoreSection(genre), genre, page2);

        expect(source.last.toString(), '$genre/2');
        expect(sectionIds(genre), [...page1, ...page2]);
        expect(loaded().section(genre)!.feed.nextPage, 3);
        expect(loaded().featuredFeed, same(before.featuredFeed));
        for (final other in HomeCubit.sectionGenres.where((g) => g != genre)) {
          expect(loaded().section(other), same(before.section(other)));
        }
      });
    }

    test('each feed counts its own pages', () async {
      await loadHome();
      await loadMoreWith(cubit.loadMoreFeatured, 'featured', [3]);
      await loadMoreWith(cubit.loadMoreFeatured, 'featured', [4]);
      await loadMoreWith(() => cubit.loadMoreSection('Action'), 'Action', [12]);

      expect(requested().skip(4), ['featured/2', 'featured/3', 'Action/2']);
      expect(loaded().featuredFeed.nextPage, 4);
      expect(loaded().section('Action')!.feed.nextPage, 3);
      expect(loaded().section('Sci-Fi')!.feed.nextPage, 2);
      expect(loaded().section('Animation')!.feed.nextPage, 2);
    });

    test(
      'each feed reaches its own end; an empty page stops only that feed',
      () async {
        await loadHome();
        await loadMoreWith(() => cubit.loadMoreSection('Action'), 'Action', []);

        expect(loaded().section('Action')!.feed.hasMore, isFalse);
        expect(loaded().featuredFeed.hasMore, isTrue);
        expect(loaded().section('Sci-Fi')!.feed.hasMore, isTrue);

        await cubit.loadMoreSection('Action'); // ended: no request
        expect(requested().skip(4), ['Action/2']);

        await loadMoreWith(cubit.loadMoreFeatured, 'featured', []);
        expect(loaded().featuredFeed.hasMore, isFalse);
        await cubit.loadMoreFeatured(); // ended: no request

        await loadMoreWith(() => cubit.loadMoreSection('Sci-Fi'), 'Sci-Fi', [
          22,
        ]);
        expect(requested().skip(4), ['Action/2', 'featured/2', 'Sci-Fi/2']);
        expect(sectionIds('Action'), [
          10,
          11,
        ], reason: 'movies kept at the end');
      },
    );

    test('duplicate ids are handled by PagedMovies', () async {
      await loadHome();
      await loadMoreWith(cubit.loadMoreFeatured, 'featured', [2, 3, 3]);
      await loadMoreWith(() => cubit.loadMoreSection('Action'), 'Action', [
        11,
        12,
      ]);

      expect(featuredIds(), [1, 2, 3]);
      expect(sectionIds('Action'), [10, 11, 12]);
    });

    test('quick repeated calls for one feed -> ONE request', () async {
      await loadHome();

      final calls = [
        cubit.loadMoreFeatured(),
        cubit.loadMoreFeatured(),
        cubit.loadMoreSection('Action'),
        cubit.loadMoreSection('Action'),
        cubit.loadMoreSection('Action'),
      ];
      expect(requested().skip(4), ['featured/2', 'Action/2']);
      expect(loaded().featuredFeed.isLoadingMore, isTrue);
      expect(loaded().section('Action')!.feed.isLoadingMore, isTrue);

      answerFeed('featured', [3]);
      answerFeed('Action', [12]);
      await Future.wait(calls);

      expect(featuredIds(), [1, 2, 3]);
      expect(sectionIds('Action'), [10, 11, 12]);
    });

    test('feeds load at the same time; answers in any order apply to their '
        'own feed only', () async {
      await loadHome();

      final featured = cubit.loadMoreFeatured();
      final action = cubit.loadMoreSection('Action');
      final animation = cubit.loadMoreSection('Animation');
      expect(requested().skip(4), [
        'featured/2',
        'Action/2',
        'Animation/2',
      ], reason: 'a loading feed does not block the others');

      answerFeed('Animation', [32]); // reverse order
      await animation;
      answerFeed('Action', [12]);
      await action;
      answerFeed('featured', [3]);
      await featured;

      expect(featuredIds(), [1, 2, 3]);
      expect(sectionIds('Action'), [10, 11, 12]);
      expect(sectionIds('Sci-Fi'), [20, 21], reason: 'untouched');
      expect(sectionIds('Animation'), [30, 31, 32]);
      expect(loaded().featuredFeed.isLoadingMore, isFalse);
      expect(loaded().section('Action')!.feed.isLoadingMore, isFalse);
    });

    test(
      'while one feed loads, the others stay exactly as they were',
      () async {
        await loadHome();
        final before = loaded();

        final action = cubit.loadMoreSection('Action');

        expect(loaded().featuredFeed, same(before.featuredFeed));
        expect(loaded().section('Sci-Fi'), same(before.section('Sci-Fi')));
        expect(
          loaded().section('Animation'),
          same(before.section('Animation')),
        );

        answerFeed('Action', [12]);
        await action;
      },
    );

    test('sections keep their order after updates', () async {
      await loadHome();
      await loadMoreWith(() => cubit.loadMoreSection('Sci-Fi'), 'Sci-Fi', [22]);
      expect(loaded().sections.map((s) => s.genre), HomeCubit.sectionGenres);
    });
  });

  // ===========================================================================
  group('load-more failure and retry', () {
    Future<void> failActionPage2() async {
      await loadHome();
      final done = cubit.loadMoreSection('Action');
      source.lastOf('Action').fail();
      await done;
    }

    test('failure keeps the movies and nextPage; Home stays loaded', () async {
      await failActionPage2();

      final action = loaded().section('Action')!.feed;
      expect(cubit.state, isA<HomeLoaded>());
      expect(idsOf(action.movies), [10, 11]);
      expect(action.nextPage, 2);
      expect(action.loadMoreError, isNotEmpty);
      expect(action.isLoadingMore, isFalse);
    });

    test('a failed feed does not affect the other feeds', () async {
      await loadHome();
      final before = loaded();
      final action = cubit.loadMoreSection('Action');
      final featured = cubit.loadMoreFeatured();

      source.lastOf('Action').fail();
      await action;
      answerFeed('featured', [3]);
      await featured;

      expect(loaded().section('Action')!.feed.loadMoreError, isNotEmpty);
      expect(featuredIds(), [1, 2, 3]);
      expect(loaded().featuredFeed.loadMoreError, isNull);
      expect(loaded().section('Sci-Fi'), same(before.section('Sci-Fi')));

      // Another row still loads more normally.
      await loadMoreWith(() => cubit.loadMoreSection('Sci-Fi'), 'Sci-Fi', [22]);
      expect(sectionIds('Sci-Fi'), [20, 21, 22]);
    });

    test('after a failure, scrolling (loadMore) does not retry', () async {
      await failActionPage2();

      await cubit.loadMoreSection('Action');
      expect(requested().skip(4), ['Action/2']);
    });

    test(
      'retry requests the SAME page and clears the error while loading',
      () async {
        await failActionPage2();

        final done = cubit.retryLoadMoreSection('Action');
        expect(requested().skip(4), ['Action/2', 'Action/2']);
        final loading = loaded().section('Action')!.feed;
        expect(loading.loadMoreError, isNull, reason: 'cleared');
        expect(loading.isLoadingMore, isTrue);

        answerFeed('Action', [12]);
        await done;

        expect(sectionIds('Action'), [10, 11, 12]);
        expect(loaded().section('Action')!.feed.nextPage, 3);
      },
    );

    test('repeated failures can be retried; movies always kept', () async {
      await failActionPage2();

      final retry1 = cubit.retryLoadMoreSection('Action');
      source.lastOf('Action').fail();
      await retry1;
      expect(sectionIds('Action'), [10, 11]);
      expect(loaded().section('Action')!.feed.nextPage, 2);

      final retry2 = cubit.retryLoadMoreSection('Action');
      answerFeed('Action', [12]);
      await retry2;

      expect(requested().skip(4), ['Action/2', 'Action/2', 'Action/2']);
      expect(sectionIds('Action'), [10, 11, 12]);
    });

    test(
      'featured: failure keeps movies; retry requests the same page',
      () async {
        await loadHome();
        final failed = cubit.loadMoreFeatured();
        source.lastOf('featured').fail();
        await failed;
        expect(featuredIds(), [1, 2]);
        expect(loaded().featuredFeed.nextPage, 2);

        final retry = cubit.retryLoadMoreFeatured();
        expect(loaded().featuredFeed.loadMoreError, isNull);
        answerFeed('featured', [3]);
        await retry;

        expect(requested().skip(4), ['featured/2', 'featured/2']);
        expect(featuredIds(), [1, 2, 3]);
      },
    );

    test('retry does nothing without a failure, or for another feed', () async {
      await failActionPage2();

      await cubit.retryLoadMoreFeatured(); // featured has no error
      await cubit.retryLoadMoreSection('Sci-Fi'); // nor Sci-Fi
      await cubit.retryLoadMoreSection('Unknown'); // no such row
      expect(requested().skip(4), ['Action/2']);
    });

    test('no duplicate retry while the retry is running', () async {
      await failActionPage2();

      final calls = [
        cubit.retryLoadMoreSection('Action'),
        cubit.retryLoadMoreSection('Action'),
        cubit.loadMoreSection('Action'),
      ];
      expect(requested().skip(4), ['Action/2', 'Action/2']);

      answerFeed('Action', [12]);
      await Future.wait(calls);
      expect(sectionIds('Action'), [10, 11, 12]);
    });
  });

  // ===========================================================================
  group('stale responses and lifecycle', () {
    test('an older Home load answered late is ignored', () async {
      final first = startLoad();
      final second = startLoad();
      expect(requested(), hasLength(8), reason: 'two parallel loads');

      // The OLD load completes fully while the new one is still running...
      answerLoad(
        first.requests,
        featured: [99],
        action: [98],
        sciFi: [97],
        animation: [96],
      );
      await first.done;
      expect(cubit.state, isA<HomeLoading>(), reason: '...and is dropped');

      answerLoad(
        second.requests,
        featured: [1],
        action: [10],
        sciFi: [20],
        animation: [30],
      );
      await second.done;
      expect(featuredIds(), [1]);
      expect(sectionIds('Action'), [10]);
      expect(sectionIds('Animation'), [30]);
    });

    test('an older Home load answered AFTER the newer one cannot overwrite '
        'it', () async {
      final first = startLoad();
      final second = startLoad();

      answerLoad(second.requests, featured: [1], action: [10]);
      await second.done;
      answerLoad(first.requests, featured: [99], action: [98]);
      await first.done;

      expect(featuredIds(), [1]);
      expect(sectionIds('Action'), [10]);
    });

    test('an older Home load FAILING late is ignored', () async {
      final first = startLoad();
      final second = startLoad();

      answerLoad(second.requests, featured: [1]);
      await second.done;

      first.requests[0].fail();
      await first.done;

      expect(cubit.state, isA<HomeLoaded>());
      expect(featuredIds(), [1]);
    });

    test('an old load-more answer cannot append after a Home reload', () async {
      await loadHome();
      final oldAction = cubit.loadMoreSection('Action');
      final oldFeatured = cubit.loadMoreFeatured();
      final oldActionRequest = source.lastOf('Action');
      final oldFeaturedRequest = source.lastOf('featured');

      // Reload Home (e.g. "Try Again" / pull to refresh).
      await loadHome(featured: [1], action: [10], sciFi: [20], animation: [30]);

      oldActionRequest.answer([12, 13]);
      oldFeaturedRequest.answer([3]);
      await Future.wait([oldAction, oldFeatured]);

      expect(featuredIds(), [1]);
      expect(sectionIds('Action'), [10]);
      expect(loaded().section('Action')!.feed.nextPage, 2);
      expect(loaded().section('Action')!.feed.isLoadingMore, isFalse);
      expect(loaded().featuredFeed.isLoadingMore, isFalse);
    });

    test('an old load-more FAILURE is ignored after a Home reload', () async {
      await loadHome();
      final oldAction = cubit.loadMoreSection('Action');
      final oldActionRequest = source.lastOf('Action');

      await loadHome(action: [10]);
      oldActionRequest.fail();
      await oldAction;

      final action = loaded().section('Action')!.feed;
      expect(action.loadMoreError, isNull);
      expect(action.canLoadMore, isTrue);
    });

    test('a load-more answer arriving DURING a reload is ignored', () async {
      await loadHome();
      final oldAction = cubit.loadMoreSection('Action');
      final oldActionRequest = source.lastOf('Action');
      final reload = startLoad(); // HomeLoading now

      oldActionRequest.answer([12]);
      await oldAction;
      expect(cubit.state, isA<HomeLoading>());

      answerLoad(
        reload.requests,
        featured: [1],
        action: [10],
        sciFi: [20],
        animation: [30],
      );
      await reload.done;
      expect(sectionIds('Action'), [10]);
    });

    test(
      'one feed\'s request never invalidates another feed\'s request',
      () async {
        await loadHome();

        final featured = cubit.loadMoreFeatured();
        // Several requests of other feeds start and finish meanwhile.
        await loadMoreWith(() => cubit.loadMoreSection('Action'), 'Action', [
          12,
        ]);
        final sciFi = cubit.loadMoreSection('Sci-Fi');
        source.lastOf('Sci-Fi').fail();
        await sciFi;
        await loadMoreWith(
          () => cubit.retryLoadMoreSection('Sci-Fi'),
          'Sci-Fi',
          [22],
        );

        answerFeed('featured', [3]); // still valid
        await featured;

        expect(featuredIds(), [1, 2, 3]);
        expect(sectionIds('Action'), [10, 11, 12]);
        expect(sectionIds('Sci-Fi'), [20, 21, 22]);
      },
    );

    test(
      'closing while the initial load is pending: no emit after close',
      () async {
        final done = cubit.load();
        await cubit.close();

        for (final request in source.requests) {
          request.answer([1]);
        }
        await expectLater(done, completes);
        expect(requested(), [
          'featured/1',
          'Action/1',
          'Sci-Fi/1',
          'Animation/1',
        ], reason: 'no request after close');
      },
    );

    test(
      'closing while load-more requests are pending: no emit after close',
      () async {
        await loadHome();
        final featured = cubit.loadMoreFeatured();
        final action = cubit.loadMoreSection('Action');
        await cubit.close();

        answerFeed('featured', [3]);
        source.lastOf('Action').fail();
        await expectLater(Future.wait([featured, action]), completes);
      },
    );
  });
}
