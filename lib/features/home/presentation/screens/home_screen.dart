import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/widgets/app_image.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/home/presentation/cubit/home_cubit.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/home/presentation/widgets/category_section.dart';
import 'package:movie/features/home/presentation/widgets/headline_banner.dart';
import 'package:movie/features/home/presentation/widgets/movies_carousel.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/load_more_scroll_listener.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';
import 'package:movie/features/movies/presentation/widgets/load_more_footer.dart';

/// Home tab. Shows a spinner, an error with "Try Again", or the content,
/// depending on [HomeCubit]'s state.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeMore});

  /// Called with a genre name when "See More" is tapped (opens Browse).
  final ValueChanged<String> onSeeMore;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) => switch (state) {
        HomeLoading() => const Center(child: CircularProgressIndicator()),
        HomeError(:final message) => ErrorView(
          message: message,
          onRetry: context.read<HomeCubit>().load,
        ),
        HomeLoaded(:final featured) when featured.isEmpty => const EmptyState(
          message: 'No movies available right now',
        ),
        HomeLoaded(:final featuredFeed, :final sections) => _HomeContent(
          featuredFeed: featuredFeed,
          sections: sections,
          onSeeMore: onSeeMore,
        ),
      },
    );
  }
}

/// The loaded Home UI.
///
/// Layers (bottom to top):
/// 1. the CURRENT carousel movie's poster, blurred and darkened,
/// 2. a gradient into the background color,
/// 3. the scrollable content.
///
/// The carousel position is ephemeral UI state, so it stays in setState.
class _HomeContent extends StatefulWidget {
  const _HomeContent({
    required this.featuredFeed,
    required this.sections,
    required this.onSeeMore,
  });

  /// The carousel's movies and paging state.
  final PagedMovies featuredFeed;
  final List<HomeSection> sections;

  /// Movies in the carousel (the SAME list object until it changes, which
  /// didUpdateWidget relies on).
  List<Movie> get featured => featuredFeed.movies;
  final ValueChanged<String> onSeeMore;

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  // Start on the 2nd movie so cards show on both sides (Figma).
  late int _currentIndex = widget.featured.length > 1 ? 1 : 0;

  /// Key of the carousel. Changed only when [_currentIndex] must move
  /// because the list changed: the carousel is then rebuilt with a fresh
  /// PageController that starts on the new [_currentIndex], so the visible
  /// card and the background always show the same movie.
  int _carouselKey = 0;

  /// The featured list can change while this widget stays mounted (e.g. a
  /// reload whose answers arrive before HomeLoading is painted). Keep the
  /// SAME movie selected (by id) even if its index changed; if it is gone,
  /// keep the same position, limited to the new list.
  @override
  void didUpdateWidget(_HomeContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.featured, oldWidget.featured)) return;
    final newIndex = _indexAfterChange(oldWidget.featured, widget.featured);
    if (newIndex != _currentIndex) {
      _currentIndex = newIndex;
      _carouselKey++;
    }
  }

  int _indexAfterChange(List<Movie> before, List<Movie> after) {
    if (after.isEmpty) return 0;
    if (_currentIndex < before.length) {
      final selectedId = before[_currentIndex].id;
      final index = after.indexWhere((movie) => movie.id == selectedId);
      if (index != -1) return index;
    }
    return _currentIndex.clamp(0, after.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final cubit = context.read<HomeCubit>();
    // Defensive: HomeScreen shows EmptyState for an empty list.
    final current = widget.featured.isEmpty
        ? null
        : widget.featured[_currentIndex];

    return Stack(
      children: [
        // 1) Blurred background poster that follows the carousel.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: size.height * 0.75,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: current == null
                ? const SizedBox.shrink()
                : ImageFiltered(
                    key: ValueKey(current.id),
                    imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: AppImage(
                      current.posterUrl,
                      width: size.width,
                      height: size.height * 0.75,
                    ),
                  ),
          ),
        ),
        // 2) Darken + fade to the background color.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.5, 0.75],
                colors: [
                  AppColors.background.withValues(alpha: 0.6),
                  AppColors.background.withValues(alpha: 0.8),
                  AppColors.background,
                ],
              ),
            ),
          ),
        ),
        // 3) Content.
        SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: bottomPadding + 16),
            child: Column(
              children: [
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: HeadlineBanner.available(),
                ),
                const SizedBox(height: 12),
                MoviesCarousel(
                  key: ValueKey('carousel-$_carouselKey'),
                  initialIndex: _currentIndex,
                  movies: widget.featured,
                  onPageChanged: (i) => setState(() => _currentIndex = i),
                  // Prefetch the next page 3 cards before the end (silent).
                  onNearEnd: cubit.loadMoreFeatured,
                ),
                // A failed carousel page: retry row BELOW the carousel, not
                // a card inside it (keeps the index <-> background link).
                LoadMoreFooter(
                  isLoading: false,
                  hasError: widget.featuredFeed.loadMoreError != null,
                  onRetry: cubit.retryLoadMoreFeatured,
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: HeadlineBanner.watch(),
                ),
                const SizedBox(height: 16),
                for (final section in widget.sections) ...[
                  CategorySection(
                    title: section.genre,
                    movies: section.movies,
                    onSeeMore: () => widget.onSeeMore(section.genre),
                    // Each row pages on its own (by genre).
                    pagination: PaginationConfig.fromFeed(
                      section.feed,
                      onLoadMore: () => cubit.loadMoreSection(section.genre),
                      onRetry: () => cubit.retryLoadMoreSection(section.genre),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
