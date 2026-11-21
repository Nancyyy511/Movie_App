import 'package:movie/features/movies/domain/entities/movie.dart';

enum BrowseStatus { loading, loaded, failure }

/// State of [BrowseCubit].
///
/// One class (not sealed) because the genre chips are ALWAYS visible;
/// only the grid below them changes with [status].
class BrowseState {
  const BrowseState({
    required this.genres,
    required this.selectedGenre,
    this.status = BrowseStatus.loading,
    this.movies = const [],
    this.errorMessage,
  });

  final List<String> genres;
  final String selectedGenre;
  final BrowseStatus status;
  final List<Movie> movies;
  final String? errorMessage;

  BrowseState copyWith({
    String? selectedGenre,
    BrowseStatus? status,
    List<Movie>? movies,
    String? errorMessage,
  }) {
    return BrowseState(
      genres: genres,
      selectedGenre: selectedGenre ?? this.selectedGenre,
      status: status ?? this.status,
      movies: movies ?? this.movies,
      errorMessage: errorMessage,
    );
  }
}
