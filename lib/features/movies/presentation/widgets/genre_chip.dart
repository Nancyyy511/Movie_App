import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';

/// Genre label in two styles:
/// - selectable tab (Browse): gold border; selected = gold fill + dark text.
/// - static (Movie Details): dark surface box with white text ([isStatic]).
class GenreChip extends StatelessWidget {
  const GenreChip({
    super.key,
    required this.label,
    this.isSelected = false,
    this.onTap,
    this.isStatic = false,
  });

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final bool isStatic;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color textColor;
    final Color? borderColor;

    if (isStatic) {
      background = AppColors.surface;
      textColor = AppColors.white;
      borderColor = null;
    } else if (isSelected) {
      background = AppColors.primary;
      textColor = AppColors.background;
      borderColor = AppColors.primary;
    } else {
      background = Colors.transparent;
      textColor = AppColors.primary;
      borderColor = AppColors.primary;
    }

    return Semantics(
      button: onTap != null,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 36, minWidth: 90),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(
              isStatic ? 12 : AppDimens.radius,
            ),
            border: borderColor == null
                ? null
                : Border.all(color: borderColor, width: 2),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: isStatic ? 16 : 20,
              fontWeight: isStatic ? FontWeight.w400 : FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
