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
///
/// The two requests are independent: they start together, each updates
/// only its own part of the state, and each part has its own retry.
class MovieDetailsCubit extends Cubit<MovieDetailsState> {
  MovieDetailsCubit({
    required Movie movie,
    required this._getMovieDetails,
    required this._getSimilarMovies,
  }) : _listSummary = movie.summary,
       super(MovieDetailsState(movie: movie));

  /// Summary of the movie passed from the previous screen (fallback when
  /// the details have no summary, see [_withSummaryFallback]).
  final String _listSummary;

  final GetMovieDetailsUseCase _getMovieDetails;
  final GetSimilarMoviesUseCase _getSimilarMovies;

  /// Shown in both parts for an invalid id (no request is sent: YTS answers
  /// id <= 0 with an empty body).
  static const String notFoundMessage = 'Movie not found.';

  /// One counter per part. A request remembers the value it started with;
  /// if it changed when the answer arrives, a newer request of the SAME
  /// part was started meanwhile, so the answer is ignored. The parts never
  /// invalidate each other.
  int _detailsGeneration = 0;
  int _similarGeneration = 0;

  bool get _hasValidId => state.movie.id > 0;

  /// Loads both parts at the same time (first load).
  Future<void> load() async {
    if (isClosed) return;
    if (!_hasValidId) {
      emit(
        state.copyWith(
          status: MovieDetailsStatus.failure,
          errorMessage: notFoundMessage,
          similarStatus: MovieDetailsStatus.failure,
          similarErrorMessage: notFoundMessage,
        ),
      );
      return;
    }
    await Future.wait([_loadDetails(), _loadSimilar()]);
  }

  /// Requests the details again, only if they failed (and are not already
  /// being retried). The similar movies are not touched.
  Future<void> retryDetails() async {
    if (isClosed ||
        !_hasValidId ||
        state.status != MovieDetailsStatus.failure) {
      return;
    }
    await _loadDetails();
  }

  /// Requests the similar movies again, only if they failed (and are not
  /// already being retried). The details are not touched.
  Future<void> retrySimilar() async {
    if (isClosed ||
        !_hasValidId ||
        state.similarStatus != MovieDetailsStatus.failure) {
      return;
    }
    await _loadSimilar();
  }

  Future<void> _loadDetails() async {
    final generation = ++_detailsGeneration;
    // Emitted BEFORE the request: a second retry sees "loading" and stops.
    emit(
      state.copyWith(status: MovieDetailsStatus.loading, errorMessage: null),
    );
    try {
      final details = await _getMovieDetails(state.movie.id);
      if (isClosed || generation != _detailsGeneration) return; // outdated
      emit(
        state.copyWith(
          movie: _withSummaryFallback(details),
          status: MovieDetailsStatus.loaded,
        ),
      );
    } on Failure catch (failure) {
      if (isClosed || generation != _detailsGeneration) return;
      emit(
        state.copyWith(
          status: MovieDetailsStatus.failure,
          errorMessage: failure.message,
        ),
      );
    }
  }

  /// [details] with the summary of the movie this cubit was opened with
  /// when the details have none (YTS sometimes sends an empty
  /// `description_full`, while the list endpoints sent a `summary`). A
  /// non-empty details summary always wins.
  Movie _withSummaryFallback(Movie details) {
    if (details.summary.trim().isNotEmpty || _listSummary.trim().isEmpty) {
      return details;
    }
    return Movie(
      id: details.id,
      title: details.title,
      year: details.year,
      posterUrl: details.posterUrl,
      backdropUrl: details.backdropUrl,
      rating: details.rating,
      runtimeMinutes: details.runtimeMinutes,
      likes: details.likes,
      genres: details.genres,
      summary: _listSummary,
      screenshots: details.screenshots,
      cast: details.cast,
    );
  }

  Future<void> _loadSimilar() async {
    final generation = ++_similarGeneration;
    emit(
      state.copyWith(
        similarStatus: MovieDetailsStatus.loading,
        similarErrorMessage: null,
      ),
    );
    try {
      final similar = await _getSimilarMovies(state.movie.id);
      if (isClosed || generation != _similarGeneration) return; // outdated
      emit(
        state.copyWith(
          similar: similar,
          similarStatus: MovieDetailsStatus.loaded,
        ),
      );
    } on Failure catch (failure) {
      if (isClosed || generation != _similarGeneration) return;
      emit(
        state.copyWith(
          similarStatus: MovieDetailsStatus.failure,
          similarErrorMessage: failure.message,
        ),
      );
    }
  }
}
