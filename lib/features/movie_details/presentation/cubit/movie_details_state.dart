import 'package:movie/features/movies/domain/entities/movie.dart';

enum MovieDetailsStatus { loading, loaded, failure }

/// State of [MovieDetailsCubit].
///
/// [movie] is ALWAYS available: it starts as the movie passed from the
/// previous screen (so the poster/title appear instantly) and is replaced
/// by the full details once they load.
///
/// The two requests are independent, each with its own status:
/// - [status] / [errorMessage]: the full details (cast, screenshots...).
/// - [similarStatus] / [similarErrorMessage]: the "Similar" movies.
/// A failure of one never hides the data of the other.
class MovieDetailsState {
  const MovieDetailsState({
    required this.movie,
    this.status = MovieDetailsStatus.loading,
    this.similar = const [],
    this.errorMessage,
    this.similarStatus = MovieDetailsStatus.loading,
    this.similarErrorMessage,
  });

  final Movie movie;

  /// Status of the full details request.
  final MovieDetailsStatus status;

  final List<Movie> similar;

  /// Details error (only meaningful when [status] is failure).
  final String? errorMessage;

  /// Status of the similar movies request.
  final MovieDetailsStatus similarStatus;

  /// Similar error (only meaningful when [similarStatus] is failure).
  final String? similarErrorMessage;

  /// Marks "argument not passed" in [copyWith], so that `null` can be
  /// passed explicitly to CLEAR an error message.
  static const Object _unchanged = Object();

  /// Every field not passed keeps its value. The error messages can be
  /// cleared by passing `null` explicitly.
  MovieDetailsState copyWith({
    Movie? movie,
    MovieDetailsStatus? status,
    List<Movie>? similar,
    Object? errorMessage = _unchanged,
    MovieDetailsStatus? similarStatus,
    Object? similarErrorMessage = _unchanged,
  }) {
    return MovieDetailsState(
      movie: movie ?? this.movie,
      status: status ?? this.status,
      similar: similar ?? this.similar,
      errorMessage: identical(errorMessage, _unchanged)
          ? this.errorMessage
          : errorMessage as String?,
      similarStatus: similarStatus ?? this.similarStatus,
      similarErrorMessage: identical(similarErrorMessage, _unchanged)
          ? this.similarErrorMessage
          : similarErrorMessage as String?,
    );
  }
}
