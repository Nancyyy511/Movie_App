import 'package:movie/features/movies/domain/entities/movie.dart';

/// What any source of movies must be able to do.
///
/// Today: [MovieSampleDataSource] (local sample data).
/// With the API: a `MovieRemoteDataSource` that calls YTS
/// (list_movies.json, movie_details.json, movie_suggestions.json) will
/// implement this same interface, and only `AppDependencies` changes.
///
/// Data sources MAY throw any exception; the repository converts it into
/// a `Failure`.
abstract class MovieDataSource {
  Future<List<Movie>> getMovies({required int limit});

  Future<List<Movie>> searchMovies(String query);

  Future<Movie> getMovieDetails(int movieId);

  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit});

  Future<List<Movie>> getMoviesByGenre(String genre);
}
