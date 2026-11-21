import 'package:movie/features/movies/domain/entities/movie.dart';

/// State of [LibraryCubit]: the user's Watch List and History.
///
/// One immutable class (not sealed) because the lists are always shown;
/// an optional [errorMessage] reports a failed save without hiding them.
class LibraryState {
  const LibraryState({
    this.watchList = const [],
    this.history = const [],
    this.errorMessage,
  });

  final List<Movie> watchList;
  final List<Movie> history;
  final String? errorMessage;

  bool isInWatchList(Movie movie) => watchList.contains(movie);

  /// Copy with some fields changed. [errorMessage] is cleared unless given.
  LibraryState copyWith({
    List<Movie>? watchList,
    List<Movie>? history,
    String? errorMessage,
  }) {
    return LibraryState(
      watchList: watchList ?? this.watchList,
      history: history ?? this.history,
      errorMessage: errorMessage,
    );
  }
}
