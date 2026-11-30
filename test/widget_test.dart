import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/features/auth/domain/entities/auth_user.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/utils/validators.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';

import 'helpers/fake_firebase.dart';
import 'helpers/test_app.dart';

/// End-to-end widget tests of the real app (real cubits, use cases,
/// repositories and the sample data source).
///
/// Widget tests run without internet: Image.network fails, and AppImage
/// shows its fallback instead - which is exactly what we want to verify too.
void main() {
  final movies = MovieSampleDataSource.movies;

  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('abc'), isNotNull);
      expect(Validators.email('a@b.com'), isNull);
    });

    test('password + confirm', () {
      expect(Validators.password('123'), isNotNull);
      expect(Validators.password('123456'), isNull);
      expect(Validators.confirmPassword('123456', '1234567'), isNotNull);
      expect(Validators.confirmPassword('123456', '123456'), isNull);
    });

    test('phone', () {
      expect(Validators.phone('12'), isNotNull);
      expect(Validators.phone('01200000000'), isNull);
      // Register still requires a phone.
      expect(Validators.phone(''), 'Phone number is required');
      expect(Validators.phone('   '), 'Phone number is required');
    });

    test('optional phone (Edit Profile)', () {
      expect(Validators.optionalPhone(null), isNull);
      expect(Validators.optionalPhone(''), isNull);
      expect(Validators.optionalPhone('   '), isNull);
      expect(Validators.optionalPhone('01200000000'), isNull);
      expect(Validators.optionalPhone('+201200000000'), isNull);
      // Anything typed must still be a valid number.
      expect(Validators.optionalPhone('12'), 'Enter a valid phone number');
      expect(Validators.optionalPhone('abc12345678'), isNotNull);
    });
  });

  testWidgets('Splash goes to Onboarding, Explore Now -> Next -> Back', (
    tester,
  ) async {
    await pumpApp(tester, AppRoutes.splash);
    expect(find.text('Supervised by Mohamed Nabil'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Explore Now'), findsOneWidget);

    await tester.tap(find.text('Explore Now'));
    await tester.pumpAndSettle();
    expect(find.text('Discover Movies'), findsOneWidget);
    expect(find.text('Back'), findsNothing); // page 2 has no Back

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Explore All Genres'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Discover Movies'), findsOneWidget);
  });

  testWidgets('Onboarding Finish opens Login', (tester) async {
    await pumpApp(tester, AppRoutes.onboarding);
    await tester.tap(find.text('Explore Now'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Start Watching Now'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Forget Password ?'), findsOneWidget);
  });

  testWidgets('Login validates, toggles password, and navigates', (
    tester,
  ) async {
    final session = signedOutSession();
    session.auth.addAccount(
      const AuthUser(uid: 'u1', email: 'user@test.com', displayName: 'User'),
      password: '123456',
    );
    await pumpApp(tester, AppRoutes.login, dependencies: session.dependencies);

    // Empty form -> errors, stays on Login.
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);

    // Password eye toggle.
    expect(find.byIcon(Icons.visibility_off), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_off));
    await tester.pump();
    expect(find.byIcon(Icons.visibility), findsOneWidget);

    // Create One -> Register, back -> Login.
    await tester.tap(find.text('Create One'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Forget Password.
    await tester.tap(find.text('Forget Password ?'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Email'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Valid credentials -> main layout (account + profile loaded).
    await tester.enterText(find.byType(TextFormField).at(0), 'user@test.com');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Available Now'), findsOneWidget); // Home
  });

  testWidgets('Bottom nav, Search states, Browse genres, See More', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester, AppRoutes.mainLayout);
    await tester.pumpAndSettle();
    expect(find.text('Action'), findsOneWidget);

    // Search: empty state, then results.
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsNothing);
    // Typing is debounced: let SearchCubit.defaultDebounce pass first.
    await tester.enterText(find.byType(TextFormField), 'dark');
    await tester.pump(SearchCubit.defaultDebounce);
    await tester.pumpAndSettle();
    expect(byLabelStart('The Dark Knight'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'zzzz');
    await tester.pump(SearchCubit.defaultDebounce);
    await tester.pumpAndSettle();
    expect(find.text('No movies match your search'), findsOneWidget);

    // Home "See More" on Action -> Browse with Action selected.
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See More').first);
    await tester.pumpAndSettle();
    // Browse is visible and shows an Action-only movie.
    expect(byLabelStart('Bad Boys for Life'), findsOneWidget);
    expect(byLabelStart('Coco'), findsNothing);

    // Select Animation genre (scroll the chip row to it first).
    await tester.ensureVisible(find.text('Animation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Animation'));
    await tester.pumpAndSettle();
    expect(byLabelStart('Coco'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Movie details: bookmark updates Profile watch list', (
    tester,
  ) async {
    final movie = movies.first;
    await pumpMovieDetails(tester, movie);

    expect(find.text(movie.title), findsOneWidget);
    expect(find.text('Watch'), findsOneWidget);
    expect(find.text('Similar'), findsOneWidget); // loaded by the cubit
    expect(libraryCubitOf(tester).state.history, contains(movie));

    await tester.tap(find.byTooltip('Add to watch list'));
    await tester.pumpAndSettle();
    expect(libraryCubitOf(tester).state.isInWatchList(movie), isTrue);
    expect(find.byTooltip('Remove from watch list'), findsOneWidget);
    expect(find.text('Added to your Watch List'), findsOneWidget);

    // Scroll to the bottom sections.
    await tester.scrollUntilVisible(
      find.text('Genres'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Summary'), findsOneWidget);
    expect(find.textContaining('Name : '), findsWidgets);
  });

  testWidgets('Profile tabs, empty state, Edit Profile + avatar sheet', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    // Put one movie in the watch list BEFORE the app starts; LibraryCubit
    // loads it through the repository.
    final deps = SignedInSession().dependencies;
    await deps.toggleWatchList('uid-john', movies[2], isSaved: false);
    await pumpApp(tester, AppRoutes.mainLayout, dependencies: deps);
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Wish List'), findsOneWidget);
    expect(byLabelStart(movies[2].title), findsOneWidget);

    // History tab is empty -> popcorn empty state, no grid.
    await tester.tap(find.widgetWithText(Tab, 'History'));
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsNothing);

    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Pick Avatar'), findsOneWidget);

    await tester.tap(byLabelStart('Change avatar'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    // Pick the last avatar.
    await tester.tap(find.byType(GestureDetector).last);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);

    await tester.tap(find.text('Update Data'));
    await tester.pumpAndSettle();
    expect(profileCubitOf(tester).profile?.avatarIndex, 8);
    expect(find.text('Profile updated'), findsOneWidget);

    // Exit signs out, clears the lists and returns to Login.
    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();
    expect(find.text('Forget Password ?'), findsOneWidget);
    expect(libraryCubitOf(tester).state.watchList, isEmpty);
    semantics.dispose();
  });

  testWidgets('Register saves the profile shown on Profile', (tester) async {
    final session = signedOutSession();
    await pumpApp(
      tester,
      AppRoutes.register,
      dependencies: session.dependencies,
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nour Ahmed');
    await tester.enterText(fields.at(1), 'nour@test.com');
    await tester.enterText(fields.at(2), '123456');
    await tester.enterText(fields.at(3), '123456');
    await tester.enterText(fields.at(4), '01011112222');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Available Now'), findsOneWidget); // Home
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Nour Ahmed'), findsOneWidget);
    // Stored in the (fake) Firestore users collection.
    expect(session.profiles.docs.values.single.email, 'nour@test.com');
  });

  testWidgets('Update Profile opened directly waits for the profile', (
    tester,
  ) async {
    // Regression: the form used to read the profile before it was loaded
    // and showed empty fields.
    await pumpApp(
      tester,
      AppRoutes.updateProfile,
      dependencies: SignedInSession().dependencies,
    );
    await tester.pumpAndSettle();
    expect(find.text('John Safwat'), findsOneWidget);
    expect(find.text('01200000000'), findsOneWidget);
  });

  test('Movie equality uses id', () {
    final m = movies.first;
    expect(movies.where((x) => x == m).length, 1);
  });
}
