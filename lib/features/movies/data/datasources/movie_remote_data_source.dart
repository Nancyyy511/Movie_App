import 'dart:math' as math;

import 'package:json_annotation/json_annotation.dart';

import 'package:movie/core/network/api_exception.dart';
import 'package:movie/features/movies/data/datasources/movie_api_service.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/models/movie_model.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';

/// [MovieDataSource] backed by the YTS API.
///
/// Every method follows the same steps:
/// 1. send the request through [MovieApiService] ([_request]),
/// 2. check the envelope: `"status": "ok"` FIRST, then `data` ([_dataOf]),
/// 3. parse the movie(s) strictly with [MovieModel] ([_parse]).
///
/// It throws ONLY [ApiException]:
/// - network / HTTP problems: mapped by `ApiException.from` (Dio errors),
/// - `"status": "error"` (sent with HTTP 200!) or a broken envelope:
///   `badResponse`,
/// - malformed movie JSON (`BadKeyException`, `TypeError`,
///   `UnsupportedError`): `badResponse`,
///   with the original error as `cause`,
/// - unknown movie id (YTS answers `id: 0`): `notFound`.
///
/// `movie_count` is never used: suggestions report `0` while sending movies.
class MovieRemoteDataSource implements MovieDataSource {
  const MovieRemoteDataSource(this._api);

  final MovieApiService _api;

  /// YTS maximum per page. A larger `limit` is silently replaced by 20.
  static const int maxLimit = 50;

  /// Featured order: most liked first (verified live: strictly descending).
  /// A constant, because YTS silently ignores an unknown `sort_by`.
  static const String _sortByLikes = 'like_count';

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) async {
    _checkPage(page);
    final json = await _request(
      () => _api.getMovies(
        limit: limit.clamp(1, maxLimit),
        page: page,
        sortBy: _sortByLikes,
      ),
    );
    return _moviesOf(json);
  }

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) async {
    _checkPage(page);
    final trimmed = query.trim();
    // An empty query_term would return ALL movies: no request at all.
    if (trimmed.isEmpty) return const [];
    final json = await _request(
      () => _api.getMovies(
        queryTerm: trimmed,
        limit: MovieDataSource.pageSize,
        page: page,
      ),
    );
    return _moviesOf(json);
  }

  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) async {
    _checkPage(page);
    final json = await _request(
      () => _api.getMovies(
        genre: genre,
        limit: MovieDataSource.pageSize,
        page: page,
      ),
    );
    return _moviesOf(json);
  }

  @override
  Future<Movie> getMovieDetails(int movieId) async {
    final json = await _request(() => _api.getMovieDetails(movieId));
    final movie = _dataOf(json)['movie'];
    if (movie is! Map<String, dynamic>) {
      throw const ApiException(
        ApiErrorType.badResponse,
        'Invalid YTS response: "data.movie" is missing or not an object',
      );
    }
    // YTS does not say "not found": it sends "status": "ok" with id 0 and
    // title null. Check this BEFORE parsing, or it looks like broken data.
    if (movie['id'] == 0) {
      throw ApiException(
        ApiErrorType.notFound,
        'Movie $movieId not found (YTS returned id 0)',
      );
    }
    return _parse(() => MovieModel.fromJson(movie).toEntity());
  }

  @override
  Future<List<Movie>> getSimilarMovies(
    int movieId, {
    required int limit,
  }) async {
    // The endpoint has no limit or page parameter (always up to 4 movies),
    // so the whole response is parsed strictly, then cut to [limit].
    final json = await _request(() => _api.getSuggestions(movieId));
    return _moviesOf(json).take(math.max(0, limit)).toList();
  }

  // ---- shared steps ---------------------------------------------------------

  static void _checkPage(int page) {
    if (page < 1) throw ArgumentError.value(page, 'page', 'must be >= 1');
  }

  /// Runs the request. Any error (Dio or other) becomes an [ApiException];
  /// an existing [ApiException] passes through unchanged.
  static Future<Map<String, Object?>> _request(
    Future<Map<String, Object?>> Function() call,
  ) async {
    try {
      return await call();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(ApiException.from(error), stackTrace);
    }
  }

  /// The `data` object, after checking `status`. A YTS error has NO `data`
  /// key, so `status` must be checked first.
  static Map<String, dynamic> _dataOf(Map<String, Object?> json) {
    final status = json['status'];
    if (status != 'ok') {
      final message = json['status_message'] ?? 'status: $status';
      throw ApiException(ApiErrorType.badResponse, 'YTS error: $message');
    }
    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        ApiErrorType.badResponse,
        'Invalid YTS response: "data" is missing or not an object',
      );
    }
    return data;
  }

  /// `data.movies` as entities. Missing or `null` -> no results; anything
  /// else that is not a list is a broken response. Strict: one malformed
  /// movie fails the whole response.
  static List<Movie> _moviesOf(Map<String, Object?> json) {
    final movies = _dataOf(json)['movies'];
    if (movies == null) return const [];
    if (movies is! List) {
      throw const ApiException(
        ApiErrorType.badResponse,
        'Invalid YTS response: "data.movies" is not a list',
      );
    }
    return _parse(
      () => [
        for (final item in movies)
          MovieModel.fromJson(item as Map<String, dynamic>).toEntity(),
      ],
    );
  }

  /// Runs model parsing. Parsing errors become `badResponse` (original
  /// error kept as `cause`); an [ApiException] is never wrapped again.
  static T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on ApiException {
      rethrow;
    } on BadKeyException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ApiException(
          ApiErrorType.badResponse,
          'Invalid movie data: ${error.message}',
          cause: error,
        ),
        stackTrace,
      );
    } on TypeError catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ApiException(
          ApiErrorType.badResponse,
          'Invalid movie data: $error',
          cause: error,
        ),
        stackTrace,
      );
    } on UnsupportedError catch (error, stackTrace) {
      // An infinite number (e.g. 1e999) in an int field: jsonDecode makes
      // it double.infinity, and the generated `.toInt()` throws this.
      Error.throwWithStackTrace(
        ApiException(
          ApiErrorType.badResponse,
          'Invalid movie data: $error',
          cause: error,
        ),
        stackTrace,
      );
    }
  }
}
