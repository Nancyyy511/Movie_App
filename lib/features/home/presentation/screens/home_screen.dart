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
        HomeLoaded(:final featured, :final sections) => _HomeContent(
          featured: featured,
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
    required this.featured,
    required this.sections,
    required this.onSeeMore,
  });

  final List<Movie> featured;
  final List<HomeSection> sections;
  final ValueChanged<String> onSeeMore;

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  // Start on the 2nd movie so cards show on both sides (Figma).
  late int _currentIndex = widget.featured.length > 1 ? 1 : 0;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final current = widget.featured[_currentIndex];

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
            child: ImageFiltered(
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
                  child: HeadlineBanner('Available Now'),
                ),
                const SizedBox(height: 12),
                MoviesCarousel(
                  initialIndex: _currentIndex,
                  movies: widget.featured,
                  onPageChanged: (i) => setState(() => _currentIndex = i),
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: HeadlineBanner('Watch Now'),
                ),
                const SizedBox(height: 16),
                for (final section in widget.sections) ...[
                  CategorySection(
                    title: section.genre,
                    movies: section.movies,
                    onSeeMore: () => widget.onSeeMore(section.genre),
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
