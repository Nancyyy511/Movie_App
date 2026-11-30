import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Gets the movies of one genre (Home sections, Browse tab).
class GetMoviesByGenreUseCase {
  const GetMoviesByGenreUseCase(this._repository);

  final MovieRepository _repository;

  /// Page [page] (1-based) of the movies in [genre].
  Future<List<Movie>> call(String genre, {int page = 1}) {
    assert(page >= 1, 'page starts at 1');
    return _repository.getMoviesByGenre(genre, page: page);
  }
}
