import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/movies/presentation/paging/load_more_scroll_listener.dart';

/// A list driven like a cubit feed: [onLoadMore] is ignored while a page is
/// loading (like the cubits), and the TEST decides when the page completes
/// and how many NEW items it adds ([finish]).
class _Feed extends StatefulWidget {
  const _Feed({
    required this.initialItems,
    this.axis = Axis.vertical,
    this.hasMore = true,
    this.nestedRow = false,
    this.instantAdd,
  });

  final int initialItems;
  final Axis axis;
  final bool hasMore;

  /// When set, every accepted page completes AT ONCE (in the same frame)
  /// with this many new items: the "loading" state is never built.
  final int? instantAdd;

  /// Item 0 holds its own horizontal list (an unrelated nested scrollable).
  final bool nestedRow;

  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> {
  late int items = widget.initialItems;
  late bool hasMore = widget.hasMore;
  bool loading = false;

  /// Every call of onLoadMore, accepted or not.
  int rawCalls = 0;

  /// Calls that started a page (what a cubit would send as a request).
  int requests = 0;

  void _onLoadMore() {
    rawCalls++;
    if (loading || !hasMore) return;
    requests++;
    setState(() => loading = true);
    final instantAdd = widget.instantAdd;
    if (instantAdd != null) finish(added: instantAdd); // same frame
  }

  /// The pending page completes with [added] NEW items.
  void finish({int added = 0, bool end = false}) => setState(() {
    loading = false;
    items += added;
    if (end) hasMore = false;
  });

  @override
  Widget build(BuildContext context) {
    return LoadMoreScrollListener(
      canLoadMore: !loading && hasMore,
      onLoadMore: _onLoadMore,
      itemCount: items,
      child: ListView.builder(
        scrollDirection: widget.axis,
        itemExtent: 100,
        itemCount: items,
        itemBuilder: (context, i) {
          if (widget.nestedRow && i == 0) {
            return ListView.builder(
              key: const Key('nested'),
              scrollDirection: Axis.horizontal,
              itemExtent: 100,
              itemCount: 30,
              itemBuilder: (_, j) => Text('nested $j'),
            );
          }
          return Text('item $i');
        },
      ),
    );
  }
}

void main() {
  // Default test surface: 800 x 600 logical pixels.
  Future<_FeedState> pumpFeed(WidgetTester tester, _Feed feed) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: feed)));
    await tester.pump(); // layout notifications are delivered after it
    return tester.state<_FeedState>(find.byType(_Feed));
  }

  ScrollPosition outerPosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(LoadMoreScrollListener),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  /// Lets frames, post-frame checks and microtasks run.
  Future<void> settle(WidgetTester tester, [int frames = 10]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  // ===========================================================================
  group('trigger threshold: one viewport left', () {
    testWidgets('vertical: nothing while MORE than one screen is left; loads '
        'once less is left (before the exact end)', (tester) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 30));
      final position = outerPosition(tester);
      // 30 x 100 = 3000 px of content, viewport 600 -> max 2400.
      expect(position.maxScrollExtent, 2400);

      position.jumpTo(2400 - 601); // 601 px left
      await tester.pump();
      expect(feed.requests, 0);

      position.jumpTo(2400 - 599); // 599 px left (< one viewport)
      await tester.pump();
      expect(feed.requests, 1);
      expect(position.pixels, lessThan(position.maxScrollExtent));
    });

    testWidgets('horizontal: the same rule with the viewport WIDTH', (
      tester,
    ) async {
      final feed = await pumpFeed(
        tester,
        const _Feed(initialItems: 30, axis: Axis.horizontal),
      );
      final position = outerPosition(tester);
      // 3000 px, viewport 800 -> max 2200.
      expect(position.maxScrollExtent, 2200);

      position.jumpTo(2200 - 801);
      await tester.pump();
      expect(feed.requests, 0);

      position.jumpTo(2200 - 799);
      await tester.pump();
      expect(feed.requests, 1);
    });

    testWidgets('a long list at the top sends nothing', (tester) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 30));
      await settle(tester);

      expect(feed.requests, 0);
    });

    testWidgets('nothing when canLoadMore is false (no more pages)', (
      tester,
    ) async {
      final feed = await pumpFeed(
        tester,
        const _Feed(initialItems: 3, hasMore: false),
      );
      await settle(tester);
      outerPosition(tester).jumpTo(0);
      await settle(tester);

      expect(feed.rawCalls, 0);
    });
  });

  // ===========================================================================
  group('content that does not fill the viewport', () {
    testWidgets('loads the next page at once, without scrolling', (
      tester,
    ) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 3));
      await settle(tester);

      expect(feed.requests, 1);
    });

    testWidgets('keeps loading while each page adds movies and the screen '
        'is still not full; stops when it is', (tester) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 2));
      await settle(tester);
      expect(feed.requests, 1);

      feed.finish(added: 2); // 400 px: still not full
      await settle(tester);
      expect(feed.requests, 2);

      feed.finish(added: 20); // 2400 px: one viewport+ left at the top
      await settle(tester);
      expect(feed.requests, 2, reason: 'the screen is full now');
    });
  });

  // ===========================================================================
  group('endless-loading guard (max 2 automatic loads without new movies)', () {
    testWidgets('pages that add NO movies: exactly 2 automatic loads, then '
        'it stops (no infinite loop)', (tester) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 3));
      await settle(tester);
      expect(feed.requests, 1);

      feed.finish(); // no new movies
      await settle(tester);
      expect(feed.requests, 2);

      feed.finish(); // no new movies again
      await settle(tester, 60); // plenty of frames: nothing else happens
      expect(feed.requests, 2);
      expect(feed.loading, isFalse);
      expect(feed.rawCalls, 2, reason: 'each load counted ONCE');
    });

    testWidgets('new movies reset the counter', (tester) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 1));
      await settle(tester);
      feed.finish(); // no growth (count 1)
      await settle(tester);
      expect(feed.requests, 2); // (count 2)

      feed.finish(added: 1); // growth -> counter reset; still not full
      await settle(tester);
      expect(feed.requests, 3);

      feed.finish();
      await settle(tester);
      expect(feed.requests, 4);
      feed.finish();
      await settle(tester, 60);
      expect(feed.requests, 4, reason: 'capped again after 2 empty loads');
    });

    testWidgets('after the cap, the USER scrolling can still load more', (
      tester,
    ) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 3));
      await settle(tester);
      feed.finish();
      await settle(tester);
      feed.finish();
      await settle(tester, 30);
      expect(feed.requests, 2, reason: 'capped');

      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await settle(tester);

      expect(feed.requests, 3, reason: 'a user scroll is never blocked');
    });

    testWidgets('at the end of a FULL list: scroll loads, then pages without '
        'new movies are re-checked automatically at most twice', (
      tester,
    ) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 30));
      final position = outerPosition(tester);
      position.jumpTo(position.maxScrollExtent); // user-driven scroll
      await tester.pump();
      expect(feed.requests, 1);

      for (var i = 0; i < 4; i++) {
        feed.finish(); // a page of duplicates: nothing new
        await settle(tester);
      }

      expect(feed.requests, 3, reason: '1 by scrolling + 2 automatic');
    });

    testWidgets('pages that complete in the SAME frame (loading state never '
        'built) and add nothing: still exactly 2 automatic loads', (
      tester,
    ) async {
      final feed = await pumpFeed(
        tester,
        const _Feed(initialItems: 3, instantAdd: 0),
      );
      await settle(tester, 60);

      expect(feed.requests, 2);
      expect(feed.loading, isFalse);
    });

    testWidgets('pages that complete in the SAME frame and add movies keep '
        'loading until the screen is full, then stop', (tester) async {
      final feed = await pumpFeed(
        tester,
        const _Feed(initialItems: 1, instantAdd: 2),
      );
      await settle(tester, 60);

      // The screen (600 px = 6 items) gets filled...
      expect(feed.items, greaterThan(6));
      // ...and loading STOPS on its own (no runaway).
      final requestsWhenFull = feed.requests;
      expect(requestsWhenFull, lessThan(10));
      await settle(tester, 60);
      expect(feed.requests, requestsWhenFull, reason: 'stopped');
    });

    testWidgets('NO RUNAWAY: movies added far below the visible area do not '
        'trigger more pages until the user scrolls', (tester) async {
      // 11 items: 500 px left (< one viewport) -> one automatic load. Its
      // 20 new items land BEYOND the laid-out area, which Flutter does not
      // lay out again until the user scrolls: the old metrics still say
      // "500 px left", and must NOT be used to load again.
      final feed = await pumpFeed(
        tester,
        const _Feed(initialItems: 11, instantAdd: 20),
      );
      await settle(tester, 60);
      expect(feed.requests, 1);
      expect(feed.items, 31);

      // ONE user scroll near the (real) end: exactly one more page; its
      // movies are added right below (laid out), the new metrics show
      // plenty left, so nothing else loads.
      final position = outerPosition(tester);
      position.jumpTo(3100 - 600 - 100); // 100 px left
      await settle(tester, 60);
      expect(feed.requests, 2);
      expect(feed.items, 51);
      expect(position.maxScrollExtent, 5100 - 600);
    });

    testWidgets('an empty page (no more pages) stops everything', (
      tester,
    ) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 3));
      await settle(tester);
      feed.finish(end: true);
      await settle(tester, 30);
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await settle(tester);

      expect(feed.requests, 1);
    });
  });

  // ===========================================================================
  group('scope', () {
    testWidgets('a NESTED scrollable reaching its end does not trigger', (
      tester,
    ) async {
      final feed = await pumpFeed(
        tester,
        const _Feed(initialItems: 30, nestedRow: true),
      );
      final nested = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const Key('nested')),
          matching: find.byType(Scrollable),
        ),
      );

      nested.position.jumpTo(nested.position.maxScrollExtent);
      await settle(tester);

      expect(feed.rawCalls, 0);
    });

    testWidgets('a HIDDEN tab (IndexedStack) loads nothing; once shown, '
        'it loads', (tester) async {
      var index = 0;
      late StateSetter setIndex;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setIndex = setState;
                return IndexedStack(
                  index: index,
                  children: const [
                    Text('other tab'),
                    _Feed(initialItems: 3), // would load: does not fill
                  ],
                );
              },
            ),
          ),
        ),
      );
      await settle(tester);
      final feed = tester.state<_FeedState>(
        find.byType(_Feed, skipOffstage: false),
      );
      expect(feed.rawCalls, 0, reason: 'hidden');

      setIndex(() => index = 1);
      await settle(tester);

      expect(feed.requests, 1, reason: 'visible now');
    });

    testWidgets('repeated scrolling near the end while loading sends ONE '
        'request', (tester) async {
      final feed = await pumpFeed(tester, const _Feed(initialItems: 30));
      final position = outerPosition(tester);

      for (var i = 0; i < 5; i++) {
        position.jumpTo(position.maxScrollExtent - 100.0 * i);
        await tester.pump();
      }
      await tester.fling(find.byType(ListView), const Offset(0, -500), 2000);
      await settle(tester);

      expect(feed.requests, 1);
    });
  });
}
