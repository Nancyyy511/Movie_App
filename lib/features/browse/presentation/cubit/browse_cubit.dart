import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/movies/domain/entities/movie_genres.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';

/// Owns the selected genre and its movies.
///
/// Provided by MainLayout, so Home's "See More" can call [selectGenre]
/// and then switch to the Browse tab.
class BrowseCubit extends Cubit<BrowseState> {
  BrowseCubit({required this._getMoviesByGenre})
    : super(
        BrowseState(
          genres: MovieGenres.all,
          selectedGenre: MovieGenres.all.first, // "Action", first tab in Figma
        ),
      );

  final GetMoviesByGenreUseCase _getMoviesByGenre;

  /// Loads the genre that is currently selected (first load / Try Again).
  Future<void> load() => selectGenre(state.selectedGenre);

  Future<void> selectGenre(String genre) async {
    emit(
      state.copyWith(
        selectedGenre: genre,
        status: BrowseStatus.loading,
        movies: const [],
      ),
    );
    try {
      final movies = await _getMoviesByGenre(genre);
      // Ignore the answer if the user picked another genre meanwhile.
      if (isClosed || state.selectedGenre != genre) return;
      emit(state.copyWith(status: BrowseStatus.loaded, movies: movies));
    } on Failure catch (failure) {
      if (isClosed || state.selectedGenre != genre) return;
      emit(
        state.copyWith(
          status: BrowseStatus.failure,
          errorMessage: failure.message,
        ),
      );
    }
  }
}
