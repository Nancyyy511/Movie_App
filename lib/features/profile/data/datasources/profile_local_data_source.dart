import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// Where the profile and the user's movie lists are stored.
///
/// Today: [InMemoryProfileDataSource] (lost when the app restarts).
/// Later: a shared_preferences / Firebase / backend implementation of this
/// same interface; only `AppDependencies` will change.
abstract class ProfileLocalDataSource {
  Future<UserProfile> readProfile();
  Future<void> writeProfile(UserProfile profile);

  Future<List<Movie>> readWatchList();
  Future<void> writeWatchList(List<Movie> movies);

  Future<List<Movie>> readHistory();
  Future<void> writeHistory(List<Movie> movies);
}

/// Keeps everything in memory. Honest about it: this is NOT persistence and
/// NOT authentication - it only lets the UI work before the backend exists.
class InMemoryProfileDataSource implements ProfileLocalDataSource {
  InMemoryProfileDataSource({UserProfile? initialProfile})
    : _profile = initialProfile ?? defaultProfile;

  /// Placeholder profile shown before the user registers.
  static const UserProfile defaultProfile = UserProfile(
    name: 'John Safwat',
    email: 'john@example.com',
    phone: '01200000000',
    avatarIndex: 0,
  );

  UserProfile _profile;
  List<Movie> _watchList = const [];
  List<Movie> _history = const [];

  @override
  Future<UserProfile> readProfile() async => _profile;

  @override
  Future<void> writeProfile(UserProfile profile) async => _profile = profile;

  // Lists are copied in and out so callers can't change the stored data
  // by accident.
  @override
  Future<List<Movie>> readWatchList() async => List.unmodifiable(_watchList);

  @override
  Future<void> writeWatchList(List<Movie> movies) async =>
      _watchList = List.unmodifiable(movies);

  @override
  Future<List<Movie>> readHistory() async => List.unmodifiable(_history);

  @override
  Future<void> writeHistory(List<Movie> movies) async =>
      _history = List.unmodifiable(movies);
}
