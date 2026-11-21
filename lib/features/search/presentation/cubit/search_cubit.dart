import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/usecases/search_movies_usecase.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';

/// Searches movies as the user types.
///
/// The Search feature has no data/domain layer of its own: it reuses the
/// movies feature's [SearchMoviesUseCase].
class SearchCubit extends Cubit<SearchState> {
  SearchCubit({required this._searchMovies}) : super(const SearchInitial());

  final SearchMoviesUseCase _searchMovies;

  /// The latest query. With a real API, answers can arrive out of order;
  /// results for an older query are ignored.
  String _latestQuery = '';

  /// Re-runs the latest query (used by "Try Again").
  Future<void> retry() => search(_latestQuery);

  Future<void> search(String query) async {
    _latestQuery = query;
    if (query.trim().isEmpty) {
      emit(const SearchInitial());
      return;
    }
    emit(const SearchLoading());
    try {
      final results = await _searchMovies(query);
      if (isClosed || query != _latestQuery) return; // outdated answer
      emit(results.isEmpty ? const SearchEmpty() : SearchLoaded(results));
    } on Failure catch (failure) {
      if (isClosed || query != _latestQuery) return;
      emit(SearchError(failure.message));
    }
  }
}
