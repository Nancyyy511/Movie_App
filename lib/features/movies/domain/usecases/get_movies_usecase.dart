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

  /// Page [page] (1-based) of [limit] movies. Keep [limit] the same for
  /// every page of one list, or pages would overlap or leave gaps.
  Future<List<Movie>> call({int limit = defaultLimit, int page = 1}) {
    assert(page >= 1, 'page starts at 1');
    return _repository.getMovies(limit: limit, page: page);
  }
}
