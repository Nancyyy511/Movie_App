import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/home/presentation/cubit/home_cubit.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/home/presentation/screens/home_screen.dart';
import 'package:movie/features/home/presentation/widgets/category_section.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';
import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';

import '../../../../helpers/fake_yts_server.dart';
import '../../../../helpers/test_app.dart';

/// HomeScreen with the production wiring against a fake YTS server.
/// (The sample-data Home tests are in widget_test.dart and unchanged.)
void main() {
  late FakeYtsServer server;

  setUp(() => server = FakeYtsServer());

  void serveHome({
    List<Object> featured = const [1, 2, 3],
    List<Object> action = const [10, 11],
    List<Object> sciFi = const [20, 21],
    List<Object> animation = const [30, 31],
  }) {
    server
      ..on('featured', FakeYtsAnswer.movies(featured))
      ..on('Action', FakeYtsAnswer.movies(action))
      ..on('Sci-Fi', FakeYtsAnswer.movies(sciFi))
      ..on('Animation', FakeYtsAnswer.movies(animation));
  }

  /// Pumps HomeScreen alone, with a HomeCubit built from the remote wiring,
  /// and waits for the first load. Returns the cubit.
  Future<HomeCubit> pumpHome(
    WidgetTester tester, {
    Size size = const Size(430, 932),
  }) async {
    setScreenSize(tester, size);
    final deps = AppDependencies.remote(dio: server.createDio());
    // The production page sizes, as AppRouter passes them.
    final cubit = HomeCubit(
      getMovies: deps.getMovies,
      getMoviesByGenre: deps.getMoviesByGenre,
      featuredPageSize: GetMoviesUseCase.defaultLimit,
      sectionPageSize: MovieDataSource.pageSize,
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit..load(),
            child: HomeScreen(onSeeMore: (_) {}),
          ),
        ),
      ),
    );
    await settle(tester);
    return cubit;
  }

  testWidgets('shows the carousel and the three rows from the API, with '
      'exactly 4 requests', (tester) async {
    final semantics = tester.ensureSemantics();
    serveHome();

    await pumpHome(tester);

    for (final genre in HomeCubit.sectionGenres) {
      expect(find.text(genre), findsOneWidget);
    }
    // "Movie 2," not "Movie 2": that prefix would also match Movie 20/21.
    expect(byLabelStart('Movie 2,'), findsOneWidget); // carousel center
    expect(byLabelStart('Movie 10,'), findsOneWidget); // Action row
    expect(server.requestLog, hasLength(4), reason: 'no duplicate requests');
    semantics.dispose();
  });

  testWidgets('API error -> ErrorView; "Try Again" reloads the content', (
    tester,
  ) async {
    serveHome();
    server.on('Sci-Fi', FakeYtsAnswer.httpError());

    await pumpHome(tester);
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('Action'), findsNothing, reason: 'no partial content');

    server.on('Sci-Fi', FakeYtsAnswer.movies([20]));
    await tester.tap(find.text('Try Again'));
    await settle(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('Sci-Fi'), findsOneWidget);
    expect(server.requestLog, hasLength(8));
  });

  testWidgets('no featured movies -> the empty message', (tester) async {
    serveHome(featured: const []);

    await pumpHome(tester);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('No movies available right now'), findsOneWidget);
  });

  group('carousel with API data', () {
    testWidgets('a single featured movie: index 0, no crash', (tester) async {
      serveHome(featured: const [5]);

      await pumpHome(tester);

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey(5)), findsOneWidget); // background
    });

    testWidgets('featured grows while shown (load-more): the current card '
        'stays the same, no RangeError', (tester) async {
      // A FULL first page (8 = featured page size) so more pages follow;
      // page 2 is short (2 < 8), so it is the last one.
      serveHome(featured: const [1, 2, 3, 4, 5, 6, 7, 8]);
      server.on('featured', FakeYtsAnswer.movies([9, 10]), page: 2);
      final cubit = await pumpHome(tester);

      // Starts on the 2nd movie; the background follows the current card.
      expect(find.byKey(const ValueKey(2)), findsOneWidget);

      // Dio's answer only arrives while the test pumps (fake clock), so
      // start the call, pump, THEN await it.
      final loadMore = cubit.loadMoreFeatured();
      await settle(tester);
      await loadMore;

      expect((cubit.state as HomeLoaded).featured, hasLength(10));
      expect(tester.takeException(), isNull);
      expectShowing(tester, cubit, 2, index: 1);

      // Swiping to the end reaches the appended movies.
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(PageView), const Offset(-250, 0));
        await settle(tester);
      }
      expectShowing(tester, cubit, 10, index: 9);
      expect(tester.takeException(), isNull);
      expect(server.requestsOf('featured'), ['featured/1', 'featured/2']);
    });

    /// Swipes the carousel one card in [direction] (-1 = next, 1 = back).
    Future<void> swipe(WidgetTester tester, {int direction = -1}) async {
      await tester.drag(find.byType(PageView), Offset(250.0 * direction, 0));
      await settle(tester);
    }

    /// Pumps Home with featured [1, 2, 3] (starts on index 1 = movie 2),
    /// swipes [swipes] cards forward, then reloads with [newFeatured].
    /// [paintLoading]: whether a HomeLoading frame is drawn before the
    /// answers arrive. If NOT, `_HomeContent` stays mounted and receives
    /// the new list (the case the fix handles).
    Future<HomeCubit> reloadWhileShown(
      WidgetTester tester, {
      required List<int> newFeatured,
      int swipes = 0,
      bool paintLoading = false,
    }) async {
      serveHome();
      final cubit = await pumpHome(tester);
      for (var i = 0; i < swipes; i++) {
        await swipe(tester);
      }

      serveHome(featured: newFeatured);
      if (paintLoading) server.gate = Completer<void>();
      final reload = cubit.load();
      if (paintLoading) {
        // BlocBuilder gets the state from the stream, so the spinner is on
        // the NEXT frame.
        await tester.pump();
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        server.gate!.complete();
      }
      await settle(tester);
      await reload;
      expect(tester.takeException(), isNull, reason: 'no RangeError');
      return cubit;
    }

    testWidgets('a reload with FEWER movies, HomeLoading painted (the normal '
        'case) -> fresh carousel', (tester) async {
      final cubit = await reloadWhileShown(
        tester,
        newFeatured: [9],
        swipes: 1,
        paintLoading: true,
      );

      expectShowing(tester, cubit, 9, index: 0);
    });

    testWidgets('shorter list, selected movie removed (HomeLoading never '
        'painted) -> nearest valid index, no RangeError', (tester) async {
      // On movie 3 (index 2); the new list has ONE movie.
      final cubit = await reloadWhileShown(tester, newFeatured: [9], swipes: 1);

      expectShowing(tester, cubit, 9, index: 0);
    });

    testWidgets('shorter list, selected movie still there at another index '
        '-> it stays selected', (tester) async {
      // On movie 3 (index 2); in the new list movie 3 is at index 0.
      final cubit = await reloadWhileShown(
        tester,
        newFeatured: [3, 4],
        swipes: 1,
      );

      expectShowing(tester, cubit, 3, index: 0);

      // The rebuilt carousel still swipes and the background follows.
      await swipe(tester);
      expectShowing(tester, cubit, 4, index: 1);
    });

    testWidgets('same length, selected movie moved to another index -> it '
        'stays selected', (tester) async {
      // On movie 2 (index 1); in the new list movie 2 is at index 2.
      final cubit = await reloadWhileShown(tester, newFeatured: [5, 6, 2]);

      expectShowing(tester, cubit, 2, index: 2);

      await swipe(tester, direction: 1);
      expectShowing(tester, cubit, 6, index: 1);
    });

    testWidgets('same length, selected movie removed -> same position, the '
        'movie now there is selected', (tester) async {
      // On movie 2 (index 1); the new list does not contain it.
      final cubit = await reloadWhileShown(tester, newFeatured: [7, 8, 9]);

      expectShowing(tester, cubit, 8, index: 1);
    });

    testWidgets('reload with NO featured movies -> empty message, no crash', (
      tester,
    ) async {
      await reloadWhileShown(tester, newFeatured: [], swipes: 1);

      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.byType(PageView), findsNothing);
    });
  });

  // ===========================================================================
  // Phase 6: pagination UI.
  group('pagination UI', () {
    List<Object> ids(int from, [int count = 20]) => [
      for (var i = 0; i < count; i++) from + i,
    ];

    /// A FULL featured page (8) and three FULL rows (20 each).
    void serveFull() => serveHome(
      featured: ids(1, 8),
      action: ids(100),
      sciFi: ids(200),
      animation: ids(300),
    );

    Future<void> swipe(WidgetTester tester) async {
      await tester.drag(find.byType(PageView), const Offset(-250, 0));
      await settle(tester);
    }

    int currentCard(WidgetTester tester) => tester
        .widget<PageView>(find.byType(PageView))
        .controller!
        .page!
        .round();

    /// The horizontal scroll position of the [genre] row.
    ScrollPosition rowPosition(WidgetTester tester, String genre) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.ancestor(
              of: find.text(genre),
              matching: find.byType(CategorySection),
            ),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    Future<void> scrollRowToEnd(WidgetTester tester, String genre) async {
      final position = rowPosition(tester, genre);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('startup with full pages: exactly 4 requests (no premature '
        'page 2)', (tester) async {
      serveFull();
      await pumpHome(tester);
      await settle(tester);

      expect(server.requestLog, hasLength(4));
    });

    testWidgets('carousel: page 2 is prefetched at card length - 3, not '
        'before; silently (no spinner); appended', (tester) async {
      final hold = Completer<void>();
      serveFull();
      server.on(
        'featured',
        FakeYtsAnswer.movies(ids(9, 8)),
        page: 2,
        waitFor: hold.future,
      );
      server.on('featured', FakeYtsAnswer.noMovies(), page: 3);
      final cubit = await pumpHome(tester);
      expect(currentCard(tester), 1);

      for (var i = 0; i < 3; i++) {
        await swipe(tester); // cards 2, 3, 4
      }
      expect(currentCard(tester), 4);
      expect(server.requestsOf('featured'), ['featured/1']);

      await swipe(tester); // card 5 = 8 - 3
      expect(currentCard(tester), 5);
      expect(server.requestsOf('featured'), ['featured/1', 'featured/2']);
      expect(
        find.byType(CircularProgressIndicator),
        findsNothing,
        reason: 'silent prefetch',
      );

      hold.complete();
      await settle(tester);
      expect((cubit.state as HomeLoaded).featured, hasLength(16));
      expect(currentCard(tester), 5, reason: 'still on the same card');
      expectShowing(tester, cubit, 6, index: 5);
    });

    testWidgets('carousel FAILURE: retry row BELOW the carousel (current card '
        'and background unchanged); Retry asks the SAME page', (tester) async {
      serveFull();
      server.on('featured', FakeYtsAnswer.httpError(), page: 2);
      final cubit = await pumpHome(tester);
      for (var i = 0; i < 4; i++) {
        await swipe(tester);
      }
      expect(server.requestsOf('featured'), ['featured/1', 'featured/2']);

      final retryRow = find.text(LoadMoreFooter.errorText);
      expect(retryRow, findsOneWidget);
      expect(
        tester.getTopLeft(retryRow).dy,
        greaterThan(tester.getBottomLeft(find.byType(PageView)).dy),
        reason: 'below the carousel, not a card inside it',
      );
      expect((cubit.state as HomeLoaded).featured, hasLength(8));
      expectShowing(tester, cubit, 6, index: 5);

      server.on('featured', FakeYtsAnswer.movies(ids(9, 8)), page: 2);
      await tester.tap(find.text(LoadMoreFooter.retryText));
      await settle(tester);

      expect(server.requestsOf('featured'), [
        'featured/1',
        'featured/2',
        'featured/2',
      ]);
      expect(retryRow, findsNothing);
      expect((cubit.state as HomeLoaded).featured, hasLength(16));
      expectShowing(tester, cubit, 6, index: 5);
    });

    testWidgets('genre rows paginate INDEPENDENTLY: scrolling Sci-Fi loads '
        'only Sci-Fi page 2', (tester) async {
      serveFull();
      server.on('Sci-Fi', FakeYtsAnswer.movies(ids(220)), page: 2);
      final cubit = await pumpHome(tester);

      await scrollRowToEnd(tester, 'Sci-Fi');
      await settle(tester);

      expect(server.requestsOf('Sci-Fi'), ['Sci-Fi/1', 'Sci-Fi/2']);
      expect(server.requestsOf('Action'), ['Action/1']);
      expect(server.requestsOf('Animation'), ['Animation/1']);
      expect(server.requestsOf('featured'), ['featured/1']);
      final state = cubit.state as HomeLoaded;
      expect(state.section('Sci-Fi')!.movies, hasLength(40));
      expect(state.section('Action')!.movies, hasLength(20));
    });

    testWidgets('a row shows a spinner tile while loading, a Retry tile on '
        'failure (other rows unaffected); Retry asks the SAME page', (
      tester,
    ) async {
      final hold = Completer<void>();
      serveFull();
      server.on(
        'Animation',
        FakeYtsAnswer.httpError(),
        page: 2,
        waitFor: hold.future,
      );
      final cubit = await pumpHome(tester);

      await scrollRowToEnd(tester, 'Animation');
      final animationRow = find.ancestor(
        of: find.text('Animation'),
        matching: find.byType(CategorySection),
      );
      Finder inRow(Finder finder) =>
          find.descendant(of: animationRow, matching: finder);
      await scrollRowToEnd(tester, 'Animation'); // reveal the end tile
      expect(inRow(find.byType(CircularProgressIndicator)), findsOneWidget);

      hold.complete();
      await settle(tester);
      await scrollRowToEnd(tester, 'Animation');
      expect(inRow(find.text(LoadMoreFooter.retryText)), findsOneWidget);
      expect(
        find.text(LoadMoreFooter.retryText),
        findsOneWidget,
        reason: 'only this row failed',
      );
      expect(
        (cubit.state as HomeLoaded).section('Animation')!.movies,
        hasLength(20),
        reason: 'movies kept',
      );

      server.on('Animation', FakeYtsAnswer.movies(ids(320)), page: 2);
      final retry = inRow(find.text(LoadMoreFooter.retryText));
      await tester.ensureVisible(retry); // the row is below the fold
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await settle(tester);

      expect(server.requestsOf('Animation'), [
        'Animation/1',
        'Animation/2',
        'Animation/2',
      ]);
      expect(
        (cubit.state as HomeLoaded).section('Animation')!.movies,
        hasLength(40),
      );
      expect(server.requestsOf('Action'), ['Action/1']);
    });

    testWidgets('a SHORT row page ends that row (no extra request)', (
      tester,
    ) async {
      serveFull();
      server
        ..on('Action', FakeYtsAnswer.movies(ids(120, 5)), page: 2)
        ..on('Action', FakeYtsAnswer.movies(ids(130)), page: 3);
      await pumpHome(tester);

      await scrollRowToEnd(tester, 'Action');
      await settle(tester);
      await scrollRowToEnd(tester, 'Action');
      await settle(tester);

      expect(server.requestsOf('Action'), ['Action/1', 'Action/2']);
    });

    testWidgets('"See More" still opens the genre', (tester) async {
      serveFull();
      final opened = <String>[];
      setScreenSize(tester, const Size(430, 932));
      final deps = AppDependencies.remote(dio: server.createDio());
      final cubit = HomeCubit(
        getMovies: deps.getMovies,
        getMoviesByGenre: deps.getMoviesByGenre,
        featuredPageSize: GetMoviesUseCase.defaultLimit,
        sectionPageSize: MovieDataSource.pageSize,
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit..load(),
              child: HomeScreen(onSeeMore: opened.add),
            ),
          ),
        ),
      );
      await settle(tester);

      final seeMore = find.text('See More').at(1);
      await tester.ensureVisible(seeMore);
      await tester.pumpAndSettle();
      await tester.tap(seeMore);

      expect(opened, ['Sci-Fi']);
    });

    testWidgets('small screen (320x568): row Retry tile and carousel retry '
        'row fit (no overflow)', (tester) async {
      serveFull();
      server
        ..on('featured', FakeYtsAnswer.httpError(), page: 2)
        ..on('Action', FakeYtsAnswer.httpError(), page: 2);
      await pumpHome(tester, size: const Size(320, 568));

      for (var i = 0; i < 4; i++) {
        await swipe(tester);
      }
      await scrollRowToEnd(tester, 'Action');
      await settle(tester);
      await scrollRowToEnd(tester, 'Action');

      expect(find.text(LoadMoreFooter.retryText), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}

/// The carousel's visible page is [index], that page shows movie [id], and
/// the blurred background shows the SAME movie.
void expectShowing(
  WidgetTester tester,
  HomeCubit cubit,
  int id, {
  required int index,
}) {
  final controller = tester.widget<PageView>(find.byType(PageView)).controller!;
  expect(controller.page!.round(), index, reason: 'visible carousel page');
  expect(
    (cubit.state as HomeLoaded).featured[index].id,
    id,
    reason: 'movie on the visible page',
  );
  expect(find.byKey(ValueKey(id)), findsOneWidget, reason: 'background');
  expect(
    find.descendant(
      of: find.byType(AnimatedSwitcher),
      matching: find.byType(ImageFiltered),
    ),
    findsOneWidget,
    reason: 'only ONE background poster after the transition',
  );
}

/// Lets the fake HTTP answers arrive and the UI settle. Network images
/// fail fast in tests (their fallback is shown), so this ends quickly.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
