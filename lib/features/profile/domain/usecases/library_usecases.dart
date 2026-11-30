import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';

/// The signed-in user's Watch List and History (the two Profile tabs),
/// stored per Firebase UID.

/// Loads both lists of [uid] at once.
class GetLibraryUseCase {
  const GetLibraryUseCase(this._repository);

  final ProfileRepository _repository;

  Future<({List<Movie> watchList, List<Movie> history})> call(
    String uid,
  ) async {
    // Both reads run at the same time. Future.wait rethrows the FIRST error
    // as is (a Failure), unlike a record's `.wait`, which wraps it.
    final lists = await Future.wait([
      _repository.getWatchList(uid),
      _repository.getHistory(uid),
    ]);
    return (watchList: lists[0], history: lists[1]);
  }
}

/// Adds a movie to the Watch List, or removes it if it is already saved.
///
/// [isSaved] is what the user currently sees (the bookmark state), so the
/// action matches the icon they tapped. Returns true if the movie is now
/// saved.
class ToggleWatchListUseCase {
  const ToggleWatchListUseCase(this._repository);

  final ProfileRepository _repository;

  Future<bool> call(String uid, Movie movie, {required bool isSaved}) async {
    if (isSaved) {
      await _repository.removeFromWatchList(uid, movie.id);
      return false;
    }
    await _repository.addToWatchList(uid, movie);
    return true;
  }
}

/// Records that the user opened a movie (newest first, one entry per movie;
/// opening it again only updates the last-watched time).
class AddToHistoryUseCase {
  const AddToHistoryUseCase(this._repository);

  final ProfileRepository _repository;

  Future<void> call(String uid, Movie movie) =>
      _repository.recordWatched(uid, movie);
}
