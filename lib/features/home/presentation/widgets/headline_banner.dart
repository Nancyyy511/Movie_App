import 'package:flutter/material.dart';

/// Big faded headline like "Available Now" / "Watch Now" on Home.
///
/// In Figma these are exported images; here we recreate them with text and a
/// [ShaderMask] that fades the text from white to transparent.
class HeadlineBanner extends StatelessWidget {
  const HeadlineBanner(this.text, {super.key, this.fontSize = 56});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Color(0x33FFFFFF)],
      ).createShader(bounds),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            letterSpacing: 1,
            color: Colors.white,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
