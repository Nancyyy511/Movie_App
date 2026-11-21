import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/browse/presentation/screens/browse_screen.dart';
import 'package:movie/features/home/presentation/screens/home_screen.dart';
import 'package:movie/features/main_layout/presentation/widgets/app_bottom_nav_bar.dart';
import 'package:movie/features/profile/presentation/screens/profile_screen.dart';
import 'package:movie/features/search/presentation/screens/search_screen.dart';

/// The screen after login: holds the 4 tabs and the floating bottom nav.
///
/// Why [IndexedStack]? It keeps all 4 tabs alive, so switching tabs keeps
/// each tab's scroll position and typed search text.
///
/// The tab cubits (Home, Search, Browse) are provided by AppRouter around
/// this screen. The selected TAB is simple UI state, so it uses setState.
class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  static const int homeTab = 0;
  static const int browseTab = 2;

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = MainLayout.homeTab;

  /// Home "See More": select the genre in Browse, then show the Browse tab.
  void _openBrowse(String genre) {
    context.read<BrowseCubit>().selectGenre(genre);
    setState(() => _currentIndex = MainLayout.browseTab);
  }

  @override
  Widget build(BuildContext context) {
    // Android back button: from another tab go back to Home first.
    return PopScope(
      canPop: _currentIndex == MainLayout.homeTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = MainLayout.homeTab);
      },
      child: Scaffold(
        // extendBody lets content scroll *behind* the floating nav bar.
        extendBody: true,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            HomeScreen(onSeeMore: _openBrowse),
            const SearchScreen(),
            const BrowseScreen(),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: AppBottomNavBar(
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
        ),
      ),
    );
  }
}
