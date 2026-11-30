import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:movie/features/auth/data/auth_error_mapper.dart';
import 'package:movie/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:movie/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:movie/features/auth/domain/entities/auth_failure.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';

import '../../../helpers/fake_firebase.dart';

void main() {
  group('AuthErrorMapper.fromFirebaseAuth', () {
    AuthFailure map(String code) => AuthErrorMapper.fromFirebaseAuth(
      FirebaseAuthException(code: code, message: 'RAW SDK TEXT $code'),
    );

    const expected = {
      'email-already-in-use': AuthErrorCode.emailAlreadyInUse,
      'invalid-email': AuthErrorCode.invalidEmail,
      'weak-password': AuthErrorCode.weakPassword,
      'password-does-not-meet-requirements': AuthErrorCode.weakPassword,
      'invalid-credential': AuthErrorCode.invalidCredentials,
      'invalid-login-credentials': AuthErrorCode.invalidCredentials,
      'wrong-password': AuthErrorCode.invalidCredentials,
      'user-not-found': AuthErrorCode.invalidCredentials,
      'user-disabled': AuthErrorCode.userDisabled,
      'too-many-requests': AuthErrorCode.tooManyRequests,
      'network-request-failed': AuthErrorCode.network,
      'operation-not-allowed': AuthErrorCode.operationNotAllowed,
      'account-exists-with-different-credential':
          AuthErrorCode.accountExistsWithDifferentCredential,
      'requires-recent-login': AuthErrorCode.sessionExpired,
      'some-new-code': AuthErrorCode.unknown,
    };

    for (final MapEntry(key: code, value: errorCode) in expected.entries) {
      test('$code -> ${errorCode.name}', () {
        final failure = map(code);
        expect(failure.code, errorCode);
        expect(failure.message, isNotEmpty);
        // Raw Firebase text is never shown to users.
        expect(failure.message, isNot(contains('RAW SDK TEXT')));
        expect(failure.cause, isA<FirebaseAuthException>());
      });
    }

    test('wrong password and unknown email get the SAME message', () {
      expect(map('wrong-password').message, map('user-not-found').message);
      expect(
        map('invalid-credential').message,
        'Email or password is incorrect.',
      );
    });
  });

  group('AuthErrorMapper.fromGoogle', () {
    AuthFailure map(GoogleSignInExceptionCode code) =>
        AuthErrorMapper.fromGoogle(GoogleSignInException(code: code));

    test('cancel is a silent cancellation', () {
      final failure = map(GoogleSignInExceptionCode.canceled);
      expect(failure.code, AuthErrorCode.googleCancelled);
      expect(failure.isCancellation, isTrue);
    });

    test('configuration problems are reported clearly', () {
      expect(
        map(GoogleSignInExceptionCode.clientConfigurationError).code,
        AuthErrorCode.googleConfiguration,
      );
      expect(
        map(GoogleSignInExceptionCode.providerConfigurationError).code,
        AuthErrorCode.googleConfiguration,
      );
    });

    test('UI unavailable / unknown', () {
      expect(
        map(GoogleSignInExceptionCode.uiUnavailable).code,
        AuthErrorCode.googleUnavailable,
      );
      expect(
        map(GoogleSignInExceptionCode.unknownError).code,
        AuthErrorCode.unknown,
      );
    });

    test('missing ID token has its own code', () {
      expect(
        AuthErrorMapper.missingGoogleToken.code,
        AuthErrorCode.googleTokenMissing,
      );
    });
  });

  group('AuthRepositoryImpl', () {
    late FakeAuthRemoteDataSource source;
    late AuthRepositoryImpl repository;

    setUp(() {
      source = FakeAuthRemoteDataSource();
      repository = AuthRepositoryImpl(source);
    });

    test('register creates and signs in the account', () async {
      final user = await repository.register(
        name: 'Nour',
        email: 'nour@test.com',
        password: 'secret1',
      );
      expect(user.displayName, 'Nour');
      expect(repository.currentUser, user);
    });

    test('duplicate email becomes AuthFailure(emailAlreadyInUse)', () async {
      source.addAccount(const AuthUser(uid: 'u1', email: 'a@test.com'));
      await expectLater(
        repository.register(name: 'A', email: 'a@test.com', password: 'p1p1p1'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthErrorCode.emailAlreadyInUse,
          ),
        ),
      );
    });

    test('invalid credentials on login', () async {
      source.addAccount(const AuthUser(uid: 'u1', email: 'a@test.com'));
      await expectLater(
        repository.login(email: 'a@test.com', password: 'wrong'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );
    });

    test('Google errors become AuthFailure', () async {
      source.googleError = const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
      await expectLater(
        repository.signInWithGoogle(),
        throwsA(
          isA<AuthFailure>().having((f) => f.isCancellation, 'cancel', true),
        ),
      );
    });

    test('an unexpected error becomes AuthFailure(unknown)', () async {
      source.resetError = StateError('boom');
      await expectLater(
        repository.sendPasswordResetEmail('a@test.com'),
        throwsA(
          isA<AuthFailure>()
              .having((f) => f.code, 'code', AuthErrorCode.unknown)
              .having((f) => f.message, 'message', isNot(contains('boom'))),
        ),
      );
    });

    test('authStateChanges emits current user then changes', () async {
      final events = <AuthUser?>[];
      final sub = repository.authStateChanges().listen(events.add);
      await Future<void>.delayed(Duration.zero);
      await repository.register(
        name: 'N',
        email: 'n@test.com',
        password: 'p1p1p1',
      );
      await repository.logout();
      await Future<void>.delayed(Duration.zero);
      expect(events.first, isNull);
      expect(events[1]?.email, 'n@test.com');
      expect(events.last, isNull);
      await sub.cancel();
    });
  });

  group('UnavailableAuthRemoteDataSource (non-Firebase platforms)', () {
    const source = UnavailableAuthRemoteDataSource();
    final repository = AuthRepositoryImpl(source);

    test('nobody is signed in', () async {
      expect(repository.currentUser, isNull);
      expect(await repository.authStateChanges().first, isNull);
    });

    test('actions fail clearly instead of pretending to work', () async {
      await expectLater(
        repository.login(email: 'a@test.com', password: 'p1p1p1'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthErrorCode.unavailable,
          ),
        ),
      );
    });
  });
}
