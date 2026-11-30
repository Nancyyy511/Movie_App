import 'package:movie/features/movies/domain/entities/movie.dart';

/// What any source of movies must be able to do.
///
/// Implementations:
/// - `MovieRemoteDataSource`: the YTS API (list_movies.json,
///   movie_details.json, movie_suggestions.json), used by the app.
/// - `MovieSampleDataSource`: local sample data, used by tests.
/// `AppDependencies` is the only place that chooses between them.
///
/// Pagination: list methods take a 1-based [page]. Page 1 is the first
/// page, and a page after the last one returns an empty list.
///
/// Data sources MAY throw any exception; the repository converts it into
/// a `Failure`.
abstract class MovieDataSource {
  /// Movies per page for [searchMovies] and [getMoviesByGenre]. The same
  /// for every page and every data source (YTS default; API maximum 50).
  static const int pageSize = 20;

  /// Page [page] of the general list, [limit] movies per page.
  Future<List<Movie>> getMovies({required int limit, int page = 1});

  /// Page [page] of the movies matching [query] ([pageSize] per page).
  Future<List<Movie>> searchMovies(String query, {int page = 1});

  Future<Movie> getMovieDetails(int movieId);

  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit});

  /// Page [page] of the movies in [genre] ([pageSize] per page).
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1});
}
