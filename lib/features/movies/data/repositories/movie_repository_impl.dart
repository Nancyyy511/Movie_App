import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Implements the domain [MovieRepository] contract using a [MovieDataSource].
///
/// Its job: call the data source and turn ANY error into a [Failure], so the
/// layers above only ever see one error type.
class MovieRepositoryImpl implements MovieRepository {
  const MovieRepositoryImpl(this._dataSource);

  final MovieDataSource _dataSource;

  @override
  Future<List<Movie>> getMovies({int limit = 20, int page = 1}) =>
      _guard(() => _dataSource.getMovies(limit: limit, page: page));

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) =>
      _guard(() => _dataSource.searchMovies(query, page: page));

  @override
  Future<Movie> getMovieDetails(int movieId) =>
      _guard(() => _dataSource.getMovieDetails(movieId));

  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {int limit = 4}) =>
      _guard(() => _dataSource.getSimilarMovies(movieId, limit: limit));

  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) =>
      _guard(() => _dataSource.getMoviesByGenre(genre, page: page));

  /// Runs [call] and converts unexpected errors into a [Failure].
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Failure {
      rethrow;
    } catch (error) {
      throw Failure('Could not load movies. Please try again.', cause: error);
    }
  }
}
