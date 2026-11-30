import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// One horizontal "genre" row on Home, with its own pagination.
class HomeSection {
  const HomeSection({required this.genre, required this.feed});

  final String genre;

  /// The loaded pages of this row and their paging state.
  final PagedMovies feed;

  /// All movies loaded so far in this row.
  List<Movie> get movies => feed.movies;

  /// The same row with another [feed].
  HomeSection withFeed(PagedMovies feed) =>
      HomeSection(genre: genre, feed: feed);
}

/// States of [HomeCubit].
///
/// Loading / Error describe the FIRST load of the whole tab. Later pages
/// have their own loading / error fields inside each feed, so a failing
/// row never hides the rest of Home.
sealed class HomeState {
  const HomeState();
}

class HomeLoading extends HomeState {
  const HomeLoading();
}

class HomeLoaded extends HomeState {
  const HomeLoaded({required this.featuredFeed, required this.sections});

  /// The poster carousel's pages and their paging state.
  final PagedMovies featuredFeed;

  /// "Action", "Sci-Fi"... rows (each with "See More" and its own feed).
  final List<HomeSection> sections;

  /// Movies in the poster carousel.
  List<Movie> get featured => featuredFeed.movies;

  /// The row of [genre], or `null` if it is not shown.
  HomeSection? section(String genre) {
    for (final section in sections) {
      if (section.genre == genre) return section;
    }
    return null;
  }

  HomeLoaded copyWith({
    PagedMovies? featuredFeed,
    List<HomeSection>? sections,
  }) {
    return HomeLoaded(
      featuredFeed: featuredFeed ?? this.featuredFeed,
      sections: sections ?? this.sections,
    );
  }
}

class HomeError extends HomeState {
  const HomeError(this.message);

  final String message;
}
