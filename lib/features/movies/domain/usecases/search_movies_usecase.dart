import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Searches movies by title.
///
/// Business rule: a blank query returns no results WITHOUT asking the
/// repository (no wasted API calls while the field is empty).
class SearchMoviesUseCase {
  const SearchMoviesUseCase(this._repository);

  final MovieRepository _repository;

  /// Page [page] (1-based) of the results for [query].
  Future<List<Movie>> call(String query, {int page = 1}) async {
    assert(page >= 1, 'page starts at 1');
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    return _repository.searchMovies(trimmed, page: page);
  }
}
