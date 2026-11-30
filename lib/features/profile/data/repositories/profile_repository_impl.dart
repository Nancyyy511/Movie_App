import 'package:firebase_core/firebase_core.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';

/// Implements the domain [ProfileRepository]:
/// - the profile with a [ProfileRemoteDataSource] (Firestore),
/// - the Watch List / History with a [LibraryDataSource] (Firestore),
/// converting every storage error into a [Failure] with a safe message.
class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._remote, this._library);

  final ProfileRemoteDataSource _remote;
  final LibraryDataSource _library;

  @override
  Future<UserProfile?> getProfile(String uid) =>
      _guard(() => _remote.fetchProfile(uid));

  @override
  Future<UserProfile> createProfileIfAbsent(UserProfile profile) =>
      _guard(() => _remote.createProfileIfAbsent(profile));

  @override
  Future<void> updateProfile(UserProfile profile) =>
      _guard(() => _remote.updateProfile(profile));

  @override
  Future<List<Movie>> getWatchList(String uid) =>
      _guard(() => _library.fetchWatchList(uid));

  @override
  Future<void> addToWatchList(String uid, Movie movie) =>
      _guard(() => _library.saveToWatchList(uid, movie));

  @override
  Future<void> removeFromWatchList(String uid, int movieId) =>
      _guard(() => _library.removeFromWatchList(uid, movieId));

  @override
  Future<List<Movie>> getHistory(String uid) =>
      _guard(() => _library.fetchHistory(uid));

  @override
  Future<void> recordWatched(String uid, Movie movie) =>
      _guard(() => _library.saveWatched(uid, movie));

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Failure {
      rethrow;
    } on FirebaseException catch (error) {
      throw fromFirestore(error);
    } catch (error) {
      throw Failure(
        'Could not save your data. Please try again.',
        cause: error,
      );
    }
  }

  /// Firestore error codes -> safe messages (raw text is kept as `cause`).
  static Failure fromFirestore(FirebaseException error) {
    final message = switch (error.code) {
      'permission-denied' || 'unauthenticated' =>
        'You do not have permission to access this data. '
            'Please sign in again.',
      'unavailable' || 'deadline-exceeded' =>
        'No internet connection. Check your connection and try again.',
      'not-found' => 'Your data was not found.',
      _ => 'Could not load your data. Please try again.',
    };
    return Failure(message, cause: error);
  }
}
