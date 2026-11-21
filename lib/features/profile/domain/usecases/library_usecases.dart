import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';

/// The user's Watch List and History (the two Profile tabs).

/// Loads both lists at once.
class GetLibraryUseCase {
  const GetLibraryUseCase(this._repository);

  final ProfileRepository _repository;

  Future<({List<Movie> watchList, List<Movie> history})> call() async {
    return (
      watchList: await _repository.getWatchList(),
      history: await _repository.getHistory(),
    );
  }
}

/// Adds a movie to the Watch List, or removes it if it is already there.
///
/// Rule: newly added movies go to the top. Returns the updated list.
class ToggleWatchListUseCase {
  const ToggleWatchListUseCase(this._repository);

  final ProfileRepository _repository;

  Future<List<Movie>> call(Movie movie) async {
    final list = List<Movie>.of(await _repository.getWatchList());
    if (!list.remove(movie)) list.insert(0, movie);
    await _repository.saveWatchList(list);
    return list;
  }
}

/// Records that the user opened a movie.
///
/// Rules: newest first, and each movie appears only once.
/// Returns the updated list.
class AddToHistoryUseCase {
  const AddToHistoryUseCase(this._repository);

  final ProfileRepository _repository;

  Future<List<Movie>> call(Movie movie) async {
    final list = List<Movie>.of(await _repository.getHistory())..remove(movie);
    list.insert(0, movie);
    await _repository.saveHistory(list);
    return list;
  }
}

/// Clears the Watch List and History (Exit / Delete Account).
class ClearLibraryUseCase {
  const ClearLibraryUseCase(this._repository);

  final ProfileRepository _repository;

  Future<void> call() async {
    await _repository.saveWatchList(const []);
    await _repository.saveHistory(const []);
  }
}
