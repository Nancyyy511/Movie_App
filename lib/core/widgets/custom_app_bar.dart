import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/constants/app_dimens.dart';

/// App bar used by Register, Forget Password and Update Profile:
/// gold back arrow + gold centered title, 64px high, no shadow.
///
/// It implements [PreferredSizeWidget] so it can be passed to
/// `Scaffold(appBar: ...)`, which needs to know the bar's height.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppBar({super.key, required this.title, this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(AppDimens.appBarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: AppDimens.appBarHeight,
      title: Text(title),
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back, color: AppColors.primary),
        onPressed: onBack ?? () => Navigator.maybePop(context),
      ),
    );
  }
}
