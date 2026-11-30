import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_state.dart';

/// The single source of truth for the SIGNED-IN user's Watch List and
/// History (stored per UID in Firestore).
///
/// Provided above MaterialApp: Movie Details writes to it (bookmark,
/// history) and the Profile tab reads it. MoviesApp calls [load] when a
/// user signs in (or a session is restored) and [clear] on logout.
///
/// Changes appear on screen at once and are saved in the background; if
/// saving fails they are undone and [LibraryState.errorMessage] is set.
class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit({
    required this._getLibrary,
    required this._toggleWatchList,
    required this._addToHistory,
  }) : super(const LibraryState());

  final GetLibraryUseCase _getLibrary;
  final ToggleWatchListUseCase _toggleWatchList;
  final AddToHistoryUseCase _addToHistory;

  static const String _signedOutMessage =
      'Sign in to save movies to your lists.';

  /// True if [uid] is still the user these lists belong to (a slow answer
  /// for a previous user must never be shown to the next one).
  bool _stillFor(String uid) => !isClosed && state.uid == uid;

  /// The load in progress, if any. Changes wait for it, otherwise a load
  /// that started before a change but answers after it would overwrite the
  /// change on screen.
  Future<void>? _loading;

  /// Waits for the current load (if any) and returns the signed-in uid, or
  /// null if nobody is signed in OR the user changed while waiting (a change
  /// made for one user must never land in another user's lists).
  Future<String?> _readyUid() async {
    final caller = state.uid;
    final loading = _loading;
    if (loading != null) await loading;
    if (isClosed || caller == null || state.uid != caller) return null;
    return caller;
  }

  /// Shows [uid]'s lists: starts EMPTY (never another user's lists), then
  /// fills them from storage.
  Future<void> load(String uid) => _loading = _load(uid);

  Future<void> _load(String uid) async {
    emit(LibraryState(uid: uid, isLoading: true));
    try {
      final library = await _getLibrary(uid);
      if (!_stillFor(uid)) return;
      emit(
        state.copyWith(
          watchList: library.watchList,
          history: library.history,
          isLoading: false,
        ),
      );
    } on Failure catch (failure) {
      if (!_stillFor(uid)) return;
      emit(state.copyWith(isLoading: false, errorMessage: failure.message));
    }
  }

  /// Returns true if the movie is now IN the watch list, false if it was
  /// removed, or null if saving failed or nobody is signed in (see
  /// [LibraryState.errorMessage]).
  Future<bool?> toggleWatchList(Movie movie) async {
    final uid = await _readyUid();
    if (uid == null) {
      emit(state.copyWith(errorMessage: _signedOutMessage));
      return null;
    }
    final before = state.watchList;
    final isSaved = state.isInWatchList(movie);
    // Show the change immediately.
    emit(
      state.copyWith(
        watchList: isSaved
            ? [...before.where((m) => m != movie)]
            : [movie, ...before.where((m) => m != movie)],
      ),
    );
    try {
      final saved = await _toggleWatchList(uid, movie, isSaved: isSaved);
      return saved;
    } on Failure catch (failure) {
      if (_stillFor(uid)) {
        emit(state.copyWith(watchList: before, errorMessage: failure.message));
      }
      return null;
    }
  }

  /// Records that the signed-in user opened [movie] (moves it to the top of
  /// History). Does nothing when nobody is signed in.
  Future<void> addToHistory(Movie movie) async {
    final uid = await _readyUid();
    if (uid == null) return;
    final before = state.history;
    emit(state.copyWith(history: [movie, ...before.where((m) => m != movie)]));
    try {
      await _addToHistory(uid, movie);
    } on Failure catch (failure) {
      if (_stillFor(uid)) {
        emit(state.copyWith(history: before, errorMessage: failure.message));
      }
    }
  }

  /// Logout: forgets the lists IN MEMORY only. The saved Watch List and
  /// History stay in storage and come back at the next sign-in.
  void clear() {
    _loading = null;
    emit(const LibraryState());
  }
}
