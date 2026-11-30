import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/browse/presentation/screens/browse_screen.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie_genres.dart';
import 'package:movie/features/movies/presentation/widgets/genre_chip.dart';

import 'package:movie/features/movies/presentation/paging/load_more_scroll_listener.dart';
import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';

import '../../../../helpers/fake_yts_server.dart';
import '../../../../helpers/test_app.dart';

/// BrowseScreen with the production wiring against a fake YTS server.
/// (The sample-data Browse test is in widget_test.dart and unchanged.)
void main() {
  late FakeYtsServer server;

  setUp(() => server = FakeYtsServer());

  /// Ids [from] .. [from + count - 1].
  List<Object> range(int from, [int count = 20]) => [
    for (var i = 0; i < count; i++) from + i,
  ];

  /// Pumps BrowseScreen alone with a BrowseCubit built from the remote
  /// wiring, starts its first load (like AppRouter) and waits for it.
  Future<BrowseCubit> pumpBrowse(
    WidgetTester tester, {
    int pageSize = MovieDataSource.pageSize,
    Size size = const Size(430, 932),
  }) async {
    setScreenSize(tester, size);
    final deps = AppDependencies.remote(dio: server.createDio());
    // The production page size, as AppRouter passes it (unless a test
    // needs another one).
    final cubit = BrowseCubit(
      getMoviesByGenre: deps.getMoviesByGenre,
      pageSize: pageSize,
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit..load(),
            child: const BrowseScreen(),
          ),
        ),
      ),
    );
    await settle(tester);
    return cubit;
  }

  GenreChip chip(WidgetTester tester, String genre) =>
      tester.widget<GenreChip>(find.widgetWithText(GenreChip, genre));

  /// Labels of the selected chips among those BUILT (the row is lazy).
  List<String> selectedChips(WidgetTester tester) => [
    for (final c in tester.widgetList<GenreChip>(find.byType(GenreChip)))
      if (c.isSelected) c.label,
  ];

  /// Scrolls the (lazy) chip row forward until [genre]'s chip is visible.
  Future<void> revealChip(WidgetTester tester, String genre) async {
    await tester.scrollUntilVisible(
      find.widgetWithText(GenreChip, genre),
      150,
      scrollable: find
          .ancestor(
            of: find.byType(GenreChip).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapChip(WidgetTester tester, String genre) async {
    await revealChip(tester, genre);
    await tester.tap(find.widgetWithText(GenreChip, genre));
  }

  /// Scroll offset of the movie grid.
  double gridOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(MovieGrid),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;

  testWidgets('chips for the 11 genres, Action selected, grid from the API', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    server.on('Action', FakeYtsAnswer.movies([1, 2, 3]));

    await pumpBrowse(tester);

    for (final genre in MovieGenres.all) {
      await revealChip(tester, genre); // in order: always scrolls forward
      expect(chip(tester, genre).isSelected, genre == 'Action');
    }
    expect(byLabelStart('Movie 1,'), findsOneWidget);
    expect(byLabelStart('Movie 3,'), findsOneWidget);
    expect(server.requestLog, ['Action/1']);
    semantics.dispose();
  });

  testWidgets('tapping a chip: spinner (chips stay), then that genre', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final hold = Completer<void>();
    server
      ..on('Action', FakeYtsAnswer.movies([1]))
      ..on('Comedy', FakeYtsAnswer.movies([50, 51]), waitFor: hold.future);
    await pumpBrowse(tester);

    await tapChip(tester, 'Comedy');
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(MovieGrid), findsNothing);
    expect(chip(tester, 'Comedy').isSelected, isTrue);

    hold.complete();
    await settle(tester);

    expect(byLabelStart('Movie 50,'), findsOneWidget);
    expect(byLabelStart('Movie 1,'), findsNothing);
    expect(selectedChips(tester), ['Comedy']);
    expect(server.requestLog, ['Action/1', 'Comedy/1']);
    semantics.dispose();
  });

  testWidgets('an empty genre -> "No movies in this genre yet"', (
    tester,
  ) async {
    server.on('Action', FakeYtsAnswer.noMovies());

    await pumpBrowse(tester);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('No movies in this genre yet'), findsOneWidget);
    expect(find.byType(MovieGrid), findsNothing);
  });

  testWidgets('an error -> ErrorView below the chips; "Try Again" reloads '
      'the SELECTED genre', (tester) async {
    final semantics = tester.ensureSemantics();
    server
      ..on('Action', FakeYtsAnswer.movies([1]))
      ..on('Drama', FakeYtsAnswer.networkError());
    await pumpBrowse(tester);

    await tapChip(tester, 'Drama');
    await settle(tester);
    expect(find.byType(ErrorView), findsOneWidget);
    expect(
      find.text('Could not load movies. Please try again.'),
      findsOneWidget,
    );
    expect(find.byType(GenreChip), findsWidgets, reason: 'chips stay');

    server.on('Drama', FakeYtsAnswer.movies([70]));
    await tester.tap(find.text('Try Again'));
    await settle(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(byLabelStart('Movie 70,'), findsOneWidget);
    expect(server.requestLog, ['Action/1', 'Drama/1', 'Drama/1']);
    semantics.dispose();
  });

  testWidgets('changing genre starts the new grid at the top', (tester) async {
    server
      ..on('Action', FakeYtsAnswer.movies(range(1)))
      ..on('Comedy', FakeYtsAnswer.movies(range(50)));
    await pumpBrowse(tester);

    await tester.drag(find.byType(MovieGrid), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(gridOffset(tester), greaterThan(0));

    await tapChip(tester, 'Comedy');
    await settle(tester);

    expect(gridOffset(tester), 0);
  });

  // ===========================================================================
  // Phase 6: pagination UI (replaces the earlier "scrolling to the end does
  // NOT load page 2" test).
  group('pagination UI', () {
    ScrollPosition gridPosition(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(MovieGrid),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    /// Scrolls the grid to [pixels] (a user-like scroll) and lets the
    /// request start.
    Future<void> scrollTo(WidgetTester tester, double pixels) async {
      gridPosition(tester).jumpTo(pixels);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> scrollToEnd(WidgetTester tester) =>
        scrollTo(tester, gridPosition(tester).maxScrollExtent);

    Map<String, dynamic> queryOf(FakeYtsServer server, int request) =>
        server.requests[request].queryParameters;

    Finder footerSpinner() => find.descendant(
      of: find.byType(LoadMoreFooter),
      matching: find.byType(CircularProgressIndicator),
    );

    testWidgets('page 2 loads when ONE screen is left, not before; spinner '
        'below the kept movies; then appended', (tester) async {
      final semantics = tester.ensureSemantics();
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on(
          'Action',
          FakeYtsAnswer.movies(range(21)),
          page: 2,
          waitFor: hold.future,
        );
      final cubit = await pumpBrowse(tester);
      final position = gridPosition(tester);
      final viewport = position.viewportDimension;

      await scrollTo(tester, position.maxScrollExtent - viewport - 1);
      expect(server.requestLog, ['Action/1'], reason: 'more than one screen');

      await scrollTo(tester, position.maxScrollExtent - viewport + 1);
      expect(server.requestLog, ['Action/1', 'Action/2'], reason: 'near end');
      expect(queryOf(server, 1), {'genre': 'Action', 'limit': 20, 'page': 2});

      await scrollToEnd(tester);
      expect(footerSpinner(), findsOneWidget);
      expect(cubit.state.movies, hasLength(20), reason: 'movies kept');

      hold.complete();
      await settle(tester);
      expect(footerSpinner(), findsNothing);
      expect(cubit.state.movies, hasLength(40));
      await tester.scrollUntilVisible(
        byLabelStart('Movie 40,'),
        400,
        scrollable: find.descendant(
          of: find.byType(MovieGrid),
          matching: find.byType(Scrollable),
        ),
      );
      expect(byLabelStart('Movie 40,'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a partly repeated page 2 is shown without duplicates', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        // 11..30: 11..20 repeat page 1.
        ..on('Action', FakeYtsAnswer.movies(range(11)), page: 2)
        ..on('Action', FakeYtsAnswer.noMovies(), page: 3);
      final cubit = await pumpBrowse(tester);

      await scrollToEnd(tester);
      await settle(tester);

      expect(cubit.state.movies, hasLength(30));
      await tester.scrollUntilVisible(
        byLabelStart('Movie 11,'),
        -400,
        scrollable: find.descendant(
          of: find.byType(MovieGrid),
          matching: find.byType(Scrollable),
        ),
      );
      expect(byLabelStart('Movie 11,'), findsOneWidget, reason: 'once');
      semantics.dispose();
    });

    testWidgets('an EMPTY page ends pagination: no more requests', (
      tester,
    ) async {
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on('Action', FakeYtsAnswer.noMovies(), page: 2);
      await pumpBrowse(tester);

      await scrollToEnd(tester);
      await settle(tester);
      for (var i = 0; i < 3; i++) {
        await tester.fling(find.byType(MovieGrid), const Offset(0, -800), 3000);
        await settle(tester);
      }

      expect(server.requestLog, ['Action/1', 'Action/2']);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a SHORT page (< 20) ends pagination: no empty extra '
        'request', (tester) async {
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on('Action', FakeYtsAnswer.movies(range(21, 5)), page: 2);
      final cubit = await pumpBrowse(tester);

      await scrollToEnd(tester);
      await settle(tester);
      await scrollToEnd(tester);
      await settle(tester);

      expect(cubit.state.movies, hasLength(25));
      expect(server.requestLog, ['Action/1', 'Action/2']);
    });

    testWidgets('a SHORT first page: nothing more is requested at all', (
      tester,
    ) async {
      server.on('Action', FakeYtsAnswer.movies(range(1, 5)));
      await pumpBrowse(tester);
      await settle(tester);
      await tester.fling(find.byType(MovieGrid), const Offset(0, -800), 3000);
      await settle(tester);

      expect(server.requestLog, ['Action/1']);
    });

    testWidgets('a page of ONLY duplicates: the next page is still loaded '
        'automatically (the list did not grow)', (tester) async {
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on('Action', FakeYtsAnswer.movies(range(1)), page: 2) // all seen
        ..on('Action', FakeYtsAnswer.movies(range(21)), page: 3);
      final cubit = await pumpBrowse(tester);

      await scrollToEnd(tester);
      await settle(tester);

      expect(server.requestLog, ['Action/1', 'Action/2', 'Action/3']);
      expect(cubit.state.movies, hasLength(40));
    });

    testWidgets('pages of ONLY duplicates forever: 2 automatic loads, then it '
        'stops (no infinite loop); a user scroll loads the next one', (
      tester,
    ) async {
      server.on('Action', FakeYtsAnswer.movies(range(1)));
      for (final page in [2, 3, 4, 5]) {
        server.on('Action', FakeYtsAnswer.movies(range(1)), page: page);
      }
      server.on('Action', FakeYtsAnswer.movies(range(21)), page: 6);
      final cubit = await pumpBrowse(tester);

      await scrollToEnd(tester); // user: page 2
      for (var i = 0; i < 6; i++) {
        await settle(tester);
      }
      // 1 by scrolling + 2 automatic, then capped.
      expect(server.requestLog, [
        'Action/1',
        'Action/2',
        'Action/3',
        'Action/4',
      ]);

      await tester.drag(find.byType(MovieGrid), const Offset(0, -300));
      await settle(tester);
      expect(server.requestLog.last, 'Action/5', reason: 'user scroll');

      await tester.drag(find.byType(MovieGrid), const Offset(0, -300));
      await settle(tester);
      expect(server.requestLog.last, 'Action/6');
      expect(cubit.state.movies, hasLength(40));
    });

    testWidgets('load-more FAILURE: movies kept, Retry footer; scrolling '
        'does not retry; Retry asks the SAME page', (tester) async {
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on('Action', FakeYtsAnswer.networkError(), page: 2);
      final cubit = await pumpBrowse(tester);

      await scrollToEnd(tester);
      await settle(tester);
      await scrollToEnd(tester);
      expect(find.text(LoadMoreFooter.errorText), findsOneWidget);
      expect(cubit.state.movies, hasLength(20));

      await tester.drag(find.byType(MovieGrid), const Offset(0, -300));
      await settle(tester);
      expect(server.requestLog, ['Action/1', 'Action/2'], reason: 'no retry');

      server.on('Action', FakeYtsAnswer.movies(range(21)), page: 2);
      final retry = find.text(LoadMoreFooter.retryText);
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await settle(tester);

      expect(server.requestLog, ['Action/1', 'Action/2', 'Action/2']);
      expect(cubit.state.movies, hasLength(40));
      expect(find.text(LoadMoreFooter.errorText), findsNothing);
    });

    testWidgets('repeated flings while page 2 loads -> ONE request', (
      tester,
    ) async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on(
          'Action',
          FakeYtsAnswer.movies(range(21)),
          page: 2,
          waitFor: hold.future,
        );
      await pumpBrowse(tester);

      for (var i = 0; i < 4; i++) {
        await tester.fling(
          find.byType(MovieGrid),
          const Offset(0, -2000),
          5000,
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      hold.complete();
      await settle(tester);

      expect(server.requestsOf('Action'), ['Action/1', 'Action/2']);
    });

    testWidgets('switching genre while Action page 2 is pending: Action '
        'movies are not appended to Comedy; Comedy is not stuck loading', (
      tester,
    ) async {
      final hold = Completer<void>();
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on(
          'Action',
          FakeYtsAnswer.movies(range(21)),
          page: 2,
          waitFor: hold.future,
        )
        ..on('Comedy', FakeYtsAnswer.movies(range(100)));
      final cubit = await pumpBrowse(tester);
      await scrollToEnd(tester);
      expect(footerSpinner(), findsOneWidget);

      // Not tapChip: its pumpAndSettle never settles while the footer
      // spinner animates. The chip row is not lazy, so the chip exists.
      final comedy = find.widgetWithText(GenreChip, 'Comedy');
      await tester.ensureVisible(comedy);
      await tester.pump();
      await tester.tap(comedy);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(cubit.state.selectedGenre, 'Comedy');
      hold.complete();
      await settle(tester);

      expect(cubit.state.selectedGenre, 'Comedy');
      expect(cubit.state.movies.map((m) => m.id), range(100));
      expect(cubit.state.feed.isLoadingMore, isFalse);
      expect(footerSpinner(), findsNothing);
    });

    testWidgets('a first page that does NOT fill the screen loads the next '
        'pages without any scrolling', (tester) async {
      // pageSize 4 (full pages of 4): 4 movies = 2 rows, far from filling.
      server
        ..on('Action', FakeYtsAnswer.movies(range(1, 4)))
        ..on('Action', FakeYtsAnswer.movies(range(5, 4)), page: 2)
        ..on('Action', FakeYtsAnswer.movies(range(9, 2)), page: 3); // short
      final cubit = await pumpBrowse(tester, pageSize: 4);
      await settle(tester);
      await settle(tester);

      expect(server.requestLog, ['Action/1', 'Action/2', 'Action/3']);
      expect(cubit.state.movies, hasLength(10));
      expect(cubit.state.feed.hasMore, isFalse);
    });

    testWidgets('a big (tablet) screen not filled by page 1 loads page 2 on '
        'its own', (tester) async {
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on('Action', FakeYtsAnswer.movies(range(21)), page: 2)
        ..on('Action', FakeYtsAnswer.noMovies(), page: 3);
      // 20 movies (10 rows) do not fill a 4000 px tall screen.
      await pumpBrowse(tester, size: const Size(430, 4000));
      await settle(tester);

      expect(server.requestsOf('Action'), contains('Action/2'));
    });

    testWidgets('small screen (320x568): the error footer fits (no '
        'overflow)', (tester) async {
      server
        ..on('Action', FakeYtsAnswer.movies(range(1)))
        ..on('Action', FakeYtsAnswer.httpError(), page: 2);
      await pumpBrowse(tester, size: const Size(320, 568));

      await scrollToEnd(tester);
      await settle(tester);
      await scrollToEnd(tester);

      expect(find.text(LoadMoreFooter.retryText), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('movies appended by cubit.loadMore() appear in the grid', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    server
      ..on('Action', FakeYtsAnswer.movies(range(1)))
      ..on('Action', FakeYtsAnswer.movies([21, 22]), page: 2);
    final cubit = await pumpBrowse(tester);

    // Dio's answer only arrives while the test pumps (fake clock).
    final loadMore = cubit.loadMore();
    await settle(tester);
    await loadMore;

    expect(cubit.state.movies, hasLength(22));
    await tester.scrollUntilVisible(
      byLabelStart('Movie 22,'),
      400,
      scrollable: find.descendant(
        of: find.byType(MovieGrid),
        matching: find.byType(Scrollable),
      ),
    );
    expect(byLabelStart('Movie 22,'), findsOneWidget);
    semantics.dispose();
  });

  group('MainLayout: Home "See More"', () {
    /// Pumps the real MainLayout (Home + Browse cubits from AppRouter) and
    /// taps "See More" on the Home row number [row] (0 Action, 1 Sci-Fi,
    /// 2 Animation).
    Future<void> seeMore(WidgetTester tester, int row) async {
      server
        ..on('featured', FakeYtsAnswer.movies([1, 2, 3]))
        ..on('Action', FakeYtsAnswer.movies([10, 11]))
        ..on('Sci-Fi', FakeYtsAnswer.movies([20, 21]))
        ..on('Animation', FakeYtsAnswer.movies([30, 31]));
      await pumpApp(
        tester,
        AppRoutes.mainLayout,
        dependencies: AppDependencies.remote(dio: server.createDio()),
      );
      await settle(tester);

      // Accepted for now (Phase 3 decision): Home's Action row and
      // Browse's first load send the SAME request at startup.
      expect(server.requestsOf('Action'), ['Action/1', 'Action/1']);
      expect(server.requestLog, hasLength(5));

      final button = find.text('See More').at(row);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await settle(tester);
    }

    testWidgets('PRODUCTION page sizes (AppRouter): featured pages of 8 keep '
        'paging; a short Browse page ends; offstage tabs load nothing', (
      tester,
    ) async {
      server
        ..on('featured', FakeYtsAnswer.movies([1, 2, 3, 4, 5, 6, 7, 8]))
        ..on('featured', FakeYtsAnswer.movies([9, 10]), page: 2)
        ..on('Action', FakeYtsAnswer.movies([10, 11]))
        ..on('Sci-Fi', FakeYtsAnswer.movies([20, 21]))
        ..on('Animation', FakeYtsAnswer.movies([30, 31]));
      await pumpApp(
        tester,
        AppRoutes.mainLayout,
        dependencies: AppDependencies.remote(dio: server.createDio()),
      );
      await settle(tester);

      // Startup: Home's 4 + Browse's 1, nothing else (Browse is offstage
      // and its 2 movies end the feed; rows of 2 end theirs).
      expect(server.requestLog, hasLength(5));

      // Carousel: 8 = a FULL featured page (8), so reaching card
      // length - 3 prefetches page 2 (with pageSize 20 it would not).
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(PageView), const Offset(-250, 0));
        await settle(tester);
      }
      expect(server.requestsOf('featured'), ['featured/1', 'featured/2']);

      // Browse: 2 movies < 20 = the last page: no page 2, even though the
      // grid does not fill the screen.
      await tester.tap(find.byTooltip('Browse'));
      await settle(tester);
      await tester.fling(find.byType(MovieGrid), const Offset(0, -500), 2000);
      await settle(tester);
      expect(server.requestsOf('Action'), ['Action/1', 'Action/1']);
      // The grid IS paginated (it has the listener), it just has no more.
      expect(
        find.descendant(
          of: find.byType(MovieGrid),
          matching: find.byType(LoadMoreScrollListener),
        ),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('on Sci-Fi opens Browse with Sci-Fi selected and loaded', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await seeMore(tester, 1);

      final browse = tester.element(find.byType(BrowseScreen));
      final state = browse.read<BrowseCubit>().state;
      expect(state.selectedGenre, 'Sci-Fi');
      expect(state.status, BrowseStatus.loaded);
      expect(byLabelStart('Movie 20,'), findsOneWidget);
      expect(server.requestsOf('Sci-Fi'), ['Sci-Fi/1', 'Sci-Fi/1']);
      semantics.dispose();
    });

    // Rows on Home: 0 Action, 1 Sci-Fi (9th of 11 chips: off screen at
    // first, the case of the fixed bug), 2 Animation.
    for (final (row, genre) in [
      (0, 'Action'),
      (1, 'Sci-Fi'),
      (2, 'Animation'),
    ]) {
      testWidgets('on $genre: Browse shows $genre with its chip selected AND '
          'scrolled into view', (tester) async {
        await seeMore(tester, row);

        expect(selectedChips(tester), [genre]);
        expectChipOnScreen(tester, genre);
        final state = tester
            .element(find.byType(BrowseScreen))
            .read<BrowseCubit>()
            .state;
        expect(state.selectedGenre, genre);
        expect(state.status, BrowseStatus.loaded);
      });
    }

    testWidgets('See More on Sci-Fi, then on Action: the row scrolls BACK to '
        'Action', (tester) async {
      await seeMore(tester, 1);
      expectChipOnScreen(tester, 'Sci-Fi');

      await tester.tap(find.byTooltip('Home'));
      await tester.pumpAndSettle();
      final button = find.text('See More').at(0);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await settle(tester);

      expect(selectedChips(tester), ['Action']);
      expectChipOnScreen(tester, 'Action');
    });
  });

  group('chip row (not lazy)', () {
    testWidgets('all 11 chips are built, even those off screen', (
      tester,
    ) async {
      server.on('Action', FakeYtsAnswer.movies([1]));

      await pumpBrowse(tester);

      expect([
        for (final c in tester.widgetList<GenreChip>(find.byType(GenreChip)))
          c.label,
      ], MovieGenres.all);
      expect(selectedChips(tester), ['Action']);
    });

    testWidgets('manual scrolling: drag the row, tap the last chip (War) -> '
        'selected and loaded', (tester) async {
      final semantics = tester.ensureSemantics();
      server
        ..on('Action', FakeYtsAnswer.movies([1]))
        ..on('War', FakeYtsAnswer.movies([90]));
      await pumpBrowse(tester);
      expect(chipIsOnScreen(tester, 'War'), isFalse, reason: 'off screen');

      await tester.drag(
        find.widgetWithText(GenreChip, 'Action'),
        const Offset(-2000, 0),
      );
      await tester.pumpAndSettle();
      expectChipOnScreen(tester, 'War');

      await tester.tap(find.widgetWithText(GenreChip, 'War'));
      await settle(tester);

      expect(selectedChips(tester), ['War']);
      expect(byLabelStart('Movie 90,'), findsOneWidget);
      expect(server.requestLog, ['Action/1', 'War/1']);
      semantics.dispose();
    });
  });
}

const double _screenWidth = 430;

/// Whether [genre]'s chip is fully inside the screen width.
bool chipIsOnScreen(WidgetTester tester, String genre) {
  final rect = tester.getRect(find.widgetWithText(GenreChip, genre));
  return rect.left >= 0 && rect.right <= _screenWidth;
}

void expectChipOnScreen(WidgetTester tester, String genre) => expect(
  chipIsOnScreen(tester, genre),
  isTrue,
  reason:
      '$genre chip should be scrolled into view: '
      '${tester.getRect(find.widgetWithText(GenreChip, genre))}',
);

/// Lets the fake HTTP answers arrive and the UI settle. Network images
/// fail fast in tests (their fallback is shown), so this ends quickly.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
