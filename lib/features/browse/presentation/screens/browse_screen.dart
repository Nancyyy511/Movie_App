import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/movies/presentation/widgets/genre_chip.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';

/// Browse tab: horizontal genre chips + 2-column grid of that genre.
///
/// All data comes from [BrowseCubit]. The only local state is the chip
/// keys used to scroll the selected chip into view.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  // One key per chip so we can scroll the selected chip into view.
  final Map<String, GlobalKey> _chipKeys = {};

  void _revealChip(String genre) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chipContext = _chipKeys[genre]?.currentContext;
      if (chipContext == null) return;
      Scrollable.ensureVisible(
        chipContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 300),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    // The genre can change from outside (Home "See More") -> reveal its chip.
    return BlocConsumer<BrowseCubit, BrowseState>(
      listenWhen: (previous, current) =>
          previous.selectedGenre != current.selectedGenre,
      listener: (context, state) => _revealChip(state.selectedGenre),
      builder: (context, state) {
        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              const SizedBox(height: AppDimens.screenPadding),
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.screenPadding,
                  ),
                  itemCount: state.genres.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppDimens.listGap),
                  itemBuilder: (context, index) {
                    final genre = state.genres[index];
                    return Center(
                      child: GenreChip(
                        key: _chipKeys.putIfAbsent(genre, GlobalKey.new),
                        label: genre,
                        isSelected: genre == state.selectedGenre,
                        onTap: () =>
                            context.read<BrowseCubit>().selectGenre(genre),
                      ),
                    );
                  },
                ),
              ),
              Expanded(child: _buildGrid(context, state, bottomPadding)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGrid(
    BuildContext context,
    BrowseState state,
    double bottomPadding,
  ) {
    switch (state.status) {
      case BrowseStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case BrowseStatus.failure:
        return ErrorView(
          message: state.errorMessage ?? 'Could not load movies.',
          onRetry: context.read<BrowseCubit>().load,
        );
      case BrowseStatus.loaded:
        if (state.movies.isEmpty) {
          return const EmptyState(message: 'No movies in this genre yet');
        }
        // A new key per genre resets the grid scroll to the top.
        return MovieGrid(
          key: ValueKey(state.selectedGenre),
          movies: state.movies,
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding + 16),
        );
    }
  }
}
