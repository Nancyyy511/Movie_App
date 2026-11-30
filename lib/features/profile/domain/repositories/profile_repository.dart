import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// CONTRACT for a user's personal data, all owned by their Firebase UID:
/// - the profile (`users/{uid}` in Firestore),
/// - the Watch List (`users/{uid}/watchlist/{movieId}`),
/// - the Watch History (`users/{uid}/watchHistory/{movieId}`).
///
/// Everything is permanent and per user: it survives logout, app restarts,
/// reinstalls and other devices. It only reads and writes; the RULES live in
/// the use cases. Every method may throw a `Failure`.
abstract class ProfileRepository {
  // ---- Profile ------------------------------------------------------------

  /// The profile of [uid], or null if it has no profile document yet.
  Future<UserProfile?> getProfile(String uid);

  /// Creates the profile ONLY if [profile.uid] has none yet, atomically.
  /// Returns the stored profile: the new one, or the EXISTING one, which is
  /// never overwritten.
  Future<UserProfile> createProfileIfAbsent(UserProfile profile);

  /// Saves edits of an existing profile (name, phone, avatar).
  Future<void> updateProfile(UserProfile profile);

  // ---- Watch List ---------------------------------------------------------

  /// The user's saved movies, most recently saved first.
  Future<List<Movie>> getWatchList(String uid);

  /// Saves [movie] (one entry per movie: saving again is harmless).
  Future<void> addToWatchList(String uid, Movie movie);

  Future<void> removeFromWatchList(String uid, int movieId);

  // ---- Watch History ------------------------------------------------------

  /// The movies the user opened, most recently watched first.
  Future<List<Movie>> getHistory(String uid);

  /// Records that the user watched [movie] now (one entry per movie; the
  /// last-watched time is updated).
  Future<void> recordWatched(String uid, Movie movie);
}
