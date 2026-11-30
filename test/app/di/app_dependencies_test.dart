import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/error/failure.dart';
import 'package:movie/core/network/dio_factory.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';

import '../../helpers/fake_http_adapter.dart';

/// AppDependencies wiring: which movie data source each configuration uses.
/// No real network: the remote configuration runs against a fake adapter.
void main() {
  /// One valid YTS movie object (list / suggestions item shape).
  String movieJson(int id) =>
      '{"id":$id,"title":"Movie $id","year":2020,"rating":7.5,'
      '"runtime":100,"genres":["Action"],"summary":"Summary $id",'
      '"medium_cover_image":"https://img.test/$id.jpg"}';

  String listBody(List<int> ids) =>
      '{"status":"ok","status_message":"Query was successful",'
      '"data":{"movie_count":1000,"limit":20,"page_number":1,'
      '"movies":[${ids.map(movieJson).join(',')}]}}';

  String detailsBody(int id) =>
      '{"status":"ok","status_message":"Query was successful",'
      '"data":{"movie":${movieJson(id)}}}';

  /// A distinct base URL, so a request proves it used OUR Dio's options.
  const fakeBaseUrl = 'https://fake.test/api/v2/';

  group('AppDependencies() default', () {
    test('uses MovieSampleDataSource (sample movies, no network)', () async {
      final deps = AppDependencies();

      final movies = await deps.getMovies(limit: 3);

      expect(
        movies.map((m) => m.id),
        MovieSampleDataSource.movies.take(3).map((m) => m.id),
      );
    });
  });

  group('AppDependencies.remote(dio:)', () {
    late FakeHttpAdapter adapter;
    late Dio dio;
    late List<RequestOptions> intercepted;
    late AppDependencies deps;

    setUp(() {
      adapter = FakeHttpAdapter((options) async {
        final path = options.uri.path;
        final body = path.endsWith('movie_details.json')
            ? detailsBody(
                int.parse(options.queryParameters['movie_id']!.toString()),
              )
            : listBody(const [1, 2, 3]);
        return ResponseBody.fromString(
          body,
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      intercepted = [];
      dio = DioFactory.create(baseUrl: fakeBaseUrl, enableLogging: false)
        ..httpClientAdapter = adapter
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              intercepted.add(options);
              handler.next(options);
            },
          ),
        );
      deps = AppDependencies.remote(dio: dio);
    });

    test('use case -> repository -> remote source -> fake adapter', () async {
      final movies = await deps.getMovies(limit: 3);

      final sent = adapter.lastRequest!;
      expect(sent.uri.host, 'fake.test');
      expect(sent.uri.path, '/api/v2/list_movies.json');
      expect(sent.queryParameters['limit'], 3);
      expect(sent.queryParameters['sort_by'], 'like_count');
      // Parsed from the fake API, not the sample data.
      expect(movies.map((m) => m.id), [1, 2, 3]);
      expect(movies.first.title, 'Movie 1');
    });

    test(
      'the injected Dio is used as is (not replaced or reconfigured)',
      () async {
        await deps.getMovies(limit: 3);

        // Our interceptor saw the request -> it went through OUR Dio.
        expect(intercepted, hasLength(1));
        // The adapter and options of our Dio are untouched.
        expect(identical(dio.httpClientAdapter, adapter), isTrue);
        expect(dio.options.baseUrl, fakeBaseUrl);
      },
    );

    test('all five movie use cases share the same remote source', () async {
      await deps.getMovies(limit: 3);
      await deps.searchMovies('matrix');
      await deps.getMoviesByGenre('Action');
      await deps.getMovieDetails(7);
      await deps.getSimilarMovies(7);

      expect(intercepted.map((o) => o.uri.path.split('/').last), [
        'list_movies.json',
        'list_movies.json',
        'list_movies.json',
        'movie_details.json',
        'movie_suggestions.json',
      ]);
      expect(intercepted[1].queryParameters['query_term'], 'matrix');
      expect(intercepted[2].queryParameters['genre'], 'Action');
      expect(intercepted[3].queryParameters['movie_id'], 7);
      expect(intercepted[4].queryParameters['movie_id'], 7);
    });

    test(
      'API errors reach the use case as a Failure (repository in chain)',
      () async {
        dio.httpClientAdapter = FakeHttpAdapter.respond('{}', 500);

        await expectLater(deps.getMovies(limit: 3), throwsA(isA<Failure>()));
      },
    );

    test('without Firebase: profile reports "not available", Library stays '
        'local (no requests)', () async {
      // remote() without `firebase: true` (web/desktop): no profile storage
      // is faked; it fails clearly instead.
      await expectLater(deps.getProfile('u1'), throwsA(isA<Failure>()));
      final movie = MovieSampleDataSource.movies.first;
      await deps.toggleWatchList('u1', movie, isSaved: false);
      final library = await deps.getLibrary('u1');

      expect(library.watchList.map((m) => m.id), [movie.id]);
      expect(intercepted, isEmpty);
    });
  });
}
