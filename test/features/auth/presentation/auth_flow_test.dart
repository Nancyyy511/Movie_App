import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

import '../../../helpers/fake_firebase.dart';
import '../../../helpers/test_app.dart';

/// End-to-end auth flows through the REAL app (screens, cubits, use cases,
/// repositories), with only the Firebase data sources faked.
void main() {
  Future<void> fillLogin(
    WidgetTester tester,
    String email,
    String password,
  ) async {
    await tester.enterText(find.byType(TextFormField).at(0), email);
    await tester.enterText(find.byType(TextFormField).at(1), password);
  }

  // Home's headline image is labelled for screen readers; the same finder
  // succeeds in the positive checks, so the negative check is meaningful.
  bool isOnHome() =>
      find.bySemanticsLabel('Available Now').evaluate().isNotEmpty;

  testWidgets('Login success -> Home, profile loaded, Login not in history', (
    tester,
  ) async {
    final s = signedOutSession();
    s.auth.addAccount(
      const AuthUser(uid: 'u1', email: 'ali@test.com', displayName: 'Ali'),
    );
    s.profiles.docs['u1'] = const UserProfile(
      uid: 'u1',
      name: 'Ali Stored',
      email: 'ali@test.com',
      phone: '0100',
      avatarIndex: 6,
    );
    await pumpApp(tester, AppRoutes.login, dependencies: s.dependencies);
    await fillLogin(tester, 'ali@test.com', 'password1');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(isOnHome(), isTrue);
    expect(profileCubitOf(tester).profile?.name, 'Ali Stored');
    expect(s.profiles.createCalls, 0); // existing profile not overwritten
    // Home is the only route: Back cannot return to Login.
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
  });

  testWidgets('Login failure shows a safe message and stays on Login', (
    tester,
  ) async {
    final s = signedOutSession();
    await pumpApp(tester, AppRoutes.login, dependencies: s.dependencies);
    await fillLogin(tester, 'ali@test.com', 'wrong1');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(find.text('Forget Password ?'), findsOneWidget);
    expect(isOnHome(), isFalse);
  });

  testWidgets('Invalid form never calls Firebase', (tester) async {
    final s = signedOutSession();
    await pumpApp(tester, AppRoutes.login, dependencies: s.dependencies);
    await fillLogin(tester, 'not-an-email', '12');
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(s.auth.signInCalls, 0);
  });

  testWidgets('Loading spinner inside the button; double tap = one request', (
    tester,
  ) async {
    final s = signedOutSession();
    s.auth
      ..addAccount(const AuthUser(uid: 'u1', email: 'ali@test.com'))
      ..gate = Completer<void>();
    await pumpApp(tester, AppRoutes.login, dependencies: s.dependencies);
    await fillLogin(tester, 'ali@test.com', 'password1');
    await tester.tap(find.text('Login'));
    await tester.pump();

    // Label replaced by a spinner in the same button; layout unchanged.
    expect(find.text('Login'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ElevatedButton).first,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byType(ElevatedButton).first); // double tap
    await tester.tap(find.text('Login With Google')); // other button
    await tester.pump();

    s.auth.gate!.complete();
    await tester.pumpAndSettle();
    expect(s.auth.signInCalls, 1);
    expect(s.auth.googleCalls, 0);
    expect(isOnHome(), isTrue);
  });

  testWidgets('Google: new user -> Home with a profile from Google data', (
    tester,
  ) async {
    final s = signedOutSession();
    s.auth
      ..googleUser = const AuthUser(
        uid: 'g1',
        email: 'gina@example.com',
        displayName: 'Gina Google',
      )
      ..googleIsNew = true;
    await pumpApp(tester, AppRoutes.login, dependencies: s.dependencies);
    await tester.tap(find.text('Login With Google'));
    await tester.pumpAndSettle();

    expect(isOnHome(), isTrue);
    final profile = s.profiles.docs['g1']!;
    expect(profile.name, 'Gina Google');
    expect(profile.hasPhone, isFalse);
  });

  testWidgets('Google cancel: no message, stays on Login', (tester) async {
    final s = signedOutSession();
    s.auth.googleError = const GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
    );
    await pumpApp(tester, AppRoutes.login, dependencies: s.dependencies);
    await tester.tap(find.text('Login With Google'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Login With Google'), findsOneWidget);
  });

  testWidgets('Register: duplicate email shows a message, stays on Register', (
    tester,
  ) async {
    final s = signedOutSession();
    s.auth.addAccount(const AuthUser(uid: 'x', email: 'nour@test.com'));
    await pumpApp(tester, AppRoutes.register, dependencies: s.dependencies);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nour Ahmed');
    await tester.enterText(fields.at(1), 'nour@test.com');
    await tester.enterText(fields.at(2), '123456');
    await tester.enterText(fields.at(3), '123456');
    await tester.enterText(fields.at(4), '01011112222');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(
      find.text('An account already exists for this email.'),
      findsOneWidget,
    );
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('Register: mismatched passwords are caught before Firebase', (
    tester,
  ) async {
    final s = signedOutSession();
    await pumpApp(tester, AppRoutes.register, dependencies: s.dependencies);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nour Ahmed');
    await tester.enterText(fields.at(1), 'nour@test.com');
    await tester.enterText(fields.at(2), '123456');
    await tester.enterText(fields.at(3), '654321');
    await tester.enterText(fields.at(4), '01011112222');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(s.auth.createCalls, 0);
  });

  testWidgets('Forgot Password: generic success message', (tester) async {
    final s = signedOutSession();
    await pumpApp(
      tester,
      AppRoutes.forgetPassword,
      dependencies: s.dependencies,
    );
    await tester.enterText(find.byType(TextFormField), 'ali@test.com');
    await tester.tap(find.text('Verify Email'));
    await tester.pumpAndSettle();

    expect(find.text(ForgotPasswordCubit.successMessage), findsOneWidget);
    expect(s.auth.lastResetEmail, 'ali@test.com');
  });

  testWidgets('Forgot Password: network failure is reported', (tester) async {
    final s = signedOutSession();
    s.auth.resetError = FirebaseAuthException(code: 'network-request-failed');
    await pumpApp(
      tester,
      AppRoutes.forgetPassword,
      dependencies: s.dependencies,
    );
    await tester.enterText(find.byType(TextFormField), 'ali@test.com');
    await tester.tap(find.text('Verify Email'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No internet connection'), findsOneWidget);
  });

  testWidgets('App restart with a saved session: Splash -> Home + profile', (
    tester,
  ) async {
    final session = SignedInSession();
    await pumpApp(tester, AppRoutes.splash, dependencies: session.dependencies);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(isOnHome(), isTrue);
    expect(profileCubitOf(tester).profile, SignedInSession.defaultProfile);
  });

  testWidgets('App start without a session: Splash -> Onboarding', (
    tester,
  ) async {
    final s = signedOutSession();
    await pumpApp(tester, AppRoutes.splash, dependencies: s.dependencies);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Explore Now'), findsOneWidget);
  });

  testWidgets('Logout: Login, memory cleared, cloud data KEPT, no Back', (
    tester,
  ) async {
    final session = SignedInSession();
    final movie = (await session.dependencies.getMovies()).first;
    // Saved history of the signed-in user (uid-john).
    await session.dependencies.addToHistory('uid-john', movie);
    await pumpApp(
      tester,
      AppRoutes.mainLayout,
      dependencies: session.dependencies,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();

    expect(find.text('Forget Password ?'), findsOneWidget);
    expect(session.auth.signOutCalls, 1);
    expect(profileCubitOf(tester).profile, isNull);
    // Cleared from memory (nothing shown to the next user)...
    expect(libraryCubitOf(tester).state.history, isEmpty);
    // ...but NOT deleted: it comes back at the next sign-in.
    expect((await session.dependencies.getLibrary('uid-john')).history, [
      movie,
    ]);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
  });
}
