import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';

/// Loads everything the Home tab shows: the carousel + the genre rows.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit({required this._getMovies, required this._getMoviesByGenre})
    : super(const HomeLoading());

  final GetMoviesUseCase _getMovies;
  final GetMoviesByGenreUseCase _getMoviesByGenre;

  /// Genres that get their own row on Home (a Home UI choice, so it lives
  /// in this feature, not in the movies domain).
  static const List<String> sectionGenres = ['Action', 'Sci-Fi', 'Animation'];

  Future<void> load() async {
    emit(const HomeLoading());
    try {
      final featured = await _getMovies();
      final sections = <HomeSection>[
        for (final genre in sectionGenres)
          HomeSection(genre: genre, movies: await _getMoviesByGenre(genre)),
      ];
      if (isClosed) return;
      emit(
        HomeLoaded(
          featured: featured,
          // Hide empty rows instead of showing a blank strip.
          sections: sections.where((s) => s.movies.isNotEmpty).toList(),
        ),
      );
    } on Failure catch (failure) {
      if (!isClosed) emit(HomeError(failure.message));
    }
  }
}
