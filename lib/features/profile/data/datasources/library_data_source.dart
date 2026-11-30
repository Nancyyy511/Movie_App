import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/data/models/library_movie_model.dart';

/// Where each user's Watch List and Watch History are stored, by UID.
///
/// Implementations may throw Firestore's [FirebaseException]; the
/// repository converts it into a `Failure`.
abstract class LibraryDataSource {
  Future<List<Movie>> fetchWatchList(String uid);
  Future<void> saveToWatchList(String uid, Movie movie);
  Future<void> removeFromWatchList(String uid, int movieId);

  Future<List<Movie>> fetchHistory(String uid);
  Future<void> saveWatched(String uid, Movie movie);
}

/// Production implementation: Cloud Firestore.
///
/// - `users/{uid}/watchlist/{movieId}`    (timestamp: `savedAt`)
/// - `users/{uid}/watchHistory/{movieId}` (timestamp: `watchedAt`)
///
/// The document ID is the YTS movie id, so a movie is listed once; saving
/// it again just rewrites the same document with a new server timestamp.
class FirestoreLibraryDataSource implements LibraryDataSource {
  FirestoreLibraryDataSource({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Only touched when a method runs (Firebase is initialized by then).
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  static const String watchListCollection = 'watchlist';
  static const String historyCollection = 'watchHistory';

  CollectionReference<Map<String, dynamic>> _collection(
    String uid,
    String name,
  ) => _firestore.collection('users').doc(uid).collection(name);

  Future<List<Movie>> _fetch(String uid, String name, String timeField) async {
    final snapshot = await _collection(
      uid,
      name,
    ).orderBy(timeField, descending: true).get();
    return [
      for (final doc in snapshot.docs) ?LibraryMovieModel.fromMap(doc.data()),
    ];
  }

  Future<void> _save(String uid, String name, String timeField, Movie movie) {
    return _collection(uid, name).doc(LibraryMovieModel.docId(movie.id)).set({
      ...LibraryMovieModel.toMap(movie),
      timeField: FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<List<Movie>> fetchWatchList(String uid) =>
      _fetch(uid, watchListCollection, LibraryMovieModel.savedAtField);

  @override
  Future<void> saveToWatchList(String uid, Movie movie) =>
      _save(uid, watchListCollection, LibraryMovieModel.savedAtField, movie);

  @override
  Future<void> removeFromWatchList(String uid, int movieId) => _collection(
    uid,
    watchListCollection,
  ).doc(LibraryMovieModel.docId(movieId)).delete();

  @override
  Future<List<Movie>> fetchHistory(String uid) =>
      _fetch(uid, historyCollection, LibraryMovieModel.watchedAtField);

  @override
  Future<void> saveWatched(String uid, Movie movie) =>
      _save(uid, historyCollection, LibraryMovieModel.watchedAtField, movie);
}

/// Keeps every user's lists in memory, separated by UID. Used by tests and
/// where Firebase is not configured. Honest about it: NOT persistent.
class InMemoryLibraryDataSource implements LibraryDataSource {
  // uid -> (movieId -> movie); the most recently saved entry is LAST.
  final Map<String, Map<int, Movie>> _watchLists = {};
  final Map<String, Map<int, Movie>> _histories = {};

  static List<Movie> _newestFirst(Map<int, Movie>? entries) =>
      List.unmodifiable((entries?.values ?? const <Movie>[]).toList().reversed);

  static void _putLast(
    Map<String, Map<int, Movie>> store,
    String uid,
    Movie m,
  ) {
    final entries = store.putIfAbsent(uid, () => {});
    entries
      ..remove(m.id)
      ..[m.id] = m;
  }

  @override
  Future<List<Movie>> fetchWatchList(String uid) async =>
      _newestFirst(_watchLists[uid]);

  @override
  Future<void> saveToWatchList(String uid, Movie movie) async =>
      _putLast(_watchLists, uid, movie);

  @override
  Future<void> removeFromWatchList(String uid, int movieId) async =>
      _watchLists[uid]?.remove(movieId);

  @override
  Future<List<Movie>> fetchHistory(String uid) async =>
      _newestFirst(_histories[uid]);

  @override
  Future<void> saveWatched(String uid, Movie movie) async =>
      _putLast(_histories, uid, movie);
}
