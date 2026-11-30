import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// What a paginated list needs to show and drive "load more".
///
/// Built from a cubit's [PagedMovies] with [PaginationConfig.fromFeed].
class PaginationConfig {
  const PaginationConfig({
    required this.canLoadMore,
    required this.isLoadingMore,
    required this.hasError,
    required this.onLoadMore,
    required this.onRetry,
  });

  /// [onLoadMore] = the cubit's loadMore, [onRetry] = its retryLoadMore
  /// (which requests the SAME failed page).
  factory PaginationConfig.fromFeed(
    PagedMovies feed, {
    required VoidCallback onLoadMore,
    required VoidCallback onRetry,
  }) => PaginationConfig(
    canLoadMore: feed.canLoadMore,
    isLoadingMore: feed.isLoadingMore,
    hasError: feed.loadMoreError != null,
    onLoadMore: onLoadMore,
    onRetry: onRetry,
  );

  final bool canLoadMore;
  final bool isLoadingMore;
  final bool hasError;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
}

/// Calls [onLoadMore] when the scroll view in [child] is NEAR its end:
/// less than [extentFactor] x the viewport size is left to scroll (one
/// screen by default; works for vertical AND horizontal scroll views).
///
/// It checks:
/// - while the user scrolls (any scroll update or overscroll),
/// - after layout (content that does not fill the viewport has nothing
///   left to scroll, so it loads at once),
/// - after a page completes ([canLoadMore] turns true again) or the tab
///   becomes visible.
///
/// Endless-loading guard: the checks that are NOT caused by scrolling
/// ("automatic") may load at most [maxAutoLoadsWithoutGrowth] pages in a
/// row that add no new movies ([itemCount] does not grow). The counter is
/// reset as soon as new movies arrive. User scrolling is never blocked by
/// the guard, so the user can always ask for the next page.
///
/// Ignores nested scroll views (only depth 0) and does nothing while
/// hidden, e.g. a tab kept alive by IndexedStack ([Visibility.of]).
/// Calling [onLoadMore] too often is harmless: the cubits ignore a call
/// while a page is loading.
class LoadMoreScrollListener extends StatefulWidget {
  const LoadMoreScrollListener({
    super.key,
    required this.canLoadMore,
    required this.onLoadMore,
    required this.itemCount,
    required this.child,
    this.extentFactor = 1.0,
  });

  /// Whether a page may be requested now (see [PagedMovies.canLoadMore]).
  final bool canLoadMore;

  final VoidCallback onLoadMore;

  /// Number of movies loaded so far: tells the guard whether a page added
  /// any new movie.
  final int itemCount;

  /// The scroll view (vertical or horizontal).
  final Widget child;

  /// Load when less than this many viewports are left to scroll.
  final double extentFactor;

  /// See the class doc (approved: 2).
  static const int maxAutoLoadsWithoutGrowth = 2;

  @override
  State<LoadMoreScrollListener> createState() => _LoadMoreScrollListenerState();
}

class _LoadMoreScrollListenerState extends State<LoadMoreScrollListener> {
  /// The last metrics of OUR scroll view (null until its first layout).
  ScrollMetrics? _metrics;

  /// Automatic loads since new movies were last added.
  int _autoLoadsWithoutGrowth = 0;

  /// [LoadMoreScrollListener.onLoadMore] was called and the parent has not
  /// rebuilt this widget since. Automatic checks wait for that rebuild, so
  /// two checks in the same frame (layout + "page completed") count as ONE
  /// load, not two.
  bool _awaitingUpdate = false;

  bool _isVisible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasVisible = _isVisible;
    // Registers a dependency: called again when the tab is shown/hidden.
    _isVisible = Visibility.of(context);
    if (_isVisible && !wasVisible) _checkAfterFrame();
  }

  @override
  void didUpdateWidget(LoadMoreScrollListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    // "A page finished" = loading is possible again after it was not, OR
    // after WE requested a page: a fast page can start AND end before the
    // next frame, so the "loading" state may never be built here.
    final pageFinished =
        widget.canLoadMore && (!oldWidget.canLoadMore || _awaitingUpdate);
    final grew = widget.itemCount > oldWidget.itemCount;
    _awaitingUpdate = false;
    if (grew) _autoLoadsWithoutGrowth = 0;
    // Re-check after a page that added NOTHING (e.g. duplicates): the
    // layout did not change, so the last metrics are still right, and the
    // user may still be near the end without scrolling.
    //
    // After a page that ADDED movies, the last metrics are outdated:
    // - Movies added BEYOND the laid-out area (more than the cache extent
    //   below the viewport) cause no new layout until the user scrolls;
    //   re-checking with the old metrics would load page after page
    //   without the user scrolling. So: no re-check.
    // - Movies added inside it cause a new layout, whose
    //   ScrollMetricsNotification re-checks with correct values.
    // - Exception: content that did NOT fill the viewport. New movies are
    //   then added in view, and if they still do not fill it, nothing
    //   changes in the metrics (no notification): re-check, the old
    //   metrics ("nothing to scroll") are still right.
    final metrics = _metrics;
    final didNotFill =
        metrics != null &&
        metrics.hasContentDimensions &&
        metrics.maxScrollExtent <= metrics.minScrollExtent;
    if (pageFinished && (!grew || didNotFill)) _checkAfterFrame();
  }

  /// Re-checks once the new layout is known. The scroll view reports new
  /// metrics in a MICROTASK queued during layout, which runs only after
  /// the post-frame callbacks; queuing this check as a microtask from the
  /// post-frame callback puts it AFTER that report, so it never uses
  /// outdated metrics (e.g. "nothing left to scroll" from before a page
  /// added movies).
  void _checkAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduleMicrotask(() {
        if (mounted) _check(automatic: true);
      });
    });
  }

  bool _onNotification(Notification notification) {
    if (notification is ScrollMetricsNotification) {
      if (notification.depth != 0) return false;
      _metrics = notification.metrics;
      _check(automatic: true); // layout: first layout or new content size
    } else if (notification is ScrollUpdateNotification ||
        notification is OverscrollNotification) {
      final scroll = notification as ScrollNotification;
      if (scroll.depth != 0) return false;
      _metrics = scroll.metrics;
      _check(automatic: false); // the list is being scrolled
    }
    return false; // let ancestors see the notification too
  }

  void _check({required bool automatic}) {
    final metrics = _metrics;
    if (!mounted || !_isVisible || !widget.canLoadMore || metrics == null) {
      return;
    }
    if (!metrics.hasContentDimensions || !metrics.hasViewportDimension) return;
    final threshold = metrics.viewportDimension * widget.extentFactor;
    if (metrics.extentAfter >= threshold) return; // not near the end yet
    if (automatic) {
      if (_awaitingUpdate) return; // this load was already requested
      if (_autoLoadsWithoutGrowth >=
          LoadMoreScrollListener.maxAutoLoadsWithoutGrowth) {
        return; // only user scrolling may load more now
      }
      _autoLoadsWithoutGrowth++;
    }
    _awaitingUpdate = true;
    widget.onLoadMore();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<Notification>(
      onNotification: _onNotification,
      child: widget.child,
    );
  }
}
