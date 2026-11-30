import 'package:movie/features/movies/domain/entities/movie.dart';

/// CONTRACT for getting movies, written by the domain layer.
///
/// The domain only knows this abstract class. The data layer provides the
/// implementation (`MovieRepositoryImpl`), so the source of the movies
/// (the YTS API in the app, local sample data in tests) can change without
/// touching any use case or screen. This is Dependency Inversion.
///
/// Every method may throw a `Failure` (core/error/failure.dart).
///
/// Lists are paginated: `page` starts at 1, and a page after the last one
/// is an empty list.
abstract class MovieRepository {
  /// Page [page] (1-based) of the general list (Home carousel).
  Future<List<Movie>> getMovies({int limit, int page = 1});

  /// Page [page] of the movies whose title matches [query].
  Future<List<Movie>> searchMovies(String query, {int page = 1});

  /// Full details of one movie.
  Future<Movie> getMovieDetails(int movieId);

  /// Movies similar to the movie with [movieId].
  Future<List<Movie>> getSimilarMovies(int movieId, {int limit});

  /// Page [page] of the movies in one genre (Home sections, Browse tab).
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1});
}
