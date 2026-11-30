import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:movie/core/network/dio_factory.dart';

import 'fake_http_adapter.dart';

/// A fake YTS API for integration tests: no real network.
///
/// Every request goes through the REAL Dio pipeline ([DioFactory]) into a
/// [FakeHttpAdapter], and is answered by the route the test configured.
///
/// A request is identified by its "feed" and page:
/// - `list_movies.json` with `query_term` -> `search:<query>`,
/// - `list_movies.json` with `genre`      -> the genre, e.g. `Action`,
/// - `list_movies.json` otherwise          -> `featured`,
/// - `movie_details.json`                  -> `details:<id>`,
/// - `movie_suggestions.json`              -> `suggestions:<id>`.
///
/// A request with no configured route fails with HTTP 404, so a test never
/// gets data it did not ask for.
///
/// ```dart
/// final server = FakeYtsServer()
///   ..on('featured', FakeYtsAnswer.movies([1, 2]))
///   ..on('Action', FakeYtsAnswer.httpError(), page: 2);
/// final deps = AppDependencies.remote(dio: server.createDio());
/// ```
class FakeYtsServer {
  FakeYtsServer() {
    adapter = FakeHttpAdapter(_handle);
  }

  late final FakeHttpAdapter adapter;

  final _routes = <String, ({FakeYtsAnswer answer, Future<void>? waitFor})>{};

  /// Every request received, in order (`feed/page`, e.g. `Action/2`).
  final requestLog = <String>[];

  /// Every request received, in order, with its full options.
  final requests = <RequestOptions>[];

  /// While set and not completed, answers wait for it: lets a test see
  /// which requests were STARTED before any of them is answered.
  Completer<void>? gate;

  /// Configures the answer for [feed] page [page] (replaces a previous one).
  ///
  /// [waitFor]: the answer is sent only when this future completes, so a
  /// test can hold ONE request back while others are answered (stale
  /// responses). The route is read when the request ARRIVES: configuring
  /// the same route again later only affects later requests.
  void on(
    String feed,
    FakeYtsAnswer answer, {
    int page = 1,
    Future<void>? waitFor,
  }) => _routes['$feed/$page'] = (answer: answer, waitFor: waitFor);

  /// A Dio configured like the app's ([DioFactory]), talking to this server.
  Dio createDio() =>
      DioFactory.create(enableLogging: false)..httpClientAdapter = adapter;

  /// The requests of [feed], in order (e.g. `['Action/1', 'Action/2']`).
  List<String> requestsOf(String feed) => [
    for (final r in requestLog)
      if (r.startsWith('$feed/')) r,
  ];

  static String feedOf(RequestOptions options) {
    final query = options.queryParameters;
    final path = options.uri.path;
    if (path.endsWith('movie_details.json')) {
      return 'details:${query['movie_id']}';
    }
    if (path.endsWith('movie_suggestions.json')) {
      return 'suggestions:${query['movie_id']}';
    }
    if (query['query_term'] != null) return 'search:${query['query_term']}';
    if (query['genre'] != null) return '${query['genre']}';
    return 'featured';
  }

  Future<ResponseBody> _handle(RequestOptions options) async {
    final key = '${feedOf(options)}/${options.queryParameters['page'] ?? 1}';
    requestLog.add(key);
    requests.add(options);
    final route = _routes[key];
    final pending = gate;
    if (pending != null) await pending.future;
    if (route?.waitFor case final waitFor?) await waitFor;
    final answer = route?.answer ?? FakeYtsAnswer.httpError(404);
    if (answer.isNetworkError) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'fake network error',
      );
    }
    return ResponseBody.fromString(
      answer.body,
      answer.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

/// One canned YTS answer.
class FakeYtsAnswer {
  const FakeYtsAnswer._(
    this.statusCode,
    this.body, {
    this.isNetworkError = false,
  });

  /// No HTTP answer at all: the connection fails (e.g. offline). Dio
  /// throws `DioExceptionType.connectionError`.
  factory FakeYtsAnswer.networkError() =>
      const FakeYtsAnswer._(0, '', isNetworkError: true);

  /// A `list_movies.json` / `movie_suggestions.json` page. Each item is an
  /// id (a complete valid movie) or a map (fields that replace the defaults
  /// of [movieJson]; `null` values are written as JSON null).
  factory FakeYtsAnswer.movies(List<Object> movies) => FakeYtsAnswer._(
    200,
    _ok({
      'movie_count': 1000,
      'limit': 20,
      'page_number': 1,
      'movies': [for (final m in movies) _movieOf(m)],
    }),
  );

  /// A list answer with NO `movies` key: what YTS sends for no results and
  /// for a page after the last one.
  factory FakeYtsAnswer.noMovies() => FakeYtsAnswer._(
    200,
    _ok({'movie_count': 0, 'limit': 20, 'page_number': 1}),
  );

  /// A `movie_details.json` answer for one movie (id or field map).
  factory FakeYtsAnswer.details(Object movie) =>
      FakeYtsAnswer._(200, _ok({'movie': _movieOf(movie)}));

  /// An HTTP error (no YTS envelope).
  factory FakeYtsAnswer.httpError([int statusCode = 500]) =>
      FakeYtsAnswer._(statusCode, '{"message":"server error"}');

  /// A YTS error: HTTP 200, `"status": "error"`, no `data`.
  factory FakeYtsAnswer.ytsError([String message = 'Something went wrong']) =>
      FakeYtsAnswer._(
        200,
        jsonEncode({'status': 'error', 'status_message': message}),
      );

  final int statusCode;
  final String body;
  final bool isNetworkError;

  /// A complete, valid YTS movie object for [id].
  static Map<String, Object?> movieJson(int id) => {
    'id': id,
    'title': 'Movie $id',
    'year': 2020,
    'rating': 7.5,
    'runtime': 100,
    'genres': ['Action'],
    'summary': 'Summary $id',
    'large_cover_image': 'https://img.test/$id-large.jpg',
    'medium_cover_image': 'https://img.test/$id-medium.jpg',
    'background_image': 'https://img.test/$id-bg.jpg',
  };

  static Map<String, Object?> _movieOf(Object movie) {
    if (movie is int) return movieJson(movie);
    final fields = movie as Map<String, Object?>;
    final id = fields['id'];
    return {if (id is int) ...movieJson(id), ...fields};
  }

  static String _ok(Map<String, Object?> data) => jsonEncode({
    'status': 'ok',
    'status_message': 'Query was successful',
    'data': data,
  });
}
