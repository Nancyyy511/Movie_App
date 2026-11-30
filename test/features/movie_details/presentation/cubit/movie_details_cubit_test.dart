import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/movie_details/presentation/cubit/movie_details_cubit.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_state.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/entities/cast.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movie_details_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_similar_movies_usecase.dart';

/// One request that the TEST decides when (and how) to answer.
class _Request<T> {
  _Request(this.name);

  final String name;
  final _completer = Completer<T>();

  bool get isOpen => !_completer.isCompleted;
  void answer(T value) => _completer.complete(value);
  void fail() => _completer.completeError(Exception('network down'));

  @override
  String toString() => name;
}

/// A fake data source: every details / similar request stays open until
/// the test answers it, so slow and out-of-order answers are easy to test.
class _ControlledDataSource implements MovieDataSource {
  final details = <_Request<Movie>>[];
  final similar = <_Request<List<Movie>>>[];

  List<String> get log => [
    for (final r in [...details, ...similar]) r.name,
  ];

  @override
  Future<Movie> getMovieDetails(int movieId) {
    final request = _Request<Movie>('details:$movieId');
    details.add(request);
    return request._completer.future;
  }

  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit}) {
    final request = _Request<List<Movie>>('similar:$movieId');
    similar.add(request);
    return request._completer.future;
  }

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) =>
      throw UnimplementedError();
}

/// The movie as a LIST screen passes it (no cast, no screenshots).
Movie _listMovie(int id) => Movie(
  id: id,
  title: 'Movie $id',
  year: 2020,
  posterUrl: '',
  rating: 7,
  runtimeMinutes: 100,
  likes: 0,
  genres: const ['Action'],
  summary: 'List summary',
);

/// The same movie with FULL details.
Movie _fullMovie(
  int id, {
  String title = 'Full',
  String summary = 'Full summary',
}) => Movie(
  id: id,
  title: title,
  year: 2020,
  posterUrl: '',
  rating: 7,
  runtimeMinutes: 100,
  likes: 42,
  genres: const ['Action'],
  summary: summary,
  screenshots: const ['https://img.test/s1.jpg'],
  cast: const [Cast(name: 'Actor', character: 'Hero', imageUrl: '')],
);

List<Movie> _movies(List<int> ids) => [for (final id in ids) _listMovie(id)];

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late _ControlledDataSource source;
  late MovieDetailsCubit cubit;
  late List<MovieDetailsState> states;
  late StreamSubscription<MovieDetailsState> subscription;

  MovieDetailsCubit create(int id) {
    final repository = MovieRepositoryImpl(source);
    return MovieDetailsCubit(
      movie: _listMovie(id),
      getMovieDetails: GetMovieDetailsUseCase(repository),
      getSimilarMovies: GetSimilarMoviesUseCase(repository),
    );
  }

  setUp(() {
    source = _ControlledDataSource();
    cubit = create(7);
    states = [];
    subscription = cubit.stream.listen(states.add);
  });

  tearDown(() async {
    await subscription.cancel();
    await cubit.close();
  });

  MovieDetailsState current() => cubit.state;

  /// Starts load() and returns its future (requests are already sent).
  Future<void> startLoad() => cubit.load();

  // ===========================================================================
  group('first load', () {
    test('starts with the list movie, both parts loading', () {
      expect(current().movie.summary, 'List summary');
      expect(current().status, MovieDetailsStatus.loading);
      expect(current().similarStatus, MovieDetailsStatus.loading);
    });

    test('BOTH requests start before either completes (parallel)', () async {
      final done = startLoad();

      expect(source.log, ['details:7', 'similar:7']);
      expect(source.details.single.isOpen, isTrue);
      expect(source.similar.single.isOpen, isTrue);

      source.similar.single.answer(_movies([8, 9]));
      source.details.single.answer(_fullMovie(7));
      await done;

      expect(current().status, MovieDetailsStatus.loaded);
      expect(current().similarStatus, MovieDetailsStatus.loaded);
      expect(current().movie.likes, 42);
      expect(current().movie.cast, hasLength(1));
      expect([for (final m in current().similar) m.id], [8, 9]);
    });

    test('each part is shown as soon as IT arrives (similar first)', () async {
      final done = startLoad();

      source.similar.single.answer(_movies([8]));
      await _flush();
      expect(current().similarStatus, MovieDetailsStatus.loaded);
      expect(current().status, MovieDetailsStatus.loading);

      source.details.single.answer(_fullMovie(7));
      await done;
      expect(current().status, MovieDetailsStatus.loaded);
    });
  });

  // ===========================================================================
  group('partial failures', () {
    test('details OK + similar FAILS -> full details kept (cast, '
        'screenshots, likes), similar error', () async {
      final done = startLoad();
      source.details.single.answer(_fullMovie(7));
      source.similar.single.fail();
      await done;

      expect(current().status, MovieDetailsStatus.loaded);
      expect(current().errorMessage, isNull);
      expect(current().movie.cast, hasLength(1));
      expect(current().movie.screenshots, hasLength(1));
      expect(current().movie.likes, 42);
      expect(current().similarStatus, MovieDetailsStatus.failure);
      expect(current().similarErrorMessage, isNotEmpty);
    });

    test('similar OK + details FAILS -> similar kept, details error, the '
        'list movie still shown', () async {
      final done = startLoad();
      source.similar.single.answer(_movies([8, 9]));
      source.details.single.fail();
      await done;

      expect(current().similarStatus, MovieDetailsStatus.loaded);
      expect([for (final m in current().similar) m.id], [8, 9]);
      expect(current().similarErrorMessage, isNull);
      expect(current().status, MovieDetailsStatus.failure);
      expect(current().errorMessage, isNotEmpty);
      expect(current().movie.summary, 'List summary');
    });

    test('both fail -> both errors', () async {
      final done = startLoad();
      source.details.single.fail();
      source.similar.single.fail();
      await done;

      expect(current().status, MovieDetailsStatus.failure);
      expect(current().similarStatus, MovieDetailsStatus.failure);
    });
  });

  // ===========================================================================
  group('retry only the failed part', () {
    test('retrySimilar requests ONLY similar; details untouched', () async {
      final done = startLoad();
      source.details.single.answer(_fullMovie(7));
      source.similar.single.fail();
      await done;
      final detailsBefore = current().movie;

      final retry = cubit.retrySimilar();
      expect(source.log, ['details:7', 'similar:7', 'similar:7']);
      expect(current().similarStatus, MovieDetailsStatus.loading);
      expect(current().similarErrorMessage, isNull, reason: 'error cleared');
      source.similar.last.answer(_movies([8]));
      await retry;

      expect(current().similarStatus, MovieDetailsStatus.loaded);
      expect(identical(current().movie, detailsBefore), isTrue);
      expect(source.details, hasLength(1));
    });

    test('retryDetails requests ONLY details; similar untouched', () async {
      final done = startLoad();
      source.similar.single.answer(_movies([8]));
      source.details.single.fail();
      await done;

      final retry = cubit.retryDetails();
      expect(source.log, ['details:7', 'details:7', 'similar:7']);
      expect(current().status, MovieDetailsStatus.loading);
      expect(current().errorMessage, isNull, reason: 'error cleared');
      source.details.last.answer(_fullMovie(7));
      await retry;

      expect(current().status, MovieDetailsStatus.loaded);
      expect(current().movie.likes, 42);
      expect([for (final m in current().similar) m.id], [8]);
      expect(source.similar, hasLength(1));
    });

    test('a failed retry can be retried again', () async {
      final done = startLoad();
      source.details.single.answer(_fullMovie(7));
      source.similar.single.fail();
      await done;

      final first = cubit.retrySimilar();
      source.similar.last.fail();
      await first;
      expect(current().similarStatus, MovieDetailsStatus.failure);

      final second = cubit.retrySimilar();
      source.similar.last.answer(_movies([8]));
      await second;
      expect(current().similarStatus, MovieDetailsStatus.loaded);
      expect(source.similar, hasLength(3));
    });

    test(
      'retrying a part that SUCCEEDED (or is loading) sends nothing',
      () async {
        final done = startLoad();
        await cubit.retryDetails(); // loading
        await cubit.retrySimilar(); // loading
        expect(source.log, ['details:7', 'similar:7']);

        source.details.single.answer(_fullMovie(7));
        source.similar.single.answer(_movies([8]));
        await done;
        await cubit.retryDetails(); // loaded
        await cubit.retrySimilar(); // loaded

        expect(source.log, ['details:7', 'similar:7']);
      },
    );

    test('duplicate concurrent retries -> ONE request per part', () async {
      final done = startLoad();
      source.details.single.fail();
      source.similar.single.fail();
      await done;

      final retries = [
        cubit.retryDetails(),
        cubit.retryDetails(),
        cubit.retrySimilar(),
        cubit.retrySimilar(),
      ];
      expect(source.details, hasLength(2));
      expect(source.similar, hasLength(2));

      source.details.last.answer(_fullMovie(7));
      source.similar.last.answer(_movies([8]));
      await Future.wait(retries);
      expect(current().status, MovieDetailsStatus.loaded);
      expect(current().similarStatus, MovieDetailsStatus.loaded);
    });
  });

  // ===========================================================================
  group('stale responses (overlapping requests of the same part)', () {
    test(
      'an older load answered AFTER a newer one cannot overwrite it',
      () async {
        final first = startLoad();
        final second = startLoad();
        expect(source.details, hasLength(2));
        expect(source.similar, hasLength(2));

        source.details[1].answer(_fullMovie(7, title: 'Newer'));
        source.similar[1].answer(_movies([20]));
        await second;

        source.details[0].answer(_fullMovie(7, title: 'Older'));
        source.similar[0].answer(_movies([10]));
        await first;

        expect(current().movie.title, 'Newer');
        expect([for (final m in current().similar) m.id], [20]);
      },
    );

    test(
      'an older FAILURE arriving late does not replace newer data',
      () async {
        final first = startLoad();
        final second = startLoad();
        source.details[1].answer(_fullMovie(7, title: 'Newer'));
        source.similar[1].answer(_movies([20]));
        await second;

        source.details[0].fail();
        source.similar[0].fail();
        await first;

        expect(current().status, MovieDetailsStatus.loaded);
        expect(current().similarStatus, MovieDetailsStatus.loaded);
        expect(current().errorMessage, isNull);
      },
    );

    test(
      'one part\'s newer request never invalidates the other part',
      () async {
        final done = startLoad();
        source.details.single.fail();
        await _flush();

        // A details retry starts while the FIRST similar is still open.
        final retry = cubit.retryDetails();
        source.similar.single.answer(_movies([8])); // still valid
        source.details.last.answer(_fullMovie(7));
        await Future.wait([done, retry]);

        expect([for (final m in current().similar) m.id], [8]);
        expect(current().status, MovieDetailsStatus.loaded);
      },
    );
  });

  // ===========================================================================
  group('closing while requests are pending', () {
    for (final pending in ['details', 'similar', 'both']) {
      test('$pending pending -> no state after close()', () async {
        final done = startLoad();
        if (pending == 'similar') source.details.single.answer(_fullMovie(7));
        if (pending == 'details') source.similar.single.answer(_movies([8]));
        await _flush();
        await cubit.close();
        final emittedBefore = states.length;

        if (source.details.single.isOpen) source.details.single.fail();
        if (source.similar.single.isOpen) source.similar.single.fail();
        await expectLater(done, completes);
        await _flush();

        expect(states, hasLength(emittedBefore));
      });
    }

    test('retries after close() do nothing (no request, no error)', () async {
      final done = startLoad();
      source.details.single.fail();
      source.similar.single.fail();
      await done;
      await cubit.close();

      await cubit.retryDetails();
      await cubit.retrySimilar();
      await cubit.load();

      expect(source.log, ['details:7', 'similar:7']);
    });
  });

  // ===========================================================================
  group('invalid movie id (<= 0)', () {
    for (final id in [0, -1]) {
      test('id $id -> "Movie not found." in both parts, NO request', () async {
        final invalid = create(id);
        addTearDown(invalid.close);

        await invalid.load();
        await invalid.retryDetails();
        await invalid.retrySimilar();

        expect(source.log, isEmpty);
        expect(invalid.state.status, MovieDetailsStatus.failure);
        expect(invalid.state.similarStatus, MovieDetailsStatus.failure);
        expect(invalid.state.errorMessage, MovieDetailsCubit.notFoundMessage);
        expect(
          invalid.state.similarErrorMessage,
          MovieDetailsCubit.notFoundMessage,
        );
        expect(MovieDetailsCubit.notFoundMessage, 'Movie not found.');
      });
    }
  });

  // ===========================================================================
  group('MovieDetailsState.copyWith', () {
    test('keeps error messages unless passed; null clears them', () {
      final state = MovieDetailsState(
        movie: _listMovie(1),
        errorMessage: 'details error',
        similarErrorMessage: 'similar error',
      );

      final untouched = state.copyWith(status: MovieDetailsStatus.failure);
      expect(untouched.errorMessage, 'details error');
      expect(untouched.similarErrorMessage, 'similar error');

      final cleared = state.copyWith(errorMessage: null);
      expect(cleared.errorMessage, isNull);
      expect(cleared.similarErrorMessage, 'similar error');
    });
  });

  // ===========================================================================
  group('summary fallback', () {
    Future<void> loadWithDetails(Movie details) async {
      final done = startLoad();
      source.details.single.answer(details);
      source.similar.single.answer(_movies([8]));
      await done;
    }

    test('details with an EMPTY summary keep the list movie\'s summary; '
        'everything else comes from the details', () async {
      await loadWithDetails(_fullMovie(7, summary: ''));

      expect(current().status, MovieDetailsStatus.loaded);
      expect(current().movie.summary, 'List summary');
      expect(current().movie.title, 'Full');
      expect(current().movie.likes, 42);
      expect(current().movie.cast, hasLength(1));
      expect(current().movie.screenshots, hasLength(1));
    });

    test('a blank (whitespace-only) details summary also falls back', () async {
      await loadWithDetails(_fullMovie(7, summary: '   '));

      expect(current().movie.summary, 'List summary');
    });

    test('a NON-EMPTY details summary takes precedence', () async {
      await loadWithDetails(_fullMovie(7, summary: 'Full description'));

      expect(current().movie.summary, 'Full description');
    });
  });
}
