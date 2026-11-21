import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/constants/app_colors.dart';

/// The EN / AR toggle with two round flags inside a gold-bordered pill.
/// The selected flag gets a gold ring.
///
/// For now it only switches its own visual state (UI phase). Real
/// translation will be added later with flutter_localizations.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({
    super.key,
    required this.isEnglish,
    required this.onChanged,
  });

  final bool isEnglish;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.primary, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Flag(
            asset: AppAssets.flagUs,
            label: 'English',
            selected: isEnglish,
            onTap: () => onChanged(true),
          ),
          const SizedBox(width: 14),
          _Flag(
            asset: AppAssets.flagEg,
            label: 'Arabic',
            selected: !isEnglish,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag({
    required this.asset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String asset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 3,
            ),
          ),
          child: ClipOval(
            child: Image.asset(asset, width: 28, height: 28, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}
