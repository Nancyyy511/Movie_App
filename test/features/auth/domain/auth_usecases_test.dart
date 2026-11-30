import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:movie/features/auth/data/auth_error_mapper.dart';
import 'package:movie/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/domain/usecases/auth_usecases.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';

import '../../../helpers/fake_firebase.dart';

Matcher failsWith(AuthErrorCode code) =>
    throwsA(isA<AuthFailure>().having((f) => f.code, 'code', code));

void main() {
  late FakeAuthRemoteDataSource auth;
  late FakeProfileRemoteDataSource profiles;
  late AuthRepositoryImpl authRepo;
  late ProfileRepositoryImpl profileRepo;

  setUp(() {
    auth = FakeAuthRemoteDataSource();
    profiles = FakeProfileRemoteDataSource();
    authRepo = AuthRepositoryImpl(auth);
    profileRepo = ProfileRepositoryImpl(profiles, InMemoryLibraryDataSource());
  });

  RegisterUseCase register() =>
      RegisterUseCase(authRepo, CreateProfileUseCase(profileRepo));
  LoginUseCase login() =>
      LoginUseCase(authRepo, EnsureProfileUseCase(profileRepo));
  GoogleSignInUseCase google() =>
      GoogleSignInUseCase(authRepo, EnsureProfileUseCase(profileRepo));

  Future<UserProfile> registerNour({
    int avatarIndex = 2,
    String phone = '01011112222',
  }) => register()(
    name: '  Nour Ahmed ',
    email: 'nour@test.com',
    password: 'secret1',
    phone: phone,
    avatarIndex: avatarIndex,
  );

  group('Register', () {
    test('creates the account AND the Firestore profile', () async {
      final profile = await registerNour();
      expect(auth.createCalls, 1);
      expect(profile.name, 'Nour Ahmed'); // trimmed
      expect(profile.email, 'nour@test.com');
      expect(profile.phone, '01011112222');
      expect(profile.avatarIndex, 2);
      expect(profiles.docs[profile.uid], profile);
      expect(authRepo.currentUser?.uid, profile.uid);
    });

    test('duplicate email: no profile is written', () async {
      auth.addAccount(const AuthUser(uid: 'u0', email: 'nour@test.com'));
      await expectLater(
        registerNour(),
        failsWith(AuthErrorCode.emailAlreadyInUse),
      );
      expect(profiles.createCalls, 0);
    });

    test('invalid email', () async {
      auth.createError = FirebaseAuthException(code: 'invalid-email');
      await expectLater(registerNour(), failsWith(AuthErrorCode.invalidEmail));
    });

    test('weak password', () async {
      auth.createError = FirebaseAuthException(code: 'weak-password');
      await expectLater(registerNour(), failsWith(AuthErrorCode.weakPassword));
    });

    test('invalid avatar index: rejected BEFORE any account exists', () async {
      await expectLater(
        registerNour(avatarIndex: ProfileRules.avatarCount),
        failsWith(AuthErrorCode.profileSetupFailed),
      );
      await expectLater(
        registerNour(avatarIndex: -1),
        failsWith(AuthErrorCode.profileSetupFailed),
      );
      expect(auth.createCalls, 0);
    });

    test(
      'profile write fails: the new account is deleted (rollback)',
      () async {
        profiles.createError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        );
        await expectLater(
          registerNour(),
          failsWith(AuthErrorCode.profileSetupFailed),
        );
        expect(auth.deleteCalls, 1);
        expect(authRepo.currentUser, isNull);
        // The user can retry with the same email (no "already in use").
        profiles.createError = null;
        expect((await registerNour()).email, 'nour@test.com');
      },
    );

    test('rollback that fails still reports the profile error', () async {
      profiles.createError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );
      auth.deleteError = FirebaseAuthException(code: 'network-request-failed');
      await expectLater(
        registerNour(),
        failsWith(AuthErrorCode.profileSetupFailed),
      );
    });
  });

  group('Login', () {
    test('returns the EXISTING profile without overwriting it', () async {
      const stored = UserProfile(
        uid: 'u1',
        name: 'Custom Name',
        email: 'a@test.com',
        phone: '0100',
        avatarIndex: 5,
      );
      profiles.docs['u1'] = stored;
      auth.addAccount(
        const AuthUser(uid: 'u1', email: 'a@test.com', displayName: 'Old Name'),
      );
      final profile = await login()(
        email: ' a@test.com ',
        password: 'password1',
      );
      expect(profile, stored);
      expect(profiles.createCalls, 0);
      expect(profiles.updateCalls, 0);
    });

    test('missing profile document: a default one is created', () async {
      auth.addAccount(
        const AuthUser(uid: 'u2', email: 'b@test.com', displayName: 'Bee'),
      );
      final profile = await login()(email: 'b@test.com', password: 'password1');
      expect(profile.name, 'Bee');
      expect(profile.phone, '');
      expect(profile.avatarIndex, ProfileRules.defaultAvatarIndex);
      expect(profiles.docs['u2'], profile);
    });

    test('invalid credentials', () async {
      await expectLater(
        login()(email: 'nobody@test.com', password: 'x1x1x1'),
        failsWith(AuthErrorCode.invalidCredentials),
      );
    });

    test('network error', () async {
      auth.signInError = FirebaseAuthException(code: 'network-request-failed');
      await expectLater(
        login()(email: 'a@test.com', password: 'x1x1x1'),
        failsWith(AuthErrorCode.network),
      );
    });

    test('profile cannot be read: signs out again, safe message', () async {
      auth.addAccount(const AuthUser(uid: 'u1', email: 'a@test.com'));
      profiles.fetchError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'RAW FIRESTORE TEXT',
      );
      await expectLater(
        login()(email: 'a@test.com', password: 'password1'),
        throwsA(
          isA<AuthFailure>()
              .having((f) => f.code, 'code', AuthErrorCode.profileSetupFailed)
              .having((f) => f.message, 'msg', isNot(contains('RAW'))),
        ),
      );
      expect(auth.signOutCalls, 1);
      expect(authRepo.currentUser, isNull);
    });
  });

  group('Google Sign-In', () {
    const googleUser = AuthUser(
      uid: 'g1',
      email: 'gina@example.com',
      displayName: 'Gina Google',
    );

    test(
      'new user: profile from Google data, no phone, default avatar',
      () async {
        auth
          ..googleUser = googleUser
          ..googleIsNew = true;
        final profile = await google()();
        expect(profile.uid, 'g1');
        expect(profile.name, 'Gina Google');
        expect(profile.email, 'gina@example.com');
        expect(profile.phone, '');
        expect(profile.hasPhone, isFalse);
        expect(profile.avatarIndex, ProfileRules.defaultAvatarIndex);
        expect(profiles.docs['g1'], profile);
      },
    );

    test('existing user: customized profile is NOT overwritten', () async {
      const customized = UserProfile(
        uid: 'g1',
        name: 'My Nickname',
        email: 'gina@example.com',
        phone: '01099998888',
        avatarIndex: 7,
      );
      profiles.docs['g1'] = customized;
      auth.googleUser = googleUser; // Google still says "Gina Google"
      expect(await google()(), customized);
      expect(profiles.createCalls, 0);
      expect(profiles.docs['g1'], customized);
    });

    test('signing in twice never duplicates the profile', () async {
      auth
        ..googleUser = googleUser
        ..googleIsNew = true;
      await google()();
      auth.googleIsNew = false;
      await google()();
      expect(profiles.docs.length, 1);
    });

    test('cancellation', () async {
      auth.googleError = const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
      await expectLater(google()(), failsWith(AuthErrorCode.googleCancelled));
      expect(profiles.createCalls, 0);
    });

    test('account conflict', () async {
      auth.googleError = FirebaseAuthException(
        code: 'account-exists-with-different-credential',
      );
      await expectLater(
        google()(),
        failsWith(AuthErrorCode.accountExistsWithDifferentCredential),
      );
    });

    test('missing Google ID token', () async {
      auth.googleError = AuthErrorMapper.missingGoogleToken;
      await expectLater(
        google()(),
        failsWith(AuthErrorCode.googleTokenMissing),
      );
    });

    test('network error', () async {
      auth.googleError = FirebaseAuthException(code: 'network-request-failed');
      await expectLater(google()(), failsWith(AuthErrorCode.network));
    });
  });

  group('Password reset, logout, current user, auth state', () {
    test('reset email is sent to the trimmed address', () async {
      await ForgotPasswordUseCase(authRepo)('  a@test.com ');
      expect(auth.lastResetEmail, 'a@test.com');
    });

    test('reset failure', () async {
      auth.resetError = FirebaseAuthException(code: 'network-request-failed');
      await expectLater(
        ForgotPasswordUseCase(authRepo)('a@test.com'),
        failsWith(AuthErrorCode.network),
      );
    });

    test('logout signs out', () async {
      await registerNour();
      await LogoutUseCase(authRepo)();
      expect(auth.signOutCalls, 1);
      expect(GetCurrentUserUseCase(authRepo)(), isNull);
    });

    test('current user and auth state changes', () async {
      final states = <AuthUser?>[];
      final sub = WatchAuthStateUseCase(authRepo)().listen(states.add);
      await Future<void>.delayed(Duration.zero);
      final profile = await registerNour();
      expect(GetCurrentUserUseCase(authRepo)()?.uid, profile.uid);
      await LogoutUseCase(authRepo)();
      await Future<void>.delayed(Duration.zero);
      expect(states.map((u) => u?.uid), [null, profile.uid, null]);
      await sub.cancel();
    });
  });
}
