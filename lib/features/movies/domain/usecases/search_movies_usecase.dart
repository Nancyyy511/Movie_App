import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Searches movies by title.
///
/// Business rule: a blank query returns no results WITHOUT asking the
/// repository (no wasted API calls while the field is empty).
class SearchMoviesUseCase {
  const SearchMoviesUseCase(this._repository);

  final MovieRepository _repository;

  Future<List<Movie>> call(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    return _repository.searchMovies(trimmed);
  }
}
