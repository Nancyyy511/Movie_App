import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';

/// Gets the full details of one movie (cast, screenshots, summary...).
class GetMovieDetailsUseCase {
  const GetMovieDetailsUseCase(this._repository);

  final MovieRepository _repository;

  Future<Movie> call(int movieId) => _repository.getMovieDetails(movieId);
}
