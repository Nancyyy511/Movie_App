import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';

/// Floating dark bar with 4 icons (Home, Search, Browse, Profile).
/// Figma: 413x61, 9px from the screen sides, active icon gold.
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = [
    (icon: Icons.home_rounded, label: 'Home'),
    (icon: Icons.search, label: 'Search'),
    (icon: Icons.explore, label: 'Browse'),
    (icon: Icons.person, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 0, 9, 8),
        child: Container(
          height: AppDimens.bottomNavHeight,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimens.radius),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < _items.length; i++)
                IconButton(
                  tooltip: _items[i].label,
                  iconSize: 28,
                  onPressed: () => onTap(i),
                  icon: Icon(
                    _items[i].icon,
                    color: i == currentIndex
                        ? AppColors.primary
                        : AppColors.white,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
