import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/load_more_scroll_listener.dart';
import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';
import 'package:movie/features/movies/presentation/widgets/movie_card.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';

Movie _movie(int id) => Movie(
  id: id,
  title: 'Movie $id',
  year: 2020,
  posterUrl: '',
  rating: 7,
  runtimeMinutes: 100,
  likes: 0,
  genres: const ['Action'],
  summary: '',
);

List<Movie> _movies(int count) => [for (var i = 1; i <= count; i++) _movie(i)];

PaginationConfig _pagination({
  bool canLoadMore = true,
  bool isLoadingMore = false,
  bool hasError = false,
  VoidCallback? onLoadMore,
  VoidCallback? onRetry,
}) => PaginationConfig(
  canLoadMore: canLoadMore,
  isLoadingMore: isLoadingMore,
  hasError: hasError,
  onLoadMore: onLoadMore ?? () {},
  onRetry: onRetry ?? () {},
);

void main() {
  Future<void> pumpGrid(WidgetTester tester, Widget grid) async {
    tester.view.physicalSize = const Size(860, 1864);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: grid)));
    await tester.pump();
  }

  group('without pagination (Profile, Similar): unchanged plain GridView', () {
    testWidgets('2 columns: a GridView, no listener, no footer', (
      tester,
    ) async {
      await pumpGrid(tester, MovieGrid(movies: _movies(4)));

      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(CustomScrollView), findsNothing);
      expect(find.byType(LoadMoreScrollListener), findsNothing);
      expect(find.byType(LoadMoreFooter), findsNothing);
      expect(find.byType(MovieCard), findsNWidgets(4));

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 2);
      expect(delegate.crossAxisSpacing, 20);
      expect(delegate.mainAxisSpacing, 8);
      expect(
        grid.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
    });

    testWidgets('Profile: 3 columns, same spacing as before', (tester) async {
      await pumpGrid(tester, MovieGrid(movies: _movies(6), crossAxisCount: 3));

      final delegate =
          tester.widget<GridView>(find.byType(GridView)).gridDelegate
              as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 3);
      expect(delegate.crossAxisSpacing, 16);
      expect(delegate.mainAxisSpacing, 16);
      expect(find.byType(LoadMoreScrollListener), findsNothing);
    });

    testWidgets('Similar: shrink-wrapped, not scrollable by itself', (
      tester,
    ) async {
      await pumpGrid(
        tester,
        SingleChildScrollView(
          child: MovieGrid(movies: _movies(4), shrinkWrap: true),
        ),
      );

      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(grid.shrinkWrap, isTrue);
      expect(grid.physics, isA<NeverScrollableScrollPhysics>());
      expect(find.byType(LoadMoreScrollListener), findsNothing);
    });

    test('shrinkWrap + pagination is rejected', () {
      expect(
        () => MovieGrid(
          movies: const [],
          shrinkWrap: true,
          pagination: _pagination(),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('with pagination (Browse, Search)', () {
    testWidgets('slivers + listener, same grid layout and keyboard '
        'dismissal; no footer when idle', (tester) async {
      await pumpGrid(
        tester,
        MovieGrid(movies: _movies(4), pagination: _pagination()),
      );

      expect(find.byType(GridView), findsNothing);
      expect(find.byType(LoadMoreScrollListener), findsOneWidget);
      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(
        scrollView.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
      final delegate =
          tester.widget<SliverGrid>(find.byType(SliverGrid)).gridDelegate
              as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 2);
      expect(delegate.crossAxisSpacing, 20);
      expect(delegate.mainAxisSpacing, 8);
      expect(find.byType(MovieCard), findsNWidgets(4));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(LoadMoreFooter.retryText), findsNothing);
    });

    testWidgets('loading: a spinner AFTER the movies, movies kept', (
      tester,
    ) async {
      await pumpGrid(
        tester,
        MovieGrid(
          movies: _movies(4),
          pagination: _pagination(canLoadMore: false, isLoadingMore: true),
        ),
      );

      expect(find.byType(MovieCard), findsNWidgets(4));
      final spinner = find.descendant(
        of: find.byType(LoadMoreFooter),
        matching: find.byType(CircularProgressIndicator),
      );
      expect(spinner, findsOneWidget);
      expect(
        tester.getTopLeft(spinner).dy,
        greaterThan(tester.getBottomLeft(find.byType(MovieCard).last).dy),
      );
    });

    testWidgets('error: message + Retry, movies kept; Retry calls onRetry', (
      tester,
    ) async {
      var retries = 0;
      await pumpGrid(
        tester,
        MovieGrid(
          movies: _movies(4),
          pagination: _pagination(
            canLoadMore: false,
            hasError: true,
            onRetry: () => retries++,
          ),
        ),
      );

      expect(find.byType(MovieCard), findsNWidgets(4));
      expect(find.text(LoadMoreFooter.errorText), findsOneWidget);
      await tester.tap(find.text(LoadMoreFooter.retryText));
      expect(retries, 1);
    });

    testWidgets('a grid that does not fill the screen asks for more', (
      tester,
    ) async {
      var loads = 0;
      await pumpGrid(
        tester,
        MovieGrid(
          movies: _movies(2),
          pagination: _pagination(onLoadMore: () => loads++),
        ),
      );
      await tester.pump();

      expect(loads, greaterThanOrEqualTo(1));
    });
  });
}
