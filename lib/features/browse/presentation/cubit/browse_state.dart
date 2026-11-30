import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// State of the FIRST page of the selected genre. Later pages have their
/// own loading / error fields inside [BrowseState.feed].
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
    this.feed = const PagedMovies.empty(),
    this.errorMessage,
  });

  final List<String> genres;
  final String selectedGenre;
  final BrowseStatus status;

  /// The loaded pages of [selectedGenre] and their paging state.
  final PagedMovies feed;

  /// First-page error (shown full screen with "Try Again").
  final String? errorMessage;

  /// All movies loaded so far for [selectedGenre].
  List<Movie> get movies => feed.movies;

  BrowseState copyWith({
    String? selectedGenre,
    BrowseStatus? status,
    PagedMovies? feed,
    String? errorMessage,
  }) {
    return BrowseState(
      genres: genres,
      selectedGenre: selectedGenre ?? this.selectedGenre,
      status: status ?? this.status,
      feed: feed ?? this.feed,
      errorMessage: errorMessage,
    );
  }
}
