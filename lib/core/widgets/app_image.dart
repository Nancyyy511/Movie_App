import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';

/// One widget for every image in the app (network OR local asset).
///
/// It handles:
/// - a loading indicator while a network image downloads,
/// - an error/fallback view if the URL fails (no broken-image icons),
/// - fitting + rounded clipping.
///
/// Rule of thumb: if the path starts with `http`, it's a network image,
/// otherwise it's an asset.
class AppImage extends StatelessWidget {
  const AppImage(
    this.path, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius = BorderRadius.zero,
    this.fallbackIcon = Icons.movie_outlined,
  });

  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final BorderRadius borderRadius;

  /// Icon shown when the image cannot be loaded.
  final IconData fallbackIcon;

  bool get _isNetwork => path.startsWith('http');

  @override
  Widget build(BuildContext context) {
    final Widget image;
    if (path.isEmpty) {
      image = _fallback();
    } else if (_isNetwork) {
      image = Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child; // finished loading
          return _placeholder(
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => _fallback(),
      );
    } else {
      image = Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        errorBuilder: (context, error, stackTrace) => _fallback(),
      );
    }

    return ClipRRect(borderRadius: borderRadius, child: image);
  }

  Widget _placeholder({required Widget child}) {
    return Container(
      width: width,
      height: height,
      color: AppColors.surface,
      alignment: Alignment.center,
      child: child,
    );
  }

  Widget _fallback() {
    return _placeholder(
      child: Icon(fallbackIcon, color: AppColors.hint, size: 32),
    );
  }
}
