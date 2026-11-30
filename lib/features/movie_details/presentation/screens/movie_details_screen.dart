import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/theme/app_text_styles.dart';
import 'package:movie/core/utils/ui_helpers.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/core/widgets/section_title.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_cubit.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_state.dart';
import 'package:movie/features/movie_details/presentation/widgets/cast_card.dart';
import 'package:movie/features/movie_details/presentation/widgets/details_hero.dart';
import 'package:movie/features/movie_details/presentation/widgets/screenshots_section.dart';
import 'package:movie/features/movie_details/presentation/widgets/stat_chip.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/widgets/genre_chip.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/library_state.dart';

/// Movie Details - one long vertical scroll.
///
/// Open it with:
/// `Navigator.pushNamed(context, AppRoutes.movieDetails, arguments: movie)`
/// AppRouter reads the argument and provides a [MovieDetailsCubit].
///
/// Uses two cubits:
/// - [MovieDetailsCubit]: this movie's details + similar movies.
/// - [LibraryCubit] (app-wide): bookmark + history.
class MovieDetailsScreen extends StatefulWidget {
  const MovieDetailsScreen({super.key});

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  @override
  void initState() {
    super.initState();
    // Opening a movie adds it to the user's History (shown on Profile).
    // Done after the first frame so other screens listening to
    // LibraryCubit don't rebuild in the middle of this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final movie = context.read<MovieDetailsCubit>().state.movie;
      context.read<LibraryCubit>().addToHistory(movie);
    });
  }

  void _notAvailableYet() =>
      showAppMessage(context, 'Streaming is not currently supported.');

  Future<void> _toggleBookmark(Movie movie) async {
    final added = await context.read<LibraryCubit>().toggleWatchList(movie);
    if (!mounted || added == null) return; // null = error, shown by listener
    showAppMessage(
      context,
      added ? 'Added to your Watch List' : 'Removed from your Watch List',
    );
  }

  @override
  Widget build(BuildContext context) {
    const sectionGap = SizedBox(height: 24);

    // Shows a message if saving to the watch list/history fails.
    return BlocListener<LibraryCubit, LibraryState>(
      listenWhen: (previous, current) =>
          current.errorMessage != null &&
          current.errorMessage != previous.errorMessage,
      listener: (context, state) =>
          showAppMessage(context, state.errorMessage!),
      child: BlocBuilder<MovieDetailsCubit, MovieDetailsState>(
        builder: (context, state) {
          final movie = state.movie;
          return Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Rebuilds only the hero when THIS movie's bookmark changes.
                  BlocSelector<LibraryCubit, LibraryState, bool>(
                    selector: (library) => library.isInWatchList(movie),
                    builder: (context, isBookmarked) => DetailsHero(
                      movie: movie,
                      isBookmarked: isBookmarked,
                      onBookmark: () => _toggleBookmark(movie),
                      onPlay: _notAvailableYet,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.screenPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        AppButton(
                          text: 'Watch',
                          height: 58,
                          backgroundColor: AppColors.red,
                          textColor: AppColors.white,
                          onPressed: _notAvailableYet,
                        ),
                        const SizedBox(height: 16),
                        _StatsRow(movie: movie),
                        ..._buildScreenshots(context, state, sectionGap),
                        ..._buildSimilar(context, state, sectionGap),
                        sectionGap,
                        const _SectionHeader('Summary'),
                        Text(movie.summary, style: AppTextStyles.body),
                        if (movie.cast.isNotEmpty) ...[
                          sectionGap,
                          const _SectionHeader('Cast'),
                          for (final person in movie.cast) ...[
                            CastCard(cast: person),
                            const SizedBox(height: 8),
                          ],
                        ],
                        sectionGap,
                        const _SectionHeader('Genres'),
                        Wrap(
                          spacing: 16,
                          runSpacing: 12,
                          children: [
                            for (final genre in movie.genres)
                              GenreChip(label: genre, isStatic: true),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// "Screen Shots" slot, driven by the DETAILS request: spinner, the
  /// details error + retry (details only), or the screenshots.
  List<Widget> _buildScreenshots(
    BuildContext context,
    MovieDetailsState state,
    Widget gap,
  ) {
    switch (state.status) {
      case MovieDetailsStatus.loading:
        return [
          gap,
          const _SectionHeader('Screen Shots'),
          const Center(child: CircularProgressIndicator()),
        ];
      case MovieDetailsStatus.failure:
        return [
          gap,
          ErrorView(
            message: state.errorMessage ?? 'Could not load movie details.',
            onRetry: context.read<MovieDetailsCubit>().retryDetails,
          ),
        ];
      case MovieDetailsStatus.loaded:
        return [
          gap,
          const _SectionHeader('Screen Shots'),
          ScreenshotsSection(screenshots: state.movie.screenshots),
        ];
    }
  }

  /// "Similar" section, driven by the SIMILAR request: spinner, error +
  /// retry (similar only), or grid (hidden when there are none).
  List<Widget> _buildSimilar(
    BuildContext context,
    MovieDetailsState state,
    Widget gap,
  ) {
    switch (state.similarStatus) {
      case MovieDetailsStatus.loading:
        return [gap, const Center(child: CircularProgressIndicator())];
      case MovieDetailsStatus.failure:
        return [
          gap,
          ErrorView(
            message:
                state.similarErrorMessage ?? 'Could not load similar movies.',
            onRetry: context.read<MovieDetailsCubit>().retrySimilar,
          ),
        ];
      case MovieDetailsStatus.loaded:
        if (state.similar.isEmpty) return const [];
        return [
          gap,
          const _SectionHeader('Similar'),
          MovieGrid(
            movies: state.similar,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
          ),
        ];
    }
  }
}

/// Likes, runtime and rating chips.
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: StatChip(icon: Icons.favorite, value: '${movie.likes}'),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: StatChip(
            icon: Icons.access_time_filled,
            value: '${movie.runtimeMinutes}',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: StatChip(
            icon: Icons.star_rounded,
            value: movie.rating.toStringAsFixed(1),
          ),
        ),
      ],
    );
  }
}

/// Shared [SectionTitle] at the Details size, with spacing below it.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionTitle(title: title, fontSize: 24),
    );
  }
}
