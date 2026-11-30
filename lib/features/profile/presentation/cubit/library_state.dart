import 'package:movie/features/movies/domain/entities/movie.dart';

/// State of [LibraryCubit]: the signed-in user's Watch List and History.
///
/// One immutable class (not sealed) because the lists are always shown;
/// an optional [errorMessage] reports a failed load/save without hiding
/// them.
class LibraryState {
  const LibraryState({
    this.uid,
    this.watchList = const [],
    this.history = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  /// Whose lists these are (null = nobody signed in).
  final String? uid;
  final List<Movie> watchList;
  final List<Movie> history;

  /// True while the lists of [uid] are being fetched.
  final bool isLoading;
  final String? errorMessage;

  bool isInWatchList(Movie movie) => watchList.contains(movie);

  /// Copy with some fields changed. [errorMessage] is cleared unless given.
  LibraryState copyWith({
    List<Movie>? watchList,
    List<Movie>? history,
    bool? isLoading,
    String? errorMessage,
  }) {
    return LibraryState(
      uid: uid,
      watchList: watchList ?? this.watchList,
      history: history ?? this.history,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}
