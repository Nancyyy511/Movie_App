import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import 'package:movie/core/network/api_constants.dart';
import 'package:movie/core/network/api_exception.dart';
import 'package:movie/core/network/dio_factory.dart';
import 'package:movie/features/movies/data/datasources/movie_api_service.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/datasources/movie_remote_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';

import '../../../../helpers/fake_http_adapter.dart';

/// A fake [MovieApiService]: records every call and answers with [response]
/// (a JSON map), or throws it when it is not a map. No network.
class _FakeApi implements MovieApiService {
  Object response = <String, Object?>{};
  final calls = <String>[];

  Future<Map<String, Object?>> _answer(String call) async {
    calls.add(call);
    final r = response;
    if (r is Map<String, Object?>) return r;
    throw r;
  }

  @override
  Future<Map<String, Object?>> getMovies({
    int? limit,
    int? page,
    String? queryTerm,
    String? genre,
    String? sortBy,
  }) => _answer(
    'getMovies(limit: $limit, page: $page, queryTerm: $queryTerm, '
    'genre: $genre, sortBy: $sortBy)',
  );

  @override
  Future<Map<String, Object?>> getMovieDetails(
    int movieId, {
    bool withCast = true,
    bool withImages = true,
  }) => _answer(
    'getMovieDetails($movieId, withCast: $withCast, withImages: $withImages)',
  );

  @override
  Future<Map<String, Object?>> getSuggestions(int movieId) =>
      _answer('getSuggestions($movieId)');
}

// ---- Real-shaped YTS JSON (trimmed) ----------------------------------------

/// One valid movie object, as list/suggestions items look.
String _movie(int id, {String title = 'Movie'}) =>
    '{"id":$id,"title":"$title $id","year":2020,"rating":7.5,'
    '"runtime":100,"genres":["Action"],"summary":"Summary $id",'
    '"medium_cover_image":"https://img.test/$id.jpg"}';

Map<String, Object?> _decode(String json) =>
    jsonDecode(json) as Map<String, Object?>;

/// A list_movies.json / movie_suggestions.json answer.
Map<String, Object?> _listResponse(List<int> ids, {int movieCount = 1000}) =>
    _decode(
      '{"status":"ok","status_message":"Query was successful",'
      '"data":{"movie_count":$movieCount,"limit":20,"page_number":1,'
      '"movies":[${ids.map(_movie).join(',')}]}}',
    );

/// A list answer with no "movies" key (no results / page after the end).
final _noMoviesKey = _decode(
  '{"status":"ok","status_message":"Query was successful",'
  '"data":{"movie_count":0,"limit":20,"page_number":1}}',
);

/// A movie_details.json answer.
Map<String, Object?> _detailsResponse(String movie) => _decode(
  '{"status":"ok","status_message":"Query was successful",'
  '"data":{"movie":$movie}}',
);

/// Real YTS error: HTTP 200, "status": "error", and NO "data" key.
const _ytsErrorBody =
    '{"status":"error","status_message":"movie_id is null",'
    '"@meta":{"api_version":2,"execution_time":"0 ms"}}';

/// Real unknown-id answer of movie_details.json (trimmed).
const _unknownMovie =
    '{"id":0,"url":"","imdb_code":"","title":null,"title_english":null,'
    '"year":0,"rating":0,"runtime":0,"genres":null}';

/// Matcher: an [ApiException] of [type] (and optionally its cause type).
Matcher _apiError(ApiErrorType type, {TypeMatcher<Object>? cause}) {
  var matcher = isA<ApiException>().having((e) => e.type, 'type', type);
  if (cause != null) matcher = matcher.having((e) => e.cause, 'cause', cause);
  return throwsA(matcher);
}

void main() {
  late _FakeApi api;
  late MovieRemoteDataSource source;

  setUp(() {
    api = _FakeApi();
    source = MovieRemoteDataSource(api);
  });

  List<int> ids(List<dynamic> movies) => [for (final m in movies) m.id as int];

  // ---------------------------------------------------------------------------
  group('getMovies (Home featured)', () {
    test('sends limit, page and sort_by=like_count', () async {
      api.response = _listResponse([1, 2]);

      await source.getMovies(limit: 8, page: 3);

      expect(api.calls, [
        'getMovies(limit: 8, page: 3, queryTerm: null, genre: null, '
            'sortBy: like_count)',
      ]);
    });

    test('page defaults to 1', () async {
      api.response = _listResponse([1]);
      await source.getMovies(limit: 8);
      expect(api.calls.single, contains('page: 1,'));
    });

    test('returns the movies as entities, in API order', () async {
      api.response = _listResponse([30, 10, 20]);

      final movies = await source.getMovies(limit: 8);

      expect(ids(movies), [30, 10, 20]);
      expect(movies.first.title, 'Movie 30');
      expect(movies.first.posterUrl, 'https://img.test/30.jpg');
    });

    for (final (requested, sent) in [
      (0, 1),
      (-5, 1),
      (1, 1),
      (8, 8),
      (50, 50),
      (51, 50),
      (80, 50),
    ]) {
      test('limit $requested is clamped to $sent', () async {
        api.response = _listResponse([]);
        await source.getMovies(limit: requested);
        expect(api.calls.single, contains('limit: $sent,'));
      });
    }

    test('page < 1 -> ArgumentError, no request', () async {
      expect(() => source.getMovies(limit: 8, page: 0), throwsArgumentError);
      expect(api.calls, isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  group('searchMovies', () {
    test('trims the query; pageSize per page; page preserved', () async {
      api.response = _listResponse([7]);

      final movies = await source.searchMovies('  matrix  ', page: 2);

      expect(ids(movies), [7]);
      expect(api.calls, [
        'getMovies(limit: ${MovieDataSource.pageSize}, page: 2, '
            'queryTerm: matrix, genre: null, sortBy: null)',
      ]);
    });

    test('page defaults to 1', () async {
      api.response = _listResponse([7]);
      await source.searchMovies('matrix');
      expect(api.calls.single, contains('page: 1,'));
    });

    for (final blank in ['', ' ', '   \t\n ']) {
      test(
        'blank query ${jsonEncode(blank)} -> [] without a request',
        () async {
          expect(await source.searchMovies(blank), isEmpty);
          expect(await source.searchMovies(blank, page: 3), isEmpty);
          expect(api.calls, isEmpty);
        },
      );
    }

    test('no results ("movies" key missing) -> []', () async {
      api.response = _noMoviesKey;
      expect(await source.searchMovies('zzqqxx'), isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  group('getMoviesByGenre', () {
    test('sends genre, pageSize and the requested page', () async {
      api.response = _listResponse([1, 2, 3]);

      final movies = await source.getMoviesByGenre('Sci-Fi', page: 4);

      expect(ids(movies), [1, 2, 3]);
      expect(api.calls, [
        'getMovies(limit: ${MovieDataSource.pageSize}, page: 4, '
            'queryTerm: null, genre: Sci-Fi, sortBy: null)',
      ]);
    });

    test('page defaults to 1', () async {
      api.response = _listResponse([1]);
      await source.getMoviesByGenre('Action');
      expect(api.calls.single, contains('page: 1,'));
    });

    test('page after the last one ("movies" missing) -> []', () async {
      api.response = _noMoviesKey;
      expect(await source.getMoviesByGenre('Action', page: 999), isEmpty);
    });

    test('page < 1 -> ArgumentError, no request', () async {
      expect(
        () => source.getMoviesByGenre('Action', page: -1),
        throwsArgumentError,
      );
      expect(() => source.searchMovies('x', page: 0), throwsArgumentError);
      expect(api.calls, isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  group('empty / missing movies (list endpoints)', () {
    test('"movies" missing -> []', () async {
      api.response = _noMoviesKey;
      expect(await source.getMovies(limit: 8), isEmpty);
    });

    test('"movies": null -> []', () async {
      api.response = _decode(
        '{"status":"ok","data":{"movie_count":0,"movies":null}}',
      );
      expect(await source.getMovies(limit: 8), isEmpty);
    });

    test('"movies": [] -> []', () async {
      api.response = _listResponse([]);
      expect(await source.getMovies(limit: 8), isEmpty);
    });

    test('movie_count 0 is ignored when movies are present', () async {
      api.response = _listResponse([1, 2], movieCount: 0);
      expect(ids(await source.getMovies(limit: 8)), [1, 2]);
    });
  });

  // ---------------------------------------------------------------------------
  group('getMovieDetails', () {
    test('requests the id with cast and images', () async {
      api.response = _detailsResponse(_movie(79994));

      final movie = await source.getMovieDetails(79994);

      expect(movie.id, 79994);
      expect(movie.title, 'Movie 79994');
      expect(api.calls, [
        'getMovieDetails(79994, withCast: true, withImages: true)',
      ]);
    });

    test('parses cast (real details item shape)', () async {
      api.response = _detailsResponse(
        '{"id":5,"title":"T","year":2001,"cast":['
        '{"name":"Ian","character_name":"Gandalf",'
        '"url_small_image":"https://img.test/ian.jpg"},'
        '{"name":"No Photo","character_name":""}]}',
      );

      final movie = await source.getMovieDetails(5);

      expect(movie.cast.map((c) => c.name), ['Ian', 'No Photo']);
      expect(movie.cast.first.character, 'Gandalf');
      expect(movie.cast.last.imageUrl, '');
    });

    test('unknown id (YTS: status ok, id 0) -> notFound', () async {
      api.response = _detailsResponse(_unknownMovie);

      await expectLater(
        source.getMovieDetails(999999999),
        _apiError(ApiErrorType.notFound),
      );
      await expectLater(
        source.getMovieDetails(999999999),
        throwsA(
          isA<ApiException>().having(
            (e) => e.userMessage,
            'userMessage',
            'This movie could not be found.',
          ),
        ),
      );
    });

    test('"movie" missing -> badResponse', () async {
      api.response = _decode('{"status":"ok","data":{}}');
      await expectLater(
        source.getMovieDetails(1),
        _apiError(ApiErrorType.badResponse),
      );
    });

    test('"movie" not an object -> badResponse', () async {
      api.response = _decode('{"status":"ok","data":{"movie":[1,2]}}');
      await expectLater(
        source.getMovieDetails(1),
        _apiError(ApiErrorType.badResponse),
      );
    });

    test(
      'malformed movie (title missing) -> badResponse, cause kept',
      () async {
        api.response = _detailsResponse('{"id":5,"year":2001}');
        await expectLater(
          source.getMovieDetails(5),
          _apiError(
            ApiErrorType.badResponse,
            cause: isA<MissingRequiredKeysException>(),
          ),
        );
      },
    );

    test(
      'wrong field type ("id": "5") -> badResponse, TypeError cause',
      () async {
        api.response = _detailsResponse('{"id":"5","title":"T","year":2001}');
        await expectLater(
          source.getMovieDetails(5),
          _apiError(ApiErrorType.badResponse, cause: isA<TypeError>()),
        );
      },
    );

    test('non-zero id with title null -> badResponse, NOT notFound', () async {
      // Only id 0 means "unknown movie"; a real id without a title is a
      // broken movie.
      api.response = _detailsResponse('{"id":7,"title":null,"year":2001}');
      await expectLater(
        source.getMovieDetails(7),
        _apiError(
          ApiErrorType.badResponse,
          cause: isA<DisallowedNullValueException>(),
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  group('getSimilarMovies (suggestions)', () {
    test('requests suggestions for the id; no paging params', () async {
      api.response = _listResponse([1, 2, 3, 4], movieCount: 0);
      await source.getSimilarMovies(10, limit: 4);
      expect(api.calls, ['getSuggestions(10)']);
    });

    test('applies limit with take(limit)', () async {
      api.response = _listResponse([1, 2, 3, 4], movieCount: 0);
      expect(ids(await source.getSimilarMovies(10, limit: 2)), [1, 2]);
    });

    test('limit larger than the answer -> all movies', () async {
      api.response = _listResponse([1, 2, 3], movieCount: 0);
      expect(ids(await source.getSimilarMovies(10, limit: 10)), [1, 2, 3]);
    });

    test('real shape: movie_count 0 but 4 movies -> 4 movies', () async {
      api.response = _listResponse([1, 2, 3, 4], movieCount: 0);
      expect(await source.getSimilarMovies(10, limit: 4), hasLength(4));
    });

    test('limit 0 or negative -> []', () async {
      api.response = _listResponse([1, 2], movieCount: 0);
      expect(await source.getSimilarMovies(10, limit: 0), isEmpty);
      expect(await source.getSimilarMovies(10, limit: -1), isEmpty);
    });

    test('"movies" missing -> []', () async {
      api.response = _noMoviesKey;
      expect(await source.getSimilarMovies(10, limit: 4), isEmpty);
    });

    test('strict: a malformed movie fails, even beyond the limit', () async {
      api.response = _decode(
        '{"status":"ok","data":{"movies":[${_movie(1)},{"id":2}]}}',
      );
      await expectLater(
        source.getSimilarMovies(10, limit: 1),
        _apiError(ApiErrorType.badResponse),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Envelope checks are shared by every method.
  final calls = <String, Future<Object?> Function(MovieRemoteDataSource s)>{
    'getMovies': (s) => s.getMovies(limit: 8),
    'searchMovies': (s) => s.searchMovies('matrix'),
    'getMoviesByGenre': (s) => s.getMoviesByGenre('Action'),
    'getMovieDetails': (s) => s.getMovieDetails(1),
    'getSimilarMovies': (s) => s.getSimilarMovies(1, limit: 4),
  };

  for (final MapEntry(key: name, value: call) in calls.entries) {
    group('$name: invalid envelopes -> badResponse', () {
      test('real YTS error (HTTP 200, status error, no data)', () async {
        api.response = _decode(_ytsErrorBody);
        await expectLater(
          call(source),
          throwsA(
            isA<ApiException>()
                .having((e) => e.type, 'type', ApiErrorType.badResponse)
                .having(
                  (e) => e.message,
                  'message',
                  contains('movie_id is null'),
                ),
          ),
        );
      });

      test('status missing', () async {
        api.response = _decode('{"data":{"movies":[],"movie":{}}}');
        await expectLater(call(source), _apiError(ApiErrorType.badResponse));
      });

      test('status ok but data missing', () async {
        api.response = _decode('{"status":"ok"}');
        await expectLater(call(source), _apiError(ApiErrorType.badResponse));
      });

      test('data is not an object', () async {
        api.response = _decode('{"status":"ok","data":[]}');
        await expectLater(call(source), _apiError(ApiErrorType.badResponse));
      });
    });
  }

  test('status error without status_message -> "status: error"', () async {
    api.response = _decode('{"status":"error"}');
    await expectLater(
      source.getMovies(limit: 8),
      throwsA(
        isA<ApiException>()
            .having((e) => e.type, 'type', ApiErrorType.badResponse)
            .having((e) => e.message, 'message', 'YTS error: status: error'),
      ),
    );
  });

  // ---------------------------------------------------------------------------
  group('malformed movie lists -> badResponse (strict)', () {
    Future<Object?> parseList(String moviesJson) {
      api.response = _decode('{"status":"ok","data":{"movies":$moviesJson}}');
      return source.getMovies(limit: 8);
    }

    test('"movies" is not a list', () async {
      await expectLater(
        parseList('{"id":1}'),
        _apiError(ApiErrorType.badResponse),
      );
    });

    test('an item is not an object -> TypeError cause', () async {
      await expectLater(
        parseList('[${_movie(1)}, "oops"]'),
        _apiError(ApiErrorType.badResponse, cause: isA<TypeError>()),
      );
    });

    test('missing title -> MissingRequiredKeysException cause', () async {
      await expectLater(
        parseList('[{"id":1,"year":2020}]'),
        _apiError(
          ApiErrorType.badResponse,
          cause: isA<MissingRequiredKeysException>(),
        ),
      );
    });

    test('null title -> DisallowedNullValueException cause', () async {
      await expectLater(
        parseList('[{"id":1,"title":null,"year":2020}]'),
        _apiError(
          ApiErrorType.badResponse,
          cause: isA<DisallowedNullValueException>(),
        ),
      );
    });

    test('infinite number in an int field -> UnsupportedError cause', () async {
      // jsonDecode turns 1e999 into double.infinity; `.toInt()` then throws
      // UnsupportedError ("Infinity or NaN toInt").
      await expectLater(
        parseList('[{"id":1e999,"title":"T","year":2020}]'),
        _apiError(ApiErrorType.badResponse, cause: isA<UnsupportedError>()),
      );
    });

    test('wrong type (id as text) -> TypeError cause', () async {
      await expectLater(
        parseList('[{"id":"1","title":"T","year":2020}]'),
        _apiError(ApiErrorType.badResponse, cause: isA<TypeError>()),
      );
    });

    test('cast member with a wrong TYPE (name: 42) -> badResponse', () async {
      await expectLater(
        parseList('[{"id":1,"title":"T","year":2020,"cast":[{"name":42}]}]'),
        _apiError(ApiErrorType.badResponse, cause: isA<TypeError>()),
      );
    });

    test(
      'cast member with a null name is NOT an error (lenient: "")',
      () async {
        // parseList returns Future<Object?> (shared with the error cases).
        final movies =
            await parseList(
                  '[{"id":1,"title":"T","year":2020,"cast":[{"name":null}]}]',
                )
                as List<Movie>;

        expect(movies.single.cast.single.name, '');
      },
    );

    test('one bad movie among good ones fails the whole list', () async {
      await expectLater(
        parseList('[${_movie(1)},${_movie(2)},{"id":3},${_movie(4)}]'),
        _apiError(ApiErrorType.badResponse),
      );
    });
  });

  // ---------------------------------------------------------------------------
  group('errors from the service', () {
    test('an ApiException passes through unchanged (same instance)', () async {
      const original = ApiException(ApiErrorType.timeout, 'slow');
      api.response = original;

      await expectLater(source.getMovies(limit: 8), throwsA(same(original)));
    });

    test('DioException is mapped by ApiException (no internet)', () async {
      final dioError = DioException.connectionError(
        requestOptions: RequestOptions(path: ApiConstants.listMovies),
        reason: 'offline',
      );
      api.response = dioError;

      await expectLater(
        source.getMoviesByGenre('Action'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiErrorType.noInternet)
              .having((e) => e.cause, 'cause', same(dioError)),
        ),
      );
    });

    test('DioException timeout -> timeout', () async {
      api.response = DioException.receiveTimeout(
        timeout: const Duration(seconds: 30),
        requestOptions: RequestOptions(path: ApiConstants.movieDetails),
      );
      await expectLater(
        source.getMovieDetails(1),
        _apiError(ApiErrorType.timeout),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // End to end through the REAL MovieApiService + Dio pipeline (fake server).
  group('real MovieApiService + Dio (FakeHttpAdapter)', () {
    late FakeHttpAdapter adapter;

    MovieRemoteDataSource realSource(String body, [int status = 200]) {
      adapter = FakeHttpAdapter.respond(body, status);
      final dio = DioFactory.create(enableLogging: false)
        ..httpClientAdapter = adapter;
      return MovieRemoteDataSource(MovieApiService(dio));
    }

    test('getMovies: the URL carries limit, page and sort_by', () async {
      final s = realSource(jsonEncode(_listResponse([1, 2])));

      final movies = await s.getMovies(limit: 80, page: 2);

      expect(ids(movies), [1, 2]);
      expect(adapter.lastRequest!.uri.queryParameters, {
        'limit': '50',
        'page': '2',
        'sort_by': 'like_count',
      });
    });

    test('search: the URL carries the trimmed query_term', () async {
      final s = realSource(jsonEncode(_noMoviesKey));

      expect(await s.searchMovies('  the dark knight '), isEmpty);
      expect(adapter.lastRequest!.uri.queryParameters, {
        'limit': '${MovieDataSource.pageSize}',
        'page': '1',
        'query_term': 'the dark knight',
      });
    });

    test('real YTS error body over HTTP 200 -> badResponse', () async {
      final s = realSource(_ytsErrorBody);
      await expectLater(
        s.getSimilarMovies(1, limit: 4),
        _apiError(ApiErrorType.badResponse),
      );
    });

    test('unknown id over HTTP -> notFound', () async {
      final s = realSource('{"status":"ok","data":{"movie":$_unknownMovie}}');
      await expectLater(
        s.getMovieDetails(999999999),
        _apiError(ApiErrorType.notFound),
      );
    });

    test('HTML 404 -> clientError 404', () async {
      adapter = FakeHttpAdapter.respond(
        '<html>Not Found</html>',
        404,
        contentType: 'text/html',
      );
      final s = MovieRemoteDataSource(
        MovieApiService(
          DioFactory.create(enableLogging: false)..httpClientAdapter = adapter,
        ),
      );
      await expectLater(
        s.getMovies(limit: 8),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiErrorType.clientError)
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('HTTP 500 -> serverError', () async {
      final s = realSource('{}', 500);
      await expectLater(
        s.getMoviesByGenre('Action'),
        _apiError(ApiErrorType.serverError),
      );
    });
  });
}
