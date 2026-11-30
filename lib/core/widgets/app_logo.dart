import 'package:flutter/material.dart';
import 'package:movie/core/constants/app_assets.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Movies logo',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
      ),
    );
  }
}
