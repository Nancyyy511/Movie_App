import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Gets movies similar to a given one ("Similar" section on Details).
class GetSimilarMoviesUseCase {
  const GetSimilarMoviesUseCase(this._repository);

  final MovieRepository _repository;

  /// Figma shows a 2x2 grid.
  static const int defaultLimit = 4;

  Future<List<Movie>> call(int movieId, {int limit = defaultLimit}) =>
      _repository.getSimilarMovies(movieId, limit: limit);
}
