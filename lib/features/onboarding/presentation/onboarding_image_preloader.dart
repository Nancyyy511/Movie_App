import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:movie/features/onboarding/presentation/onboarding_data.dart';

/// Prepares the onboarding images before Onboarding is shown, so it never
/// opens with half-loaded posters and loading spinners.
abstract class OnboardingPreloader {
  /// Loads the onboarding images into Flutter's image cache. Always
  /// completes: failures and the time limit end it, never an endless wait.
  Future<OnboardingPreloadResult> preload(BuildContext context);

  /// Removes the onboarding images from the image cache once Onboarding is
  /// closed (it is not shown again in this run), freeing their memory.
  void release();
}

/// What happened during a preload (for logs and tests).
class OnboardingPreloadResult {
  const OnboardingPreloadResult({
    required this.total,
    required this.failed,
    required this.timedOut,
  });

  final int total;
  final int failed;

  /// True if the time limit ended the wait; images still downloading keep
  /// loading in the background and appear when ready.
  final bool timedOut;
}

/// Production implementation for the onboarding NETWORK images (TMDB).
///
/// `precacheImage(NetworkImage(url))` stores each image under the same cache
/// key that `Image.network(url)` (used by `AppImage`) looks up, so
/// Onboarding then draws them immediately from memory.
class OnboardingImagePreloader implements OnboardingPreloader {
  OnboardingImagePreloader({
    List<String>? urls,
    this.timeout = defaultTimeout,
    ImageProvider Function(String url)? imageFor,
  }) : urls = urls ?? OnboardingData.imageUrls,
       _imageFor = imageFor ?? NetworkImage.new;

  /// Longest time Splash waits for the images (slow network). Offline,
  /// requests fail fast, so this limit is rarely reached.
  static const Duration defaultTimeout = Duration(seconds: 8);

  final List<String> urls;
  final Duration timeout;
  final ImageProvider Function(String url) _imageFor;

  @override
  Future<OnboardingPreloadResult> preload(BuildContext context) async {
    var failed = 0;
    // All downloads run in parallel. onError makes a failed image complete
    // normally instead of throwing (AppImage shows its fallback for it).
    final loads = [
      for (final url in urls)
        precacheImage(_imageFor(url), context, onError: (_, _) => failed++),
    ];
    var timedOut = false;
    await Future.wait(loads).timeout(
      timeout,
      onTimeout: () {
        timedOut = true;
        return const [];
      },
    );
    return OnboardingPreloadResult(
      total: urls.length,
      failed: failed,
      timedOut: timedOut,
    );
  }

  @override
  void release() {
    for (final url in urls) {
      _imageFor(url).evict();
    }
  }
}
