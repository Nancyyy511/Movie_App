import 'package:flutter/material.dart';

import 'package:movie/core/constants/app_colors.dart';
import 'package:movie/core/theme/app_text_styles.dart';

/// The end of a paginated list while the next page is involved:
/// - [isLoading]: a small spinner,
/// - [hasError]: "Couldn't load more movies" + Retry ([onRetry] requests
///   the SAME failed page),
/// - otherwise: nothing (zero size).
///
/// The movies already loaded stay visible above / before it.
///
/// [direction]: [Axis.vertical] = a full-width row under a grid (or under
/// the Home carousel); [Axis.horizontal] = a narrow tile at the end of a
/// horizontal row.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.isLoading,
    required this.hasError,
    required this.onRetry,
    this.direction = Axis.vertical,
  });

  static const String errorText = "Couldn't load more movies";
  static const String retryText = 'Retry';

  final bool isLoading;
  final bool hasError;
  final VoidCallback onRetry;
  final Axis direction;

  bool get isVisible => isLoading || hasError;

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return const SizedBox.shrink();

    final Widget content;
    if (hasError) {
      final message = Text(
        errorText,
        textAlign: TextAlign.center,
        style: AppTextStyles.small.copyWith(color: Colors.white70),
      );
      final retry = TextButton(
        onPressed: onRetry,
        child: const Text(retryText),
      );
      content = direction == Axis.vertical
          ? Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [message, retry],
            )
          // A tile as big as one poster: on small screens it is short, so
          // the content scales DOWN to fit instead of overflowing.
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 110, // the smallest poster width: wraps the text
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.primary),
                    const SizedBox(height: 4),
                    message,
                    retry,
                  ],
                ),
              ),
            );
    } else {
      content = const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      );
    }

    return Padding(
      padding: direction == Axis.vertical
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
          : const EdgeInsets.all(8),
      child: Center(child: content),
    );
  }
}
