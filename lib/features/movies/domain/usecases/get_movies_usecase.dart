import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Gets the featured movies shown in the Home carousel.
///
/// A use case is one action the app can do. Screens/cubits call use cases,
/// never repositories or data sources directly.
class GetMoviesUseCase {
  const GetMoviesUseCase(this._repository);

  final MovieRepository _repository;

  /// Number of movies in the Home carousel.
  static const int defaultLimit = 8;

  Future<List<Movie>> call({int limit = defaultLimit}) =>
      _repository.getMovies(limit: limit);
}
