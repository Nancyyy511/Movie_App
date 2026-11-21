import 'package:movie/features/movies/domain/entities/movie.dart';

enum MovieDetailsStatus { loading, loaded, failure }

/// State of [MovieDetailsCubit].
///
/// [movie] is ALWAYS available: it starts as the movie passed from the
/// previous screen (so the poster/title appear instantly) and is replaced
/// by the full details once they load. [status] covers the extra data
/// (full details + similar movies).
class MovieDetailsState {
  const MovieDetailsState({
    required this.movie,
    this.status = MovieDetailsStatus.loading,
    this.similar = const [],
    this.errorMessage,
  });

  final Movie movie;
  final MovieDetailsStatus status;
  final List<Movie> similar;
  final String? errorMessage;

  MovieDetailsState copyWith({
    Movie? movie,
    MovieDetailsStatus? status,
    List<Movie>? similar,
    String? errorMessage,
  }) {
    return MovieDetailsState(
      movie: movie ?? this.movie,
      status: status ?? this.status,
      similar: similar ?? this.similar,
      errorMessage: errorMessage,
    );
  }
}
