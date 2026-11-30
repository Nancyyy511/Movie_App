import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/profile/domain/entities/user_profile.dart';

import '../../../helpers/fake_firebase.dart';
import '../../../helpers/test_app.dart';

/// Edit Profile: the phone number is OPTIONAL (Google users have none).
/// Runs the real screen, cubit, use case and repository; only the
/// Firestore data source is faked.
void main() {
  const googleUser = UserProfile(
    uid: 'g1',
    name: 'Gina Google',
    email: 'gina@example.com',
    phone: '', // Google provides no phone
    avatarIndex: 0,
  );

  /// Opens Home -> Profile tab -> Edit Profile for [profile].
  Future<SignedInSession> openEditProfile(
    WidgetTester tester,
    UserProfile profile,
  ) async {
    final session = SignedInSession(profile: profile);
    await pumpApp(
      tester,
      AppRoutes.mainLayout,
      dependencies: session.dependencies,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Pick Avatar'), findsOneWidget);
    return session;
  }

  Finder phoneField() => find.byType(TextFormField).at(1);

  Future<void> tapUpdate(WidgetTester tester) async {
    await tester.tap(find.text('Update Data'));
    await tester.pumpAndSettle();
  }

  testWidgets('Google user saves a change WITHOUT a phone number', (
    tester,
  ) async {
    final s = await openEditProfile(tester, googleUser);
    await tester.enterText(find.byType(TextFormField).at(0), 'Gina G.');
    await tapUpdate(tester);

    expect(find.text('Profile updated'), findsOneWidget);
    expect(find.text('Phone number is required'), findsNothing);
    final saved = s.profiles.docs['g1']!;
    expect(saved.name, 'Gina G.');
    expect(saved.hasPhone, isFalse); // stored as null in Firestore
    expect(profileCubitOf(tester).profile?.name, 'Gina G.');
  });

  testWidgets('Email user can CLEAR their phone number', (tester) async {
    final s = await openEditProfile(tester, SignedInSession.defaultProfile);
    expect(find.text('01200000000'), findsOneWidget);
    await tester.enterText(phoneField(), '');
    await tapUpdate(tester);

    expect(find.text('Profile updated'), findsOneWidget);
    expect(s.profiles.docs['uid-john']!.hasPhone, isFalse);
  });

  testWidgets('Email user can UPDATE their phone number', (tester) async {
    final s = await openEditProfile(tester, SignedInSession.defaultProfile);
    await tester.enterText(phoneField(), '01099998888');
    await tapUpdate(tester);

    expect(find.text('Profile updated'), findsOneWidget);
    expect(s.profiles.docs['uid-john']!.phone, '01099998888');
  });

  testWidgets('Email user keeps the phone when not editing it', (tester) async {
    final s = await openEditProfile(tester, SignedInSession.defaultProfile);
    await tester.enterText(find.byType(TextFormField).at(0), 'John S.');
    await tapUpdate(tester);

    expect(s.profiles.docs['uid-john']!.phone, '01200000000');
    expect(s.profiles.docs['uid-john']!.name, 'John S.');
  });

  testWidgets('An invalid phone is still rejected (nothing saved)', (
    tester,
  ) async {
    final s = await openEditProfile(tester, googleUser);
    await tester.enterText(phoneField(), '12');
    await tapUpdate(tester);

    expect(find.text('Enter a valid phone number'), findsOneWidget);
    expect(find.text('Profile updated'), findsNothing);
    expect(s.profiles.updateCalls, 0);
  });
}
