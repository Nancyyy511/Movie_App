import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_state.dart';

/// The single source of truth for the Watch List and History.
///
/// Provided above MaterialApp: Movie Details writes to it (bookmark,
/// history) and the Profile tab reads it - both update instantly.
class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit({
    required this._getLibrary,
    required this._toggleWatchList,
    required this._addToHistory,
    required this._clearLibrary,
  }) : super(const LibraryState());

  final GetLibraryUseCase _getLibrary;
  final ToggleWatchListUseCase _toggleWatchList;
  final AddToHistoryUseCase _addToHistory;
  final ClearLibraryUseCase _clearLibrary;

  Future<void> load() => _run(() async {
    final library = await _getLibrary();
    emit(
      state.copyWith(watchList: library.watchList, history: library.history),
    );
  });

  /// Returns true if the movie is now IN the watch list, false if it was
  /// removed, or null if saving failed (see [LibraryState.errorMessage]).
  Future<bool?> toggleWatchList(Movie movie) async {
    bool? added;
    await _run(() async {
      final updated = await _toggleWatchList(movie);
      emit(state.copyWith(watchList: updated));
      added = updated.contains(movie);
    });
    return added;
  }

  Future<void> addToHistory(Movie movie) => _run(() async {
    emit(state.copyWith(history: await _addToHistory(movie)));
  });

  Future<void> clear() => _run(() async {
    await _clearLibrary();
    emit(const LibraryState());
  });

  /// Runs [action]; a [Failure] keeps the lists and sets an error message.
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on Failure catch (failure) {
      if (!isClosed) emit(state.copyWith(errorMessage: failure.message));
    }
  }
}
