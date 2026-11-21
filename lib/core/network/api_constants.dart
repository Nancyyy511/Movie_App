/// All YTS API configuration in ONE place.
///
/// YTS has changed its domain several times (yts.mx, yts.gg ...). When it
/// moves again, [baseUrl] is the only line that needs to change.
///
/// Pure constants: no Dio, no Flutter. Retrofit annotations (Phase 4) can
/// use these because they are `const`.
class ApiConstants {
  ApiConstants._(); // Only a namespace: never instantiated.

  /// Current official API address (from https://yts.pw/api, checked
  /// 2026-11-18). Must end with `/` so Dio can append endpoint paths.
  static const String baseUrl = 'https://movies-api.accel.li/api/v2/';

  // ---- Endpoints (relative to baseUrl, verified with real requests) ----
  static const String listMovies = 'list_movies.json';
  static const String movieDetails = 'movie_details.json';
  static const String movieSuggestions = 'movie_suggestions.json';
  // NOT available anymore (they return an HTML 404 page):
  //   list_upcoming.json, movie_reviews.json

  // ---- Timeouts ----
  /// Max time to open the connection to the server.
  static const Duration connectTimeout = Duration(seconds: 30);

  /// Max time to wait for the response after the connection is open.
  static const Duration receiveTimeout = Duration(seconds: 30);
}
