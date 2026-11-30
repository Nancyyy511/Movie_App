import 'package:movie/features/movies/domain/entities/movie.dart';

/// Converts a [Movie] to and from a Watch List / Watch History document.
///
/// Only what the Profile grids need is stored (no copy of the YTS response):
/// ```json
/// { "movieId": 123, "title": "...", "year": 2021, "posterUrl": "https://...",
///   "rating": 7.4, "savedAt" | "watchedAt": <server timestamp> }
/// ```
/// Opening a saved movie loads its full, current details from YTS by id.
class LibraryMovieModel {
  LibraryMovieModel._();

  static const String movieIdField = 'movieId';
  static const String titleField = 'title';
  static const String yearField = 'year';
  static const String posterUrlField = 'posterUrl';
  static const String ratingField = 'rating';

  /// Timestamp field of each collection (written by the server).
  static const String savedAtField = 'savedAt';
  static const String watchedAtField = 'watchedAt';

  /// Document ID = YTS movie id, so a movie can only be listed once.
  static String docId(int movieId) => '$movieId';

  static Map<String, dynamic> toMap(Movie movie) => {
    movieIdField: movie.id,
    titleField: movie.title,
    yearField: movie.year,
    posterUrlField: movie.posterUrl,
    ratingField: movie.rating,
  };

  /// Reads a document, or returns null if it is unusable (missing/invalid
  /// movie id), so one damaged entry never breaks the whole list.
  static Movie? fromMap(Map<String, dynamic> map) {
    final id = map[movieIdField];
    if (id is! num || id <= 0) return null;
    final year = map[yearField];
    final rating = map[ratingField];
    return Movie(
      id: id.toInt(),
      title: map[titleField] is String ? map[titleField] as String : '',
      year: year is num ? year.toInt() : 0,
      posterUrl: map[posterUrlField] is String
          ? map[posterUrlField] as String
          : '',
      rating: rating is num ? rating.toDouble() : 0,
      // Not stored: loaded from YTS when the movie is opened.
      runtimeMinutes: 0,
      likes: 0,
      genres: const [],
      summary: '',
    );
  }
}
