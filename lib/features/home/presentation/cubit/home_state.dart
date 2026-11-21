import 'package:movie/features/movies/domain/entities/movie.dart';

/// One horizontal "genre" row on Home.
class HomeSection {
  const HomeSection({required this.genre, required this.movies});

  final String genre;
  final List<Movie> movies;
}

/// States of [HomeCubit].
sealed class HomeState {
  const HomeState();
}

class HomeLoading extends HomeState {
  const HomeLoading();
}

class HomeLoaded extends HomeState {
  const HomeLoaded({required this.featured, required this.sections});

  /// Movies in the poster carousel.
  final List<Movie> featured;

  /// "Action", "Sci-Fi"... rows (each with "See More").
  final List<HomeSection> sections;
}

class HomeError extends HomeState {
  const HomeError(this.message);

  final String message;
}
