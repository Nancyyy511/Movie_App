import 'package:movie/features/movies/domain/entities/movie.dart';

/// States of [SearchCubit].
sealed class SearchState {
  const SearchState();
}

/// Nothing typed yet -> popcorn illustration.
class SearchInitial extends SearchState {
  const SearchInitial();
}

class SearchLoading extends SearchState {
  const SearchLoading();
}

class SearchLoaded extends SearchState {
  const SearchLoaded(this.results);

  final List<Movie> results;
}

/// A query was typed but nothing matched.
class SearchEmpty extends SearchState {
  const SearchEmpty();
}

class SearchError extends SearchState {
  const SearchError(this.message);

  final String message;
}
