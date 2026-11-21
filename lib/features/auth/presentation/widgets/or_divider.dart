import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// "──── OR ────" divider on the Login screen.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    const line = Expanded(
      child: Divider(
        color: AppColors.primary,
        thickness: 1,
        indent: 50,
        endIndent: 16,
      ),
    );
    const lineRight = Expanded(
      child: Divider(
        color: AppColors.primary,
        thickness: 1,
        indent: 16,
        endIndent: 50,
      ),
    );
    return const Row(
      children: [
        line,
        Text('OR', style: TextStyle(color: AppColors.primary, fontSize: 15)),
        lineRight,
      ],
    );
  }
}
