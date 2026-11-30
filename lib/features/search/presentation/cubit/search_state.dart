import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// States of [SearchCubit].
///
/// Initial / Loading / Empty / Error describe the FIRST page of a query.
/// Later pages have their own loading / error fields inside
/// [SearchLoaded.feed], so the results stay on screen while they load.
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
  const SearchLoaded(this.feed);

  /// The loaded pages of the current query and their paging state.
  final PagedMovies feed;

  /// All results loaded so far.
  List<Movie> get results => feed.movies;
}

/// A query was typed but nothing matched.
class SearchEmpty extends SearchState {
  const SearchEmpty();
}

class SearchError extends SearchState {
  const SearchError(this.message);

  final String message;
}
