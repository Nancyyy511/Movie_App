import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_state.dart';
import 'package:movie/features/movies/domain/usecases/get_movie_details_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_similar_movies_usecase.dart';

/// Loads the full details and the similar movies of ONE movie.
///
/// Created per Details route (see AppRouter), so each opened movie,
/// including one opened from "Similar", has its own cubit.
class MovieDetailsCubit extends Cubit<MovieDetailsState> {
  MovieDetailsCubit({
    required Movie movie,
    required this._getMovieDetails,
    required this._getSimilarMovies,
  }) : super(MovieDetailsState(movie: movie));

  final GetMovieDetailsUseCase _getMovieDetails;
  final GetSimilarMoviesUseCase _getSimilarMovies;

  Future<void> load() async {
    emit(state.copyWith(status: MovieDetailsStatus.loading));
    try {
      final details = await _getMovieDetails(state.movie.id);
      final similar = await _getSimilarMovies(state.movie.id);
      // The user may have left the screen while we were waiting.
      if (isClosed) return;
      emit(
        state.copyWith(
          movie: details,
          similar: similar,
          status: MovieDetailsStatus.loaded,
        ),
      );
    } on Failure catch (failure) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: MovieDetailsStatus.failure,
          errorMessage: failure.message,
        ),
      );
    }
  }
}
