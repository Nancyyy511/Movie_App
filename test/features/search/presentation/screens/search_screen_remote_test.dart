import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/movie_details/presentation/screens/movie_details_screen.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';
import 'package:movie/features/search/presentation/screens/search_screen.dart';

import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';

import '../../../../helpers/fake_yts_server.dart';
import '../../../../helpers/test_app.dart';

/// SearchScreen with the production wiring against a fake YTS server.
/// (The sample-data Search test is in widget_test.dart.)
void main() {
  const debounce = SearchCubit.defaultDebounce;
  late FakeYtsServer server;

  setUp(() => server = FakeYtsServer());

  final field = find.byType(TextFormField);

  /// Pumps SearchScreen alone with a SearchCubit from the remote wiring.
  Future<SearchCubit> pumpSearch(WidgetTester tester) async {
    setScreenSize(tester, const Size(430, 932));
    final deps = AppDependencies.remote(dio: server.createDio());
    // The production page size, as AppRouter passes it.
    final cubit = SearchCubit(
      searchMovies: deps.searchMovies,
      pageSize: MovieDataSource.pageSize,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(value: cubit, child: const SearchScreen()),
        ),
      ),
    );
    addTearDown(() async {
      // Close inside the test's fake clock and let it finish.
      final closing = cubit.close();
      await tester.pump();
      await closing;
    });
    return cubit;
  }

  /// Types [text] and waits for the debounce + the answer.
  Future<void> typeAndWait(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.pump(debounce);
    await settle(tester);
  }

  testWidgets('initial: the popcorn illustration, no request', (tester) async {
    await pumpSearch(tester);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('No movies match your search'), findsNothing);
    expect(server.requestLog, isEmpty);
  });

  testWidgets('typing "matrix" key by key sends EXACTLY ONE request; '
      'spinner, then results', (tester) async {
    final semantics = tester.ensureSemantics();
    final hold = Completer<void>();
    server.on(
      'search:matrix',
      FakeYtsAnswer.movies([1, 2]),
      waitFor: hold.future,
    );
    await pumpSearch(tester);

    for (final text in ['m', 'ma', 'mat', 'matr', 'matri', 'matrix']) {
      await tester.enterText(field, text);
      await tester.pump(const Duration(milliseconds: 150)); // typing speed
    }
    expect(server.requestLog, isEmpty, reason: 'still within the debounce');
    expect(find.byType(EmptyState), findsOneWidget);

    await tester.pump(debounce);
    await tester.pump();
    expect(server.requestLog, ['search:matrix/1'], reason: 'ONE request');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    hold.complete();
    await settle(tester);
    expect(byLabelStart('Movie 1,'), findsOneWidget);
    expect(byLabelStart('Movie 2,'), findsOneWidget);
    expect(server.requestLog, ['search:matrix/1']);
    semantics.dispose();
  });

  testWidgets('results stay visible while the next query is debounced; '
      'whitespace-only edits send nothing', (tester) async {
    final semantics = tester.ensureSemantics();
    server
      ..on('search:matrix', FakeYtsAnswer.movies([1]))
      ..on('search:star', FakeYtsAnswer.movies([50]));
    await pumpSearch(tester);
    await typeAndWait(tester, 'matrix');

    await typeAndWait(tester, 'matrix ');
    expect(byLabelStart('Movie 1,'), findsOneWidget);
    expect(server.requestLog, ['search:matrix/1'], reason: 'same query');

    await tester.enterText(field, 'star');
    await tester.pump(const Duration(milliseconds: 399));
    expect(byLabelStart('Movie 1,'), findsOneWidget, reason: 'still shown');
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    await settle(tester);
    expect(byLabelStart('Movie 50,'), findsOneWidget);
    expect(byLabelStart('Movie 1,'), findsNothing);
    expect(server.requestLog, ['search:matrix/1', 'search:star/1']);
    semantics.dispose();
  });

  testWidgets('no results -> "No movies match your search"', (tester) async {
    server.on('search:zzqq', FakeYtsAnswer.noMovies());
    await pumpSearch(tester);

    await typeAndWait(tester, 'zzqq');

    expect(find.text('No movies match your search'), findsOneWidget);
    expect(find.byType(MovieGrid), findsNothing);
  });

  testWidgets('API error -> ErrorView; "Try Again" recovers', (tester) async {
    final semantics = tester.ensureSemantics();
    server.on('search:matrix', FakeYtsAnswer.networkError());
    await pumpSearch(tester);

    await typeAndWait(tester, 'matrix');
    expect(find.byType(ErrorView), findsOneWidget);
    expect(
      find.text('Could not load movies. Please try again.'),
      findsOneWidget,
    );

    server.on('search:matrix', FakeYtsAnswer.movies([1]));
    await tester.tap(find.text('Try Again'));
    await settle(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(byLabelStart('Movie 1,'), findsOneWidget);
    expect(server.requestLog, ['search:matrix/1', 'search:matrix/1']);
    semantics.dispose();
  });

  testWidgets('keyboard "Search" button searches AT ONCE; the pending '
      'debounced search is cancelled', (tester) async {
    final semantics = tester.ensureSemantics();
    server.on('search:matrix', FakeYtsAnswer.movies([1]));
    await pumpSearch(tester);

    await tester.enterText(field, 'matrix');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Dio's async pipeline needs a few fake-clock steps to reach the
    // server: 50 ms, far below the 400 ms debounce.
    await tester.pump(const Duration(milliseconds: 50));
    expect(server.requestLog, ['search:matrix/1'], reason: 'no 400 ms wait');

    await tester.pump(debounce * 2);
    await settle(tester);
    expect(server.requestLog, ['search:matrix/1'], reason: 'timer cancelled');
    expect(byLabelStart('Movie 1,'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('clearing the field -> popcorn AT ONCE, no request', (
    tester,
  ) async {
    server.on('search:matrix', FakeYtsAnswer.movies([1]));
    await pumpSearch(tester);
    await typeAndWait(tester, 'matrix');
    expect(find.byType(MovieGrid), findsOneWidget);

    await tester.enterText(field, '');
    await tester.pump();

    expect(find.byType(MovieGrid), findsNothing);
    expect(find.byType(EmptyState), findsOneWidget);
    await tester.pump(debounce * 2);
    expect(server.requestLog, ['search:matrix/1']);
  });

  // ===========================================================================
  // Phase 6: pagination UI (replaces the earlier "scrolling to the end does
  // NOT load page 2" test).
  group('pagination UI', () {
    List<Object> ids(int from, [int count = 20]) => [
      for (var i = 0; i < count; i++) from + i,
    ];

    ScrollPosition gridPosition(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(MovieGrid),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    Future<void> scrollToEnd(WidgetTester tester) async {
      final position = gridPosition(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('scrolling near the end loads page 2 of the SAME query; '
        'footer spinner; appended', (tester) async {
      final hold = Completer<void>();
      server
        ..on('search:the', FakeYtsAnswer.movies(ids(1)))
        ..on(
          'search:the',
          FakeYtsAnswer.movies(ids(21)),
          page: 2,
          waitFor: hold.future,
        );
      final cubit = await pumpSearch(tester);
      await typeAndWait(tester, 'the');

      await scrollToEnd(tester);
      expect(server.requestLog, ['search:the/1', 'search:the/2']);
      expect(server.requests[1].queryParameters, {
        'query_term': 'the',
        'limit': 20,
        'page': 2,
      });
      expect(
        find.descendant(
          of: find.byType(LoadMoreFooter),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      hold.complete();
      await settle(tester);
      expect((cubit.state as SearchLoaded).results, hasLength(40));
    });

    testWidgets('a SHORT result list (5 < 20): no page-2 request at all', (
      tester,
    ) async {
      server.on('search:matrix', FakeYtsAnswer.movies(ids(1, 5)));
      await pumpSearch(tester);
      await typeAndWait(tester, 'matrix');

      await tester.fling(find.byType(MovieGrid), const Offset(0, -500), 2000);
      await settle(tester);

      expect(server.requestLog, ['search:matrix/1']);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('load-more failure: results kept; Retry asks the SAME page', (
      tester,
    ) async {
      server
        ..on('search:the', FakeYtsAnswer.movies(ids(1)))
        ..on('search:the', FakeYtsAnswer.httpError(), page: 2);
      final cubit = await pumpSearch(tester);
      await typeAndWait(tester, 'the');

      await scrollToEnd(tester);
      await settle(tester);
      await scrollToEnd(tester);
      expect(find.text(LoadMoreFooter.errorText), findsOneWidget);
      expect((cubit.state as SearchLoaded).results, hasLength(20));

      server.on('search:the', FakeYtsAnswer.movies(ids(21)), page: 2);
      final retry = find.text(LoadMoreFooter.retryText);
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await settle(tester);

      expect(server.requestLog, [
        'search:the/1',
        'search:the/2',
        'search:the/2',
      ]);
      expect((cubit.state as SearchLoaded).results, hasLength(40));
    });

    testWidgets('changing the query while page 2 is pending: the old page '
        'is never appended to the new results', (tester) async {
      final hold = Completer<void>();
      server
        ..on('search:the', FakeYtsAnswer.movies(ids(1)))
        ..on(
          'search:the',
          FakeYtsAnswer.movies(ids(21)),
          page: 2,
          waitFor: hold.future,
        )
        ..on('search:star', FakeYtsAnswer.movies(ids(500)));
      final cubit = await pumpSearch(tester);
      await typeAndWait(tester, 'the');
      await scrollToEnd(tester);
      expect(server.requestLog.last, 'search:the/2');

      // Not typeAndWait: its pumpAndSettle never settles while the footer
      // spinner animates.
      await tester.enterText(field, 'star');
      await tester.pump(debounce);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      hold.complete();
      await settle(tester);

      final results = (cubit.state as SearchLoaded).results;
      expect(results.map((m) => m.id), ids(500));
      expect((cubit.state as SearchLoaded).feed.isLoadingMore, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  testWidgets('tapping a result opens Movie Details for that movie (full '
      'app, Search tab)', (tester) async {
    final semantics = tester.ensureSemantics();
    server
      ..on(
        'search:matrix',
        FakeYtsAnswer.movies([
          {'id': 7, 'title': 'The Matrix'},
        ]),
      )
      ..on('details:7', FakeYtsAnswer.details({'id': 7, 'title': 'The Matrix'}))
      ..on('suggestions:7', FakeYtsAnswer.movies([8]));
    // Home/Browse requests at startup are not served (404): their tabs
    // show an error, which does not matter here.
    await pumpApp(
      tester,
      AppRoutes.mainLayout,
      dependencies: AppDependencies.remote(dio: server.createDio()),
    );
    await settle(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();

    await typeAndWait(tester, 'matrix');
    await tester.tap(byLabelStart('The Matrix,'));
    await settle(tester);

    expect(find.byType(MovieDetailsScreen), findsOneWidget);
    expect(find.text('The Matrix'), findsWidgets);
    expect(server.requestsOf('search:matrix'), ['search:matrix/1']);
    expect(server.requestsOf('details:7'), ['details:7/1']);
    semantics.dispose();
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
