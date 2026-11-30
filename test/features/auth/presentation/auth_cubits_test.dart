import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/presentation/cubit/auth_state.dart';
import 'package:movie/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/login_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/register_cubit.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';

import '../../../helpers/fake_firebase.dart';

void main() {
  late FakeAuthRemoteDataSource auth;
  late FakeProfileRemoteDataSource profiles;
  late AppDependencies deps;

  setUp(() {
    auth = FakeAuthRemoteDataSource();
    profiles = FakeProfileRemoteDataSource();
    deps = AppDependencies(
      authDataSource: auth,
      profileRemoteDataSource: profiles,
    );
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('AuthCubit', () {
    test(
      'no saved session: Initial -> Unauthenticated(signedOut: false)',
      () async {
        final cubit = deps.createAuthCubit();
        expect(cubit.state, isA<AuthInitial>());
        await settle();
        expect(
          cubit.state,
          isA<AuthUnauthenticated>().having(
            (s) => s.signedOut,
            'signedOut',
            false,
          ),
        );
        await cubit.close();
      },
    );

    test('saved session is reported as RESTORED', () async {
      final restoredAuth = FakeAuthRemoteDataSource(
        signedIn: const AuthUser(uid: 'u1', email: 'a@test.com'),
      );
      final cubit = AppDependencies(
        authDataSource: restoredAuth,
      ).createAuthCubit();
      await settle();
      expect(
        cubit.state,
        isA<AuthAuthenticated>()
            .having((s) => s.restored, 'restored', true)
            .having((s) => s.user.uid, 'uid', 'u1'),
      );
      await cubit.close();
    });

    test(
      'explicit sign-in is NOT restored; logout reports signedOut',
      () async {
        final cubit = deps.createAuthCubit();
        await settle();
        await deps.register(
          name: 'Nour',
          email: 'n@test.com',
          password: 'secret1',
          phone: '01011112222',
          avatarIndex: 1,
        );
        await settle();
        expect(
          cubit.state,
          isA<AuthAuthenticated>().having((s) => s.restored, 'restored', false),
        );
        expect(await cubit.logout(), isNull);
        await settle();
        expect(
          cubit.state,
          isA<AuthUnauthenticated>().having(
            (s) => s.signedOut,
            'signedOut',
            true,
          ),
        );
        await cubit.close();
      },
    );

    test('logout failure is reported as a message', () async {
      auth.signOutError = FirebaseAuthException(code: 'network-request-failed');
      final cubit = deps.createAuthCubit();
      expect(await cubit.logout(), contains('internet'));
      await cubit.close();
    });
  });

  group('LoginCubit', () {
    LoginCubit create() =>
        LoginCubit(login: deps.login, googleSignIn: deps.googleSignIn);

    setUp(() {
      auth.addAccount(
        const AuthUser(uid: 'u1', email: 'a@test.com', displayName: 'Ali'),
      );
    });

    test('email login: Loading(email) -> Success(profile)', () async {
      final cubit = create();
      final states = <LoginState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.loginWithEmail(email: 'a@test.com', password: 'password1');
      await settle();
      expect(
        states.first,
        isA<LoginLoading>().having((s) => s.method, 'm', LoginMethod.email),
      );
      expect(
        states.last,
        isA<LoginSuccess>().having((s) => s.profile.uid, 'uid', 'u1'),
      );
      await sub.cancel();
      await cubit.close();
    });

    test('invalid credentials -> Failure with a safe message', () async {
      final cubit = create();
      await cubit.loginWithEmail(email: 'a@test.com', password: 'nope00');
      expect(
        cubit.state,
        isA<LoginFailure>().having(
          (s) => s.message,
          'msg',
          'Email or password is incorrect.',
        ),
      );
      await cubit.close();
    });

    test('duplicate submissions are ignored while loading', () async {
      auth.gate = Completer<void>();
      final cubit = create();
      final first = cubit.loginWithEmail(
        email: 'a@test.com',
        password: 'password1',
      );
      await settle();
      expect(cubit.state, isA<LoginLoading>());
      // Double tap + tapping Google during the request.
      await cubit.loginWithEmail(email: 'a@test.com', password: 'password1');
      await cubit.loginWithGoogle();
      auth.gate!.complete();
      await first;
      expect(auth.signInCalls, 1);
      expect(auth.googleCalls, 0);
      expect(cubit.state, isA<LoginSuccess>());
      await cubit.close();
    });

    test('Google: new user -> Success; Loading(google) first', () async {
      auth
        ..googleUser = const AuthUser(
          uid: 'g1',
          email: 'g@example.com',
          displayName: 'G',
        )
        ..googleIsNew = true;
      final cubit = create();
      final states = <LoginState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.loginWithGoogle();
      await settle();
      expect(
        states.first,
        isA<LoginLoading>().having((s) => s.method, 'm', LoginMethod.google),
      );
      expect(states.last, isA<LoginSuccess>());
      expect(profiles.docs.containsKey('g1'), isTrue);
      await sub.cancel();
      await cubit.close();
    });

    test(
      'Google cancellation returns to Initial silently (no error)',
      () async {
        auth.googleError = const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
        );
        final cubit = create();
        await cubit.loginWithGoogle();
        expect(cubit.state, isA<LoginInitial>());
        await cubit.close();
      },
    );

    test('Google account conflict -> Failure', () async {
      auth.googleError = FirebaseAuthException(
        code: 'account-exists-with-different-credential',
      );
      final cubit = create();
      await cubit.loginWithGoogle();
      expect(
        cubit.state,
        isA<LoginFailure>().having(
          (s) => s.message,
          'msg',
          contains('different sign-in method'),
        ),
      );
      await cubit.close();
    });
  });

  group('RegisterCubit', () {
    Future<void> submit(RegisterCubit cubit) => cubit.register(
      name: 'Nour',
      email: 'n@test.com',
      password: 'secret1',
      phone: '01011112222',
      avatarIndex: 4,
    );

    test('Loading -> Success with the saved profile', () async {
      final cubit = RegisterCubit(register: deps.register);
      final states = <RegisterState>[];
      final sub = cubit.stream.listen(states.add);
      await submit(cubit);
      await settle();
      expect(states.first, isA<RegisterLoading>());
      final success = states.last as RegisterSuccess;
      expect(success.profile.avatarIndex, 4);
      expect(profiles.docs[success.profile.uid], success.profile);
      await sub.cancel();
      await cubit.close();
    });

    test('duplicate email -> Failure', () async {
      auth.addAccount(const AuthUser(uid: 'x', email: 'n@test.com'));
      final cubit = RegisterCubit(register: deps.register);
      await submit(cubit);
      expect(
        cubit.state,
        isA<RegisterFailure>().having(
          (s) => s.message,
          'm',
          contains('already exists'),
        ),
      );
      await cubit.close();
    });

    test('double tap creates only one account', () async {
      auth.gate = Completer<void>();
      final cubit = RegisterCubit(register: deps.register);
      final first = submit(cubit);
      await settle();
      await submit(cubit);
      auth.gate!.complete();
      await first;
      expect(auth.createCalls, 1);
      await cubit.close();
    });
  });

  group('ForgotPasswordCubit', () {
    test('success shows the generic message', () async {
      final cubit = ForgotPasswordCubit(forgotPassword: deps.forgotPassword);
      await cubit.sendResetEmail('a@test.com');
      expect(
        cubit.state,
        isA<ForgotPasswordSuccess>().having(
          (s) => s.message,
          'msg',
          ForgotPasswordCubit.successMessage,
        ),
      );
      await cubit.close();
    });

    test('an unknown email still gets the generic message', () async {
      auth.resetError = FirebaseAuthException(code: 'user-not-found');
      final cubit = ForgotPasswordCubit(forgotPassword: deps.forgotPassword);
      await cubit.sendResetEmail('nobody@test.com');
      expect(cubit.state, isA<ForgotPasswordSuccess>());
      await cubit.close();
    });

    test('network failure -> Failure', () async {
      auth.resetError = FirebaseAuthException(code: 'network-request-failed');
      final cubit = ForgotPasswordCubit(forgotPassword: deps.forgotPassword);
      await cubit.sendResetEmail('a@test.com');
      expect(cubit.state, isA<ForgotPasswordFailure>());
      await cubit.close();
    });

    test('loading state + duplicate prevention', () async {
      auth.gate = Completer<void>();
      final cubit = ForgotPasswordCubit(forgotPassword: deps.forgotPassword);
      final first = cubit.sendResetEmail('a@test.com');
      await settle();
      expect(cubit.state, isA<ForgotPasswordLoading>());
      await cubit.sendResetEmail('a@test.com');
      auth.gate!.complete();
      await first;
      expect(auth.resetCalls, 1);
      await cubit.close();
    });
  });

  group('ProfileCubit', () {
    const stored = UserProfile(
      uid: 'u1',
      name: 'Ali',
      email: 'a@test.com',
      phone: '',
      avatarIndex: 2,
    );

    test('restore loads the stored profile (no overwrite)', () async {
      profiles.docs['u1'] = stored;
      final cubit = deps.createProfileCubit();
      await cubit.restore(uid: 'u1', email: 'a@test.com', displayName: 'Other');
      expect(cubit.profile, stored);
      expect(profiles.createCalls, 0);
      await cubit.close();
    });

    test(
      'restore with Firestore down -> Error, then Try Again works',
      () async {
        profiles.docs['u1'] = stored;
        profiles.fetchError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
        );
        final cubit = deps.createProfileCubit();
        await cubit.restore(uid: 'u1');
        expect(cubit.state, isA<ProfileError>());
        profiles.fetchError = null;
        await cubit.load();
        expect(cubit.profile, stored);
        await cubit.close();
      },
    );

    test('setProfile / clear', () async {
      final cubit = deps.createProfileCubit()..setProfile(stored);
      expect(cubit.profile, stored);
      cubit.clear();
      expect(cubit.profile, isNull);
      expect(cubit.state, isA<ProfileInitial>());
      await cubit.close();
    });

    test(
      'update with an invalid avatar returns a message, keeps profile',
      () async {
        profiles.docs['u1'] = stored;
        final cubit = deps.createProfileCubit()..setProfile(stored);
        final error = await cubit.updateProfile(
          stored.copyWith(avatarIndex: 42),
        );
        expect(error, isNotNull);
        expect(cubit.profile, stored);
        await cubit.close();
      },
    );
  });
}
