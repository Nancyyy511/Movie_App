import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/app/routes/app_router.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/app_image.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/movie_details/presentation/screens/movie_details_screen.dart';
import 'package:movie/features/movie_details/presentation/widgets/screenshots_section.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';

import '../../../../helpers/fake_yts_server.dart';
import '../../../../helpers/test_app.dart';

/// MovieDetailsScreen with the production wiring (AppRouter's real
/// movieDetails route) against a fake YTS server.
void main() {
  late FakeYtsServer server;

  setUp(() => server = FakeYtsServer());

  /// The movie as a list screen passes it.
  const movie7 = Movie(
    id: 7,
    title: 'The Matrix',
    year: 1999,
    posterUrl: '',
    rating: 8.7,
    runtimeMinutes: 136,
    likes: 0,
    genres: ['Action'],
    summary: 'List summary',
  );

  Map<String, Object?> detailsJson(int id, String title) => {
    'id': id,
    'title': title,
    'year': 1999,
    'like_count': 1234,
    'summary': null,
    'description_full': 'Full summary of $title',
    'large_screenshot_image1': 'https://img.test/$id-s1.jpg',
    'large_screenshot_image2': 'https://img.test/$id-s2.jpg',
    'large_screenshot_image3': 'https://img.test/$id-s3.jpg',
    'cast': [
      {'name': 'Keanu Reeves', 'character_name': 'Neo'},
    ],
  };

  /// Configures movie [id]'s two endpoints.
  void serveMovie(
    int id, {
    String title = 'The Matrix',
    FakeYtsAnswer? details,
    FakeYtsAnswer? similar,
    Future<void>? detailsWait,
    Future<void>? similarWait,
  }) {
    server
      ..on(
        'details:$id',
        details ?? FakeYtsAnswer.details(detailsJson(id, title)),
        waitFor: detailsWait,
      )
      ..on(
        'suggestions:$id',
        similar ?? FakeYtsAnswer.movies([8, 9, 10, 11]),
        waitFor: similarWait,
      );
  }

  /// A launcher page under the real movieDetails route (so "Back" has
  /// somewhere to go). Tapping "Open" pushes Details with [argument].
  Future<void> pumpLauncher(WidgetTester tester, {Object? argument}) async {
    setScreenSize(tester, const Size(430, 932));
    final deps = AppDependencies.remote(dio: server.createDio());
    final router = AppRouter(deps);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => deps.createProfileCubit()),
          BlocProvider(create: (_) => deps.createLibraryCubit()),
        ],
        child: MaterialApp(
          routes: {
            AppRoutes.movieDetails: router.routes[AppRoutes.movieDetails]!,
          },
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.movieDetails,
                    arguments: argument,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, {Object? argument = movie7}) async {
    await pumpLauncher(tester, argument: argument);
    await tester.tap(find.text('Open'));
    await settle(tester);
  }

  Finder screenshotImages() => find.descendant(
    of: find.byType(ScreenshotsSection),
    matching: find.byType(AppImage),
  );

  /// Taps the hero's Back button (scrolled into view first).
  Future<void> tapBack(WidgetTester tester) async {
    final back = find.byTooltip('Back');
    await tester.ensureVisible(back);
    await tester.pumpAndSettle();
    await tester.tap(back);
    await settle(tester);
  }

  Future<void> tapRetry(WidgetTester tester) async {
    final retry = find.text('Try Again');
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await settle(tester);
  }

  testWidgets('loading: a spinner in the Screen Shots slot AND in Similar; '
      'the list movie is already shown', (tester) async {
    final details = Completer<void>();
    final similar = Completer<void>();
    serveMovie(7, detailsWait: details.future, similarWait: similar.future);
    await pumpLauncher(tester, argument: movie7);
    await tester.tap(find.text('Open'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    expect(find.text('Screen Shots'), findsOneWidget);
    expect(find.text('The Matrix'), findsWidgets);
    expect(find.text('List summary'), findsOneWidget);

    details.complete();
    similar.complete();
    await settle(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('full success: details (cast, screenshots, summary, likes) '
      'and Similar', (tester) async {
    final semantics = tester.ensureSemantics();
    serveMovie(7);

    await open(tester);

    expect(find.byType(MovieDetailsScreen), findsOneWidget);
    expect(find.text('Name : Keanu Reeves'), findsOneWidget);
    expect(screenshotImages(), findsNWidgets(3));
    expect(find.text('Full summary of The Matrix'), findsOneWidget);
    expect(find.text('1234'), findsOneWidget);
    expect(find.text('Similar'), findsOneWidget);
    expect(byLabelStart('Movie 8,'), findsOneWidget);
    expect(find.byType(ErrorView), findsNothing);
    expect(
      server.requestLog,
      unorderedEquals(['details:7/1', 'suggestions:7/1']),
    );
    semantics.dispose();
  });

  testWidgets('Similar FAILS: details, cast and screenshots stay; "Try '
      'Again" sends ONLY the suggestions request', (tester) async {
    final semantics = tester.ensureSemantics();
    serveMovie(7, similar: FakeYtsAnswer.networkError());

    await open(tester);

    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('Name : Keanu Reeves'), findsOneWidget);
    expect(screenshotImages(), findsNWidgets(3));
    expect(find.text('1234'), findsOneWidget);
    expect(find.text('Similar'), findsNothing);

    serveMovie(7, similar: FakeYtsAnswer.movies([8]));
    await tapRetry(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(byLabelStart('Movie 8,'), findsOneWidget);
    expect(server.requestsOf('details:7'), ['details:7/1']);
    expect(server.requestsOf('suggestions:7'), [
      'suggestions:7/1',
      'suggestions:7/1',
    ]);
    semantics.dispose();
  });

  testWidgets('Details FAILS: the error is in the Screen Shots slot (above '
      'Similar); "Try Again" sends ONLY the details request', (tester) async {
    serveMovie(7, details: FakeYtsAnswer.httpError());

    await open(tester);

    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('Screen Shots'), findsNothing, reason: 'slot = error');
    expect(find.text('Similar'), findsOneWidget, reason: 'similar kept');
    expect(
      tester.getTopLeft(find.byType(ErrorView)).dy,
      lessThan(tester.getTopLeft(find.text('Similar')).dy),
    );
    expect(find.text('List summary'), findsOneWidget, reason: 'list movie');

    serveMovie(7);
    await tapRetry(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(screenshotImages(), findsNWidgets(3));
    expect(find.text('Name : Keanu Reeves'), findsOneWidget);
    expect(server.requestsOf('details:7'), ['details:7/1', 'details:7/1']);
    expect(server.requestsOf('suggestions:7'), ['suggestions:7/1']);
  });

  testWidgets('empty Similar -> the section is hidden', (tester) async {
    serveMovie(7, similar: FakeYtsAnswer.noMovies());

    await open(tester);

    expect(find.text('Similar'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('Name : Keanu Reeves'), findsOneWidget);
  });

  testWidgets('tapping a Similar movie opens ITS Details; Back returns to '
      'the previous movie without new requests', (tester) async {
    final semantics = tester.ensureSemantics();
    serveMovie(7);
    serveMovie(
      8,
      title: 'The Matrix Reloaded',
      similar: FakeYtsAnswer.movies([7]),
    );
    await open(tester);

    final similar8 = byLabelStart('Movie 8,');
    await tester.ensureVisible(similar8);
    await tester.pumpAndSettle();
    await tester.tap(similar8);
    await settle(tester);

    expect(find.byType(MovieDetailsScreen), findsOneWidget, reason: 'top');
    expect(find.text('The Matrix Reloaded'), findsWidgets);
    expect(find.text('Full summary of The Matrix Reloaded'), findsOneWidget);
    expect(server.requestsOf('details:8'), ['details:8/1']);
    expect(server.requestsOf('suggestions:8'), ['suggestions:8/1']);

    final requestsBeforeBack = List.of(server.requestLog);
    await tapBack(tester);

    expect(find.text('Full summary of The Matrix'), findsOneWidget);
    expect(find.text('The Matrix Reloaded'), findsNothing);
    expect(server.requestLog, requestsBeforeBack, reason: 'no new request');

    // Movie 7's page is still scrolled down to Similar: tapBack scrolls
    // the hero's Back button into view first.
    await tapBack(tester);
    expect(find.text('Open'), findsOneWidget, reason: 'back to the launcher');
    expect(server.requestLog, requestsBeforeBack);
    semantics.dispose();
  });

  testWidgets('missing route argument -> "Movie not found.", no request', (
    tester,
  ) async {
    await open(tester, argument: null);

    expect(find.text('Movie not found.'), findsOneWidget);
    expect(find.byType(MovieDetailsScreen), findsNothing);
    expect(server.requestLog, isEmpty);
  });

  testWidgets('invalid id (0) -> "Movie not found." in both slots, no '
      'request', (tester) async {
    await open(
      tester,
      argument: const Movie(
        id: 0,
        title: 'Broken',
        year: 0,
        posterUrl: '',
        rating: 0,
        runtimeMinutes: 0,
        likes: 0,
        genres: [],
        summary: '',
      ),
    );

    expect(find.text('Movie not found.'), findsNWidgets(2));
    expect(server.requestLog, isEmpty);
  });
}

/// Lets the fake HTTP answers arrive and the UI settle. Network images
/// fail fast in tests (their fallback is shown), so this ends quickly.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
