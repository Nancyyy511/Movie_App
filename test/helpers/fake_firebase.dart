import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/domain/repositories/auth_repository.dart';
import 'package:movie/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

/// TEST-ONLY stand-ins for Firebase Auth and Cloud Firestore.
///
/// They implement the same data-source interfaces as the real Firebase
/// classes and throw the REAL SDK exception types (FirebaseAuthException,
/// GoogleSignInException, FirebaseException), so the production error
/// mapping, repositories, use cases and cubits run unchanged. No network,
/// no Firebase project, no credentials.

class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  FakeAuthRemoteDataSource({AuthUser? signedIn}) : _current = signedIn {
    if (signedIn != null) {
      _accounts[signedIn.email ?? signedIn.uid] = (
        password: 'password1',
        user: signedIn,
      );
    }
  }

  final Map<String, ({String password, AuthUser user})> _accounts = {};
  final _changes = StreamController<AuthUser?>.broadcast();
  AuthUser? _current;
  int _nextUid = 1;

  // ---- Configuration -----------------------------------------------------
  /// Thrown by the matching call when set (then left in place).
  Object? createError;
  Object? signInError;
  Object? googleError;
  Object? resetError;
  Object? signOutError;
  Object? deleteError;

  /// The account Google returns, and whether Firebase reports it as new.
  AuthUser? googleUser;
  bool googleIsNew = false;

  /// When set, every action waits for it (to observe loading states).
  Completer<void>? gate;

  // ---- Observation -------------------------------------------------------
  int createCalls = 0;
  int signInCalls = 0;
  int googleCalls = 0;
  int resetCalls = 0;
  int signOutCalls = 0;
  int deleteCalls = 0;
  String? lastResetEmail;

  /// Adds an email/password account (not signed in).
  void addAccount(AuthUser user, {String password = 'password1'}) =>
      _accounts[user.email!] = (password: password, user: user);

  void _set(AuthUser? user) {
    _current = user;
    _changes.add(user);
  }

  Future<void> _wait() async {
    final g = gate;
    if (g != null) await g.future;
  }

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  AuthUser? get currentUser => _current;

  @override
  Future<AuthUser> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    createCalls++;
    await _wait();
    if (createError != null) throw createError!;
    if (_accounts.containsKey(email)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final user = AuthUser(
      uid: 'uid-${_nextUid++}',
      email: email,
      displayName: name,
    );
    _accounts[email] = (password: password, user: user);
    _set(user);
    return user;
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    await _wait();
    if (signInError != null) throw signInError!;
    final account = _accounts[email];
    if (account == null || account.password != password) {
      // What Firebase returns with email enumeration protection.
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    _set(account.user);
    return account.user;
  }

  @override
  Future<GoogleSignInResult> signInWithGoogle() async {
    googleCalls++;
    await _wait();
    if (googleError != null) throw googleError!;
    final user = googleUser!;
    _set(user);
    return GoogleSignInResult(user: user, isNewUser: googleIsNew);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    resetCalls++;
    lastResetEmail = email;
    await _wait();
    if (resetError != null) throw resetError!;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (signOutError != null) throw signOutError!;
    _set(null);
  }

  @override
  Future<void> deleteCurrentUser() async {
    deleteCalls++;
    if (deleteError != null) throw deleteError!;
    final user = _current;
    if (user != null) _accounts.remove(user.email);
    _set(null);
  }
}

/// In-memory stand-in for the Firestore `users` collection.
class FakeProfileRemoteDataSource implements ProfileRemoteDataSource {
  FakeProfileRemoteDataSource([Iterable<UserProfile> initial = const []]) {
    for (final p in initial) {
      docs[p.uid] = p;
    }
  }

  final Map<String, UserProfile> docs = {};

  Object? fetchError;
  Object? createError;
  Object? updateError;

  int fetchCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    fetchCalls++;
    if (fetchError != null) throw fetchError!;
    return docs[uid];
  }

  @override
  Future<UserProfile> createProfileIfAbsent(UserProfile profile) async {
    createCalls++;
    if (createError != null) throw createError!;
    return docs.putIfAbsent(profile.uid, () => profile);
  }

  @override
  Future<void> updateProfile(UserProfile profile) async {
    updateCalls++;
    if (updateError != null) throw updateError!;
    if (!docs.containsKey(profile.uid)) {
      throw StateError('no document for ${profile.uid}');
    }
    docs[profile.uid] = profile;
  }
}

/// A signed-in user with a stored profile, wired into [AppDependencies].
class SignedInSession {
  SignedInSession._(this.dependencies, this.auth, this.profiles);

  factory SignedInSession({UserProfile? profile}) {
    final p = profile ?? defaultProfile;
    final auth = FakeAuthRemoteDataSource(
      signedIn: AuthUser(uid: p.uid, email: p.email, displayName: p.name),
    );
    final profiles = FakeProfileRemoteDataSource([p]);
    return SignedInSession._(
      AppDependencies(authDataSource: auth, profileRemoteDataSource: profiles),
      auth,
      profiles,
    );
  }

  static const UserProfile defaultProfile = UserProfile(
    uid: 'uid-john',
    name: 'John Safwat',
    email: 'john@example.com',
    phone: '01200000000',
    avatarIndex: 0,
  );

  final AppDependencies dependencies;
  final FakeAuthRemoteDataSource auth;
  final FakeProfileRemoteDataSource profiles;
}

/// Signed-out app with working (fake) auth and profile storage.
({
  AppDependencies dependencies,
  FakeAuthRemoteDataSource auth,
  FakeProfileRemoteDataSource profiles,
})
signedOutSession() {
  final auth = FakeAuthRemoteDataSource();
  final profiles = FakeProfileRemoteDataSource();
  return (
    dependencies: AppDependencies(
      authDataSource: auth,
      profileRemoteDataSource: profiles,
    ),
    auth: auth,
    profiles: profiles,
  );
}
