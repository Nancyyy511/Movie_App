import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/data/datasources/profile_local_data_source.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';

/// Implements the domain [ProfileRepository] with a [ProfileLocalDataSource],
/// converting storage errors into [Failure]s.
class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._dataSource);

  final ProfileLocalDataSource _dataSource;

  @override
  Future<UserProfile> getProfile() => _guard(_dataSource.readProfile);

  @override
  Future<void> saveProfile(UserProfile profile) =>
      _guard(() => _dataSource.writeProfile(profile));

  @override
  Future<List<Movie>> getWatchList() => _guard(_dataSource.readWatchList);

  @override
  Future<void> saveWatchList(List<Movie> movies) =>
      _guard(() => _dataSource.writeWatchList(movies));

  @override
  Future<List<Movie>> getHistory() => _guard(_dataSource.readHistory);

  @override
  Future<void> saveHistory(List<Movie> movies) =>
      _guard(() => _dataSource.writeHistory(movies));

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Failure {
      rethrow;
    } catch (error) {
      throw Failure(
        'Could not save your data. Please try again.',
        cause: error,
      );
    }
  }
}
