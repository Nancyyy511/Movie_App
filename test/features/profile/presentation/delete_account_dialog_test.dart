import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/presentation/screens/update_profile_screen.dart';

import '../../../helpers/fake_firebase.dart';
import '../../../helpers/test_app.dart';

/// "Delete Account" does NOT delete anything: the dialog says deletion is
/// unavailable and offers a normal sign-out.
void main() {
  final movie = MovieSampleDataSource.movies.first;

  Future<({SignedInSession session, InMemoryLibraryDataSource library})>
  openDialog(WidgetTester tester) async {
    final session = SignedInSession();
    final library = InMemoryLibraryDataSource();
    await library.saveToWatchList('uid-john', movie);
    await library.saveWatched('uid-john', movie);
    final deps = AppDependencies(
      authDataSource: session.auth,
      profileRemoteDataSource: session.profiles,
      libraryDataSource: library,
    );
    await pumpApp(tester, AppRoutes.mainLayout, dependencies: deps);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Account'));
    await tester.pumpAndSettle();
    return (session: session, library: library);
  }

  testWidgets('dialog explains deletion is unavailable; no Delete action', (
    tester,
  ) async {
    await openDialog(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(deleteAccountUnavailableMessage), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('Cancel closes the dialog and changes nothing', (tester) async {
    final t = await openDialog(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Pick Avatar'), findsOneWidget); // still on the screen
    expect(t.session.auth.signOutCalls, 0);
    expect(t.session.auth.deleteCalls, 0);
    expect(profileCubitOf(tester).profile, isNotNull);
  });

  testWidgets('Sign Out = normal logout; profile and lists are KEPT', (
    tester,
  ) async {
    final t = await openDialog(tester);
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    // Logged-out flow, Back can't return.
    expect(find.text('Forget Password ?'), findsOneWidget);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
    expect(t.session.auth.signOutCalls, 1);
    expect(t.session.auth.deleteCalls, 0); // the account is NOT deleted
    // In-memory user data cleared...
    expect(profileCubitOf(tester).profile, isNull);
    expect(libraryCubitOf(tester).state.watchList, isEmpty);
    // ...but nothing deleted from storage.
    expect(t.session.profiles.docs['uid-john'], isNotNull);
    expect(await t.library.fetchWatchList('uid-john'), [movie]);
    expect(await t.library.fetchHistory('uid-john'), [movie]);
  });
}
