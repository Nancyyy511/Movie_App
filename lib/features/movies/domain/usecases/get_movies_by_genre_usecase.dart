import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Gets the movies of one genre (Home sections, Browse tab).
class GetMoviesByGenreUseCase {
  const GetMoviesByGenreUseCase(this._repository);

  final MovieRepository _repository;

  Future<List<Movie>> call(String genre) => _repository.getMoviesByGenre(genre);
}
