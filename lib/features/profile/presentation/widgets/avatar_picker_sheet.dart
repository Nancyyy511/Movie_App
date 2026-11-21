import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/features/profile/presentation/widgets/avatar_item.dart';

/// Opens the avatar bottom sheet and returns the chosen index
/// (or null if the user closes it without choosing).
///
/// `showModalBottomSheet` returns a Future: whatever we pass to
/// `Navigator.pop(context, value)` inside the sheet comes back here.
Future<int?> showAvatarPickerSheet(
  BuildContext context, {
  required int selectedIndex,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => AvatarPickerSheet(selectedIndex: selectedIndex),
  );
}

/// 3x3 grid of avatars; the selected one has a gold background.
class AvatarPickerSheet extends StatelessWidget {
  const AvatarPickerSheet({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: GridView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.all(18),
        itemCount: AppAssets.avatars.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 108 / 105,
        ),
        itemBuilder: (context, index) => AvatarItem(
          imagePath: AppAssets.avatars[index],
          isSelected: index == selectedIndex,
          onTap: () => Navigator.pop(context, index),
        ),
      ),
    );
  }
}
