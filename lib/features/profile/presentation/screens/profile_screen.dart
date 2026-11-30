import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/utils/ui_helpers.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/library_state.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_state.dart';
import 'package:movie/features/profile/presentation/widgets/profile_header.dart';

/// Profile tab: header + "Watch List / History" tabs.
///
/// Uses [NestedScrollView] so the big header scrolls away and the tab bar
/// stays pinned at the top - important on small phones.
///
/// Reads [ProfileCubit] (user) and [LibraryCubit] (lists). Bookmarking a
/// movie on Details updates [LibraryCubit], so this screen updates
/// instantly.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Signs out of Firebase (and Google). MoviesApp then clears this user's
  /// profile, watch list and history and returns to Login.
  Future<void> _exit(BuildContext context) async {
    final error = await context.read<AuthCubit>().logout();
    if (error != null && context.mounted) showAppMessage(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.profileHeader,
              child: SafeArea(
                bottom: false,
                child: BlocBuilder<ProfileCubit, ProfileState>(
                  builder: (context, profileState) {
                    return switch (profileState) {
                      // Signed out (only for a moment, during logout).
                      ProfileInitial() => const SizedBox(height: 240),
                      ProfileLoading() => const SizedBox(
                        height: 240,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      ProfileError(:final message) => SizedBox(
                        height: 240,
                        child: ErrorView(
                          message: message,
                          onRetry: context.read<ProfileCubit>().load,
                        ),
                      ),
                      ProfileLoaded(:final profile) =>
                        BlocBuilder<LibraryCubit, LibraryState>(
                          builder: (context, library) => ProfileHeader(
                            user: profile,
                            watchListCount: library.watchList.length,
                            historyCount: library.history.length,
                            onEditProfile: () => Navigator.pushNamed(
                              context,
                              AppRoutes.updateProfile,
                            ),
                            onExit: () => _exit(context),
                          ),
                        ),
                    };
                  },
                ),
              ),
            ),
          ),
          const SliverPersistentHeader(
            pinned: true,
            delegate: _TabBarDelegate(),
          ),
        ],
        body: TabBarView(
          children: [
            _MoviesTab(select: (state) => state.watchList),
            _MoviesTab(select: (state) => state.history),
          ],
        ),
      ),
    );
  }
}

/// Grid (3 columns) or the popcorn empty state.
class _MoviesTab extends StatelessWidget {
  const _MoviesTab({required this.select});

  /// Which list of the library this tab shows.
  final List<Movie> Function(LibraryState state) select;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    // Rebuilds only when THIS tab's list or the loading flag changes.
    return BlocBuilder<LibraryCubit, LibraryState>(
      buildWhen: (previous, current) =>
          select(previous) != select(current) ||
          previous.isLoading != current.isLoading,
      builder: (context, state) {
        final movies = select(state);
        if (movies.isEmpty && state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (movies.isEmpty) return const EmptyState();
        return MovieGrid(
          movies: movies,
          crossAxisCount: 3,
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding + 16),
        );
      },
    );
  }
}

/// Keeps the tab bar pinned while the header scrolls.
class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  const _TabBarDelegate();

  static const double _height = 72;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return const ColoredBox(
      color: AppColors.profileHeader,
      child: TabBar(
        indicatorColor: AppColors.primary,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: AppColors.white,
        unselectedLabelColor: AppColors.white,
        dividerColor: Colors.transparent,
        labelStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
        tabs: [
          Tab(
            icon: Icon(Icons.format_list_bulleted, color: AppColors.primary),
            text: 'Watch List',
          ),
          Tab(
            icon: Icon(Icons.folder, color: AppColors.primary),
            text: 'History',
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarDelegate oldDelegate) => false;
}
