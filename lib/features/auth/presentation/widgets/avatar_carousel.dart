import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/widgets/avatar_circle.dart';

/// Register screen avatar picker: 3 avatars visible, the center one big
/// (158px in Figma) and the side ones smaller (94px).
///
/// How it works: a [PageView] with `viewportFraction` < 1 shows parts of the
/// neighbor pages. We listen to the controller's scroll position and scale
/// each avatar by how far it is from the center.
class AvatarCarousel extends StatefulWidget {
  const AvatarCarousel({
    super.key,
    this.initialIndex = 0,
    required this.onChanged,
  });

  final int initialIndex;
  final ValueChanged<int> onChanged;

  @override
  State<AvatarCarousel> createState() => _AvatarCarouselState();
}

class _AvatarCarouselState extends State<AvatarCarousel> {
  static const double _sideScale = 94 / 158;

  late final PageController _controller = PageController(
    viewportFraction: 0.38,
    initialPage: widget.initialIndex,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final avatars = AppAssets.avatars;
    final size = (MediaQuery.sizeOf(context).width * 158 / 430).clamp(
      110.0,
      180.0,
    );

    return SizedBox(
      height: size,
      child: PageView.builder(
        controller: _controller,
        itemCount: avatars.length,
        onPageChanged: widget.onChanged,
        itemBuilder: (context, index) {
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              // Before the first layout `page` is unknown; use the start page.
              final page =
                  _controller.hasClients && _controller.position.haveDimensions
                  ? _controller.page ?? widget.initialIndex.toDouble()
                  : widget.initialIndex.toDouble();
              final distance = (page - index).abs().clamp(0.0, 1.0);
              final scale = 1 - (1 - _sideScale) * distance;
              return Center(
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: GestureDetector(
              // Tapping a side avatar scrolls it to the center.
              onTap: () => _controller.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              ),
              child: AvatarCircle(imagePath: avatars[index], size: size),
            ),
          );
        },
      ),
    );
  }
}
