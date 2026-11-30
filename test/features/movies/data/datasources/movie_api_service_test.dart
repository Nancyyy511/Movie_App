import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/core/network/api_constants.dart';
import 'package:movie/core/network/dio_factory.dart';
import 'package:movie/features/movies/data/datasources/movie_api_service.dart';

import '../../../../helpers/fake_http_adapter.dart';

/// MovieApiService: which request each method sends, and what comes back.
/// The real Dio pipeline (DioFactory) runs against a fake server.
void main() {
  // Real, trimmed YTS envelopes (shapes from the Postman collection).
  const listBody = '''
{"status":"ok","status_message":"Query was successful",
 "data":{"movie_count":78606,"limit":20,"page_number":1,
  "movies":[{"id":79994,"title":"Beyond the Witching Hour","year":2025}]}}''';
  const detailsBody = '''
{"status":"ok","status_message":"Query was successful",
 "data":{"movie":{"id":79994,"title":"Beyond the Witching Hour","year":2025}}}''';
  // Real API error answer: HTTP 200, but "status": "error".
  const ytsErrorBody =
      '{"status":"error","status_message":"movie_id is null","data":[]}';

  late FakeHttpAdapter adapter;

  /// A service whose "server" always answers [body] with [statusCode].
  MovieApiService serviceAnswering(String body, [int statusCode = 200]) {
    adapter = FakeHttpAdapter.respond(body, statusCode);
    final dio = DioFactory.create(enableLogging: false)
      ..httpClientAdapter = adapter;
    return MovieApiService(dio);
  }

  RequestOptions sent() => adapter.lastRequest!;

  group('getMovies -> GET list_movies.json', () {
    test('no arguments: base URL + endpoint, no query parameters', () async {
      await serviceAnswering(listBody).getMovies();

      expect(sent().method, 'GET');
      expect(
        sent().uri.toString(),
        '${ApiConstants.baseUrl}${ApiConstants.listMovies}',
      );
      expect(sent().queryParameters, isEmpty);
    });

    test('every parameter uses its YTS name', () async {
      await serviceAnswering(listBody).getMovies(
        limit: 20,
        page: 2,
        queryTerm: 'matrix',
        genre: 'Action',
        sortBy: 'rating',
      );

      expect(sent().queryParameters, {
        'limit': 20,
        'page': 2,
        'query_term': 'matrix',
        'genre': 'Action',
        'sort_by': 'rating',
      });
    });

    test('null parameters are left out of the URL', () async {
      await serviceAnswering(listBody).getMovies(page: 3, genre: 'Comedy');

      expect(sent().queryParameters, {'page': 3, 'genre': 'Comedy'});
      expect(sent().uri.queryParameters, {'page': '3', 'genre': 'Comedy'});
    });

    test('search text with spaces is URL-encoded', () async {
      await serviceAnswering(listBody).getMovies(queryTerm: 'the dark knight');

      expect(sent().uri.query, contains('query_term=the+dark+knight'));
      expect(sent().uri.queryParameters['query_term'], 'the dark knight');
    });

    test('returns the raw JSON envelope unchanged', () async {
      final json = await serviceAnswering(listBody).getMovies();

      expect(json, jsonDecode(listBody));
      final data = json['data']! as Map<String, dynamic>;
      expect(data['movie_count'], 78606);
      expect((data['movies']! as List).single['id'], 79994);
    });
  });

  group('getMovieDetails -> GET movie_details.json', () {
    test(
      'movie_id is sent; with_cast and with_images default to true',
      () async {
        await serviceAnswering(detailsBody).getMovieDetails(79994);

        expect(sent().method, 'GET');
        expect(sent().path, ApiConstants.movieDetails);
        expect(sent().queryParameters, {
          'movie_id': 79994,
          'with_cast': true,
          'with_images': true,
        });
        // What really goes over the network:
        expect(
          sent().uri.toString(),
          '${ApiConstants.baseUrl}${ApiConstants.movieDetails}'
          '?movie_id=79994&with_cast=true&with_images=true',
        );
      },
    );

    test('with_cast and with_images can be turned off', () async {
      await serviceAnswering(
        detailsBody,
      ).getMovieDetails(10, withCast: false, withImages: false);

      expect(sent().uri.queryParameters, {
        'movie_id': '10',
        'with_cast': 'false',
        'with_images': 'false',
      });
    });

    test('returns the raw JSON envelope unchanged', () async {
      final json = await serviceAnswering(detailsBody).getMovieDetails(79994);

      expect(json, jsonDecode(detailsBody));
      final movie = (json['data']! as Map)['movie'] as Map<String, dynamic>;
      expect(movie['title'], 'Beyond the Witching Hour');
    });
  });

  group('getSuggestions -> GET movie_suggestions.json', () {
    test('only movie_id is sent', () async {
      await serviceAnswering(listBody).getSuggestions(10358);

      expect(sent().method, 'GET');
      expect(
        sent().uri.toString(),
        '${ApiConstants.baseUrl}${ApiConstants.movieSuggestions}'
        '?movie_id=10358',
      );
      expect(sent().queryParameters, {'movie_id': 10358});
    });

    test('returns the raw JSON envelope unchanged', () async {
      final json = await serviceAnswering(listBody).getSuggestions(10358);
      expect(json, jsonDecode(listBody));
    });
  });

  test('result can be used where Map<String, dynamic> is expected', () async {
    // fromJson methods take Map<String, dynamic>; no cast is needed.
    final Map<String, dynamic> json = await serviceAnswering(
      detailsBody,
    ).getMovieDetails(1);
    expect(json['status'], 'ok');
  });

  // The same error checks for every endpoint.
  final calls = <String, Future<Object?> Function(MovieApiService api)>{
    'getMovies': (api) => api.getMovies(),
    'getMovieDetails': (api) => api.getMovieDetails(1),
    'getSuggestions': (api) => api.getSuggestions(1),
  };

  for (final MapEntry(key: name, value: call) in calls.entries) {
    group('$name errors are propagated, never turned into success', () {
      test('HTTP 404 HTML page -> DioException badResponse 404', () async {
        adapter = FakeHttpAdapter.respond(
          '<html>Not Found</html>',
          404,
          contentType: 'text/html',
        );
        final api = MovieApiService(
          DioFactory.create(enableLogging: false)..httpClientAdapter = adapter,
        );

        await expectLater(
          call(api),
          throwsA(
            isA<DioException>()
                .having((e) => e.type, 'type', DioExceptionType.badResponse)
                .having((e) => e.response?.statusCode, 'status', 404),
          ),
        );
      });

      test('HTTP 500 -> DioException badResponse 500', () async {
        await expectLater(
          call(serviceAnswering('{}', 500)),
          throwsA(
            isA<DioException>().having(
              (e) => e.response?.statusCode,
              'status',
              500,
            ),
          ),
        );
      });

      test('no connection -> DioException connectionError', () async {
        adapter = FakeHttpAdapter.fail(
          DioException.connectionError(
            requestOptions: RequestOptions(),
            reason: 'offline',
          ),
        );
        final api = MovieApiService(
          DioFactory.create(enableLogging: false)..httpClientAdapter = adapter,
        );

        await expectLater(
          call(api),
          throwsA(
            isA<DioException>().having(
              (e) => e.type,
              'type',
              DioExceptionType.connectionError,
            ),
          ),
        );
      });

      test('YTS "status":"error" (HTTP 200) is returned as-is', () async {
        // Not an HTTP error, so the service does not throw. It does not
        // hide it either: the data source must check "status" (next step).
        final json = await call(serviceAnswering(ytsErrorBody));

        expect(json, jsonDecode(ytsErrorBody));
        expect((json! as Map)['status'], 'error');
      });
    });
  }
}
