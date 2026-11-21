import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// One selectable avatar tile in the avatar picker sheet.
/// Every tile has a gold border; the selected one gets a gold background.
class AvatarItem extends StatelessWidget {
  const AvatarItem({
    super.key,
    required this.imagePath,
    required this.isSelected,
    this.onTap,
  });

  final String imagePath;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.56)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.primary),
          ),
          child: Image.asset(imagePath, fit: BoxFit.contain),
        ),
      ),
    );
  }
}
