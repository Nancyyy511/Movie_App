import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// CONTRACT for the user's profile and personal movie lists.
///
/// It only reads and writes; the RULES (toggle, no duplicates, newest
/// first) live in the use cases, so they stay the same whatever storage
/// is used later (shared_preferences, Firebase, a backend...).
///
/// Every method may throw a `Failure`.
abstract class ProfileRepository {
  Future<UserProfile> getProfile();
  Future<void> saveProfile(UserProfile profile);

  Future<List<Movie>> getWatchList();
  Future<void> saveWatchList(List<Movie> movies);

  Future<List<Movie>> getHistory();
  Future<void> saveHistory(List<Movie> movies);
}
