import 'package:movie/features/movies/domain/entities/movie.dart';

/// CONTRACT for getting movies, written by the domain layer.
///
/// The domain only knows this abstract class. The data layer provides the
/// implementation (`MovieRepositoryImpl`), so the source of the movies
/// (sample data today, YTS API tomorrow) can change without touching any
/// use case or screen. This is Dependency Inversion.
///
/// Every method may throw a `Failure` (core/error/failure.dart).
abstract class MovieRepository {
  /// A general list of movies (Home carousel).
  Future<List<Movie>> getMovies({int limit});

  /// Movies whose title matches [query].
  Future<List<Movie>> searchMovies(String query);

  /// Full details of one movie.
  Future<Movie> getMovieDetails(int movieId);

  /// Movies similar to the movie with [movieId].
  Future<List<Movie>> getSimilarMovies(int movieId, {int limit});

  /// Movies in one genre (Home sections, Browse tab).
  Future<List<Movie>> getMoviesByGenre(String genre);
}
