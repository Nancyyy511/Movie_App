import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_cubit.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_state.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';

import '../../../../helpers/fake_yts_server.dart';

/// Movie Details against the YTS API, through the PRODUCTION wiring:
/// MovieDetailsCubit -> use cases -> repository -> MovieRemoteDataSource
/// -> MovieApiService -> Dio -> fake YTS server.
void main() {
  const repositoryMessage = 'Could not load movies. Please try again.';

  late FakeYtsServer server;
  late MovieDetailsCubit cubit;

  /// The movie as a list screen passes it.
  const listMovie = Movie(
    id: 7,
    title: 'List title',
    year: 2020,
    posterUrl: '',
    rating: 7,
    runtimeMinutes: 100,
    likes: 0,
    genres: ['Action'],
    summary: 'List summary',
  );

  setUp(() {
    server = FakeYtsServer();
    final deps = AppDependencies.remote(dio: server.createDio());
    cubit = MovieDetailsCubit(
      movie: listMovie,
      getMovieDetails: deps.getMovieDetails,
      getSimilarMovies: deps.getSimilarMovies,
    );
  });

  tearDown(() => cubit.close());

  MovieDetailsState state() => cubit.state;
  List<int> similarIds() => [for (final m in state().similar) m.id];
  Map<String, dynamic> queryOf(String feed) =>
      server.requests[server.requestLog.indexOf('$feed/1')].queryParameters;

  /// A complete details movie, like movie_details.json sends it.
  Map<String, Object?> detailsJson({Object? cast = const _Unset()}) => {
    'id': 7,
    'title': 'The Matrix',
    'year': 1999,
    'rating': 8.7,
    'runtime': 136,
    'like_count': 1234,
    'genres': ['Action', 'Sci-Fi'],
    'summary': null, // details does not send "summary"...
    'description_full': 'A hacker learns the truth.', // ...but this
    'large_cover_image': 'https://img.test/cover.jpg',
    'background_image': 'https://img.test/bg.jpg',
    'large_screenshot_image1': 'https://img.test/s1-large.jpg',
    'medium_screenshot_image2': 'https://img.test/s2-medium.jpg',
    'large_screenshot_image3': 'https://img.test/s3-large.jpg',
    if (cast is! _Unset)
      'cast': cast
    else
      'cast': [
        {
          'name': 'Keanu Reeves',
          'character_name': 'Neo',
          'url_small_image': 'https://img.test/keanu.jpg',
        },
        {'name': 'Laurence Fishburne', 'character_name': 'Morpheus'},
      ],
  };

  void serve({FakeYtsAnswer? details, FakeYtsAnswer? similar}) {
    server
      ..on('details:7', details ?? FakeYtsAnswer.details(detailsJson()))
      ..on('suggestions:7', similar ?? FakeYtsAnswer.movies([8, 9, 10, 11]));
  }

  // ===========================================================================
  group('requests', () {
    test('exact parameters for both endpoints; one request each', () async {
      serve();

      await cubit.load();

      expect(
        server.requestLog,
        unorderedEquals(['details:7/1', 'suggestions:7/1']),
      );
      expect(queryOf('details:7'), {
        'movie_id': 7,
        'with_cast': true,
        'with_images': true,
      });
      expect(
        server.requests[server.requestLog.indexOf('details:7/1')].uri.path,
        endsWith('/movie_details.json'),
      );
      expect(queryOf('suggestions:7'), {'movie_id': 7});
      expect(
        server.requests[server.requestLog.indexOf('suggestions:7/1')].uri.path,
        endsWith('/movie_suggestions.json'),
      );
    });
  });

  // ===========================================================================
  group('parsing and mapping', () {
    test('details: cast, screenshots, likes, summary and the rest', () async {
      serve();

      await cubit.load();

      final movie = state().movie;
      expect(state().status, MovieDetailsStatus.loaded);
      expect(movie.title, 'The Matrix');
      expect(movie.year, 1999);
      expect(movie.rating, 8.7);
      expect(movie.runtimeMinutes, 136);
      expect(movie.likes, 1234);
      expect(movie.genres, ['Action', 'Sci-Fi']);
      expect(
        movie.summary,
        'A hacker learns the truth.',
        reason: 'description_full when summary is missing',
      );
      expect(movie.posterUrl, 'https://img.test/cover.jpg');
      expect(movie.backdropUrl, 'https://img.test/bg.jpg');
      expect(movie.screenshots, [
        'https://img.test/s1-large.jpg',
        'https://img.test/s2-medium.jpg', // medium when large is missing
        'https://img.test/s3-large.jpg',
      ]);
      expect(
        [for (final c in movie.cast) c.name],
        ['Keanu Reeves', 'Laurence Fishburne'],
      );
      expect(movie.cast.first.character, 'Neo');
      expect(movie.cast.first.imageUrl, 'https://img.test/keanu.jpg');
      expect(movie.cast.last.imageUrl, '', reason: 'no url_small_image');
    });

    test('similar: parsed and limited to 4 (the API may send more)', () async {
      serve(similar: FakeYtsAnswer.movies([8, 9, 10, 11, 12]));

      await cubit.load();

      expect(state().similarStatus, MovieDetailsStatus.loaded);
      expect(similarIds(), [8, 9, 10, 11]);
      expect(state().similar.first.title, 'Movie 8');
    });

    test('empty suggestions -> similar loaded with no movies', () async {
      serve(similar: FakeYtsAnswer.noMovies());

      await cubit.load();

      expect(state().similarStatus, MovieDetailsStatus.loaded);
      expect(state().similar, isEmpty);
      expect(state().status, MovieDetailsStatus.loaded);
    });

    test('missing "cast" key -> details loaded, no cast', () async {
      final json = detailsJson()..remove('cast');
      serve(details: FakeYtsAnswer.details(json));

      await cubit.load();

      expect(state().status, MovieDetailsStatus.loaded);
      expect(state().movie.cast, isEmpty);
      expect(state().movie.likes, 1234);
    });

    test('lenient cast names: missing / null name -> "" (details still '
        'load)', () async {
      serve(
        details: FakeYtsAnswer.details(
          detailsJson(
            cast: [
              {'character_name': 'Guard'},
              {'name': null, 'character_name': 'Agent'},
              {'name': 'Carrie-Anne Moss', 'character_name': 'Trinity'},
            ],
          ),
        ),
      );

      await cubit.load();

      expect(state().status, MovieDetailsStatus.loaded);
      expect(
        [for (final c in state().movie.cast) c.name],
        ['', '', 'Carrie-Anne Moss'],
      );
    });

    test('unknown movie id (YTS: "id": 0) -> details failure; similar '
        'unaffected', () async {
      serve(details: FakeYtsAnswer.details({'id': 0, 'title': null}));

      await cubit.load();

      expect(state().status, MovieDetailsStatus.failure);
      expect(state().errorMessage, repositoryMessage);
      expect(state().movie.title, 'List title', reason: 'list movie kept');
      expect(state().similarStatus, MovieDetailsStatus.loaded);
      expect(similarIds(), [8, 9, 10, 11]);
    });
  });

  // ===========================================================================
  group('errors, each endpoint independently', () {
    final errors = {
      'HTTP 500': FakeYtsAnswer.httpError,
      'YTS "status": "error"': FakeYtsAnswer.ytsError,
      'network error': FakeYtsAnswer.networkError,
    };

    for (final MapEntry(key: name, value: answer) in errors.entries) {
      test('details: $name -> details failure; similar loaded', () async {
        serve(details: answer());

        await cubit.load();

        expect(state().status, MovieDetailsStatus.failure);
        expect(state().errorMessage, repositoryMessage);
        expect(state().similarStatus, MovieDetailsStatus.loaded);
        expect(similarIds(), [8, 9, 10, 11]);
      });

      test('similar: $name -> similar failure; details loaded', () async {
        serve(similar: answer());

        await cubit.load();

        expect(state().similarStatus, MovieDetailsStatus.failure);
        expect(state().similarErrorMessage, repositoryMessage);
        expect(state().status, MovieDetailsStatus.loaded);
        expect(state().movie.cast, hasLength(2));
        expect(state().movie.screenshots, hasLength(3));
      });
    }

    test('details: malformed movie (title null) -> details failure; '
        'similar loaded', () async {
      serve(details: FakeYtsAnswer.details({'id': 7, 'title': null}));

      await cubit.load();

      expect(state().status, MovieDetailsStatus.failure);
      expect(state().similarStatus, MovieDetailsStatus.loaded);
    });

    test('similar: one malformed suggestion -> similar failure; details '
        'loaded', () async {
      serve(
        similar: FakeYtsAnswer.movies([
          8,
          {'id': 9, 'title': null},
        ]),
      );

      await cubit.load();

      expect(state().similarStatus, MovieDetailsStatus.failure);
      expect(state().status, MovieDetailsStatus.loaded);
      expect(state().movie.likes, 1234);
    });
  });

  // ===========================================================================
  group('retry over HTTP', () {
    test('retrySimilar sends ONLY the suggestions request again', () async {
      serve(similar: FakeYtsAnswer.networkError());
      await cubit.load();

      server.on('suggestions:7', FakeYtsAnswer.movies([8]));
      await cubit.retrySimilar();

      expect(state().similarStatus, MovieDetailsStatus.loaded);
      expect(server.requestsOf('details:7'), ['details:7/1']);
      expect(server.requestsOf('suggestions:7'), [
        'suggestions:7/1',
        'suggestions:7/1',
      ]);
    });

    test('retryDetails sends ONLY the details request again', () async {
      serve(details: FakeYtsAnswer.httpError());
      await cubit.load();

      server.on('details:7', FakeYtsAnswer.details(detailsJson()));
      await cubit.retryDetails();

      expect(state().status, MovieDetailsStatus.loaded);
      expect(state().movie.title, 'The Matrix');
      expect(server.requestsOf('details:7'), ['details:7/1', 'details:7/1']);
      expect(server.requestsOf('suggestions:7'), ['suggestions:7/1']);
    });
  });
}

/// Marks "use the default cast" in detailsJson (null means JSON null).
class _Unset {
  const _Unset();
}
