import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:movie/core/error/failure.dart';
import 'package:movie/features/profile/data/models/user_profile_model.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// Permanent storage of user profiles.
///
/// Implementations may throw Firestore's [FirebaseException]; the
/// repository converts it into a [Failure].
abstract class ProfileRemoteDataSource {
  /// The profile of [uid], or null if the document does not exist.
  Future<UserProfile?> fetchProfile(String uid);

  /// Writes [profile] only if no document exists yet. Returns what is
  /// stored afterwards (the existing profile wins).
  Future<UserProfile> createProfileIfAbsent(UserProfile profile);

  /// Updates the editable fields of an existing profile.
  Future<void> updateProfile(UserProfile profile);
}

/// Production implementation: Cloud Firestore, collection `users`,
/// document ID = Firebase Auth UID.
class FirestoreProfileRemoteDataSource implements ProfileRemoteDataSource {
  FirestoreProfileRemoteDataSource({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Only touched when a method runs (Firebase is initialized by then).
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  static const String collection = 'users';

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.collection(collection).doc(uid);

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    final snapshot = await _doc(uid).get();
    final data = snapshot.data();
    return data == null ? null : UserProfileModel.fromMap(uid, data);
  }

  @override
  Future<UserProfile> createProfileIfAbsent(UserProfile profile) {
    final ref = _doc(profile.uid);
    // A transaction makes "read, then create if missing" atomic: an
    // existing profile is never overwritten, even by two devices at once.
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final existing = snapshot.data();
      if (existing != null) {
        return UserProfileModel.fromMap(profile.uid, existing);
      }
      transaction.set(ref, {
        ...UserProfileModel.toCreateMap(profile),
        UserProfileModel.createdAtField: FieldValue.serverTimestamp(),
        UserProfileModel.updatedAtField: FieldValue.serverTimestamp(),
      });
      return profile;
    });
  }

  @override
  Future<void> updateProfile(UserProfile profile) {
    return _doc(profile.uid).update({
      ...UserProfileModel.toUpdateMap(profile),
      UserProfileModel.updatedAtField: FieldValue.serverTimestamp(),
    });
  }
}

/// Used where Firebase is NOT configured (web, Windows, macOS) and as the
/// default in tests: every call fails with a clear message.
class UnavailableProfileRemoteDataSource implements ProfileRemoteDataSource {
  const UnavailableProfileRemoteDataSource();

  static const Failure _failure = Failure(
    'Profiles are not available on this device.',
  );

  @override
  Future<UserProfile?> fetchProfile(String uid) => Future.error(_failure);

  @override
  Future<UserProfile> createProfileIfAbsent(UserProfile profile) =>
      Future.error(_failure);

  @override
  Future<void> updateProfile(UserProfile profile) => Future.error(_failure);
}
