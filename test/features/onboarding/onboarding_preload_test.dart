import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/app_image.dart';
import 'package:movie/features/onboarding/presentation/onboarding_data.dart';
import 'package:movie/features/onboarding/presentation/onboarding_image_preloader.dart';
import 'package:movie/features/splash/presentation/screens/splash_screen.dart';

import '../../helpers/fake_firebase.dart';
import '../../helpers/test_app.dart';

/// Preloader controlled by the test: preload() ends when [finish] is called.
class FakePreloader implements OnboardingPreloader {
  final _done = Completer<OnboardingPreloadResult>();
  int preloadCalls = 0;
  int releaseCalls = 0;

  void finish() => _done.complete(
    const OnboardingPreloadResult(total: 1, failed: 0, timedOut: false),
  );

  @override
  Future<OnboardingPreloadResult> preload(BuildContext context) {
    preloadCalls++;
    return _done.future;
  }

  @override
  void release() => releaseCalls++;
}

/// Image whose loading never ends (a stalled download).
class _StalledImage extends ImageProvider<_StalledImage> {
  const _StalledImage(this.url);
  final String url;

  @override
  Future<_StalledImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_StalledImage key, ImageDecoderCallback d) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);

  @override
  bool operator ==(Object other) => other is _StalledImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// Image that fails at once (offline / HTTP error).
class _FailingImage extends ImageProvider<_FailingImage> {
  const _FailingImage(this.url);
  final String url;

  @override
  Future<_FailingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_FailingImage key, ImageDecoderCallback d) =>
      OneFrameImageStreamCompleter(
        Future<ImageInfo>.error(StateError('offline')),
      );

  @override
  bool operator ==(Object other) => other is _FailingImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// Image that loads successfully (a 1x1 picture).
class _OkImage extends ImageProvider<_OkImage> {
  const _OkImage(this.url, this.image);
  final String url;
  final ui.Image image;

  @override
  Future<_OkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_OkImage key, ImageDecoderCallback d) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: image.clone())),
      );

  @override
  bool operator ==(Object other) => other is _OkImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

const _splashCaption = 'Supervised by Mohamed Nabil';

void main() {
  group('OnboardingData.imageUrls', () {
    test('exactly the collage posters + the 5 page images', () {
      final urls = OnboardingData.imageUrls;
      expect(urls.length, OnboardingData.collagePosters.length + 5);
      expect(urls.toSet().length, urls.length); // no duplicates
      expect(urls.every((u) => u.startsWith('https://image.tmdb.org/')), true);
    });
  });

  group('Splash waits for the onboarding images', () {
    testWidgets('stays while preloading, then opens Onboarding', (
      tester,
    ) async {
      final preloader = FakePreloader();
      await pumpApp(
        tester,
        AppRoutes.splash,
        dependencies: AppDependencies(onboardingPreloader: preloader),
      );
      expect(preloader.preloadCalls, 1);

      // Well past the 2 s minimum: still on Splash (images not ready).
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text(_splashCaption), findsOneWidget);
      expect(find.text('Explore Now'), findsNothing);

      preloader.finish();
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.text('Explore Now'), findsOneWidget);
    });

    testWidgets('fast preload still keeps the 2 s branding time', (
      tester,
    ) async {
      final preloader = FakePreloader()..finish();
      await pumpApp(
        tester,
        AppRoutes.splash,
        dependencies: AppDependencies(onboardingPreloader: preloader),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(_splashCaption), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Explore Now'), findsOneWidget);
    });

    testWidgets('signed-in user: nothing preloaded, goes to Home', (
      tester,
    ) async {
      final session = SignedInSession();
      final preloader = FakePreloader();
      await pumpApp(
        tester,
        AppRoutes.splash,
        dependencies: AppDependencies(
          authDataSource: session.auth,
          profileRemoteDataSource: session.profiles,
          onboardingPreloader: preloader,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(preloader.preloadCalls, 0);
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.text('Explore Now'), findsNothing);
      expect(find.byTooltip('Profile'), findsOneWidget); // MainLayout
    });

    testWidgets('stalled downloads: time limit ends the wait (no hang)', (
      tester,
    ) async {
      final preloader = OnboardingImagePreloader(
        urls: const ['a', 'b'],
        timeout: const Duration(seconds: 4),
        imageFor: _StalledImage.new,
      );
      await pumpApp(
        tester,
        AppRoutes.splash,
        dependencies: AppDependencies(onboardingPreloader: preloader),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(find.text(_splashCaption), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Explore Now'), findsOneWidget);
    });

    testWidgets('offline (all images fail): opens Onboarding after 2 s', (
      tester,
    ) async {
      final preloader = OnboardingImagePreloader(
        urls: const ['a', 'b', 'c'],
        imageFor: _FailingImage.new,
      );
      await pumpApp(
        tester,
        AppRoutes.splash,
        dependencies: AppDependencies(onboardingPreloader: preloader),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Explore Now'), findsOneWidget);
      expect(tester.takeException(), isNull); // failures handled, no crash
    });
  });

  group('OnboardingImagePreloader', () {
    Future<BuildContext> contextOf(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      return tester.element(find.byType(SizedBox));
    }

    testWidgets('counts failures and completes', (tester) async {
      final context = await contextOf(tester);
      final result = await OnboardingImagePreloader(
        urls: const ['a', 'b'],
        imageFor: _FailingImage.new,
      ).preload(context);
      expect(result.total, 2);
      expect(result.failed, 2);
      expect(result.timedOut, isFalse);
    });

    testWidgets('caches the images; release() removes them', (tester) async {
      final picture = await tester.runAsync(() => createTestImage());
      final context = await contextOf(tester);
      final preloader = OnboardingImagePreloader(
        urls: const ['a', 'b'],
        imageFor: (url) => _OkImage(url, picture!),
      );
      final result = await preloader.preload(context);
      expect(result.failed, 0);
      final cache = PaintingBinding.instance.imageCache;
      expect(cache.containsKey(_OkImage('a', picture!)), isTrue);
      expect(cache.containsKey(_OkImage('b', picture)), isTrue);

      preloader.release();
      expect(cache.containsKey(_OkImage('a', picture)), isFalse);
      expect(cache.containsKey(_OkImage('b', picture)), isFalse);
    });

    testWidgets('reports a timeout', (tester) async {
      final context = await contextOf(tester);
      OnboardingPreloadResult? result;
      unawaited(
        OnboardingImagePreloader(
          urls: const ['a'],
          timeout: const Duration(seconds: 1),
          imageFor: _StalledImage.new,
        ).preload(context).then((r) => result = r),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(result?.timedOut, isTrue);
    });
  });

  group('Onboarding shows no loading spinner', () {
    testWidgets('while its images are still loading', (tester) async {
      bool noSpinnerImages() => tester
          .widgetList<AppImage>(find.byType(AppImage))
          .every((image) => !image.showLoadingIndicator);

      await pumpApp(tester, AppRoutes.onboarding);
      expect(find.byType(AppImage), findsWidgets); // collage
      expect(noSpinnerImages(), isTrue);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('Explore Now'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AppImage), findsWidgets); // page poster
      expect(noSpinnerImages(), isTrue);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('AppImage: spinner only when showLoadingIndicator is true', (
      tester,
    ) async {
      Future<void> show(bool spinner) => tester.pumpWidget(
        MaterialApp(
          home: AppImage(
            'https://example.com/slow-$spinner.jpg',
            width: 100,
            height: 100,
            showLoadingIndicator: spinner,
          ),
        ),
      );
      // What AppImage draws while bytes are arriving (download in progress).
      Future<int> spinnersWhileDownloading(bool spinner) async {
        await show(spinner);
        final image = tester.widget<Image>(find.byType(Image));
        final context = tester.element(find.byType(Image));
        await tester.pumpWidget(
          MaterialApp(
            home: image.loadingBuilder!(
              context,
              const SizedBox(),
              const ImageChunkEvent(
                cumulativeBytesLoaded: 10,
                expectedTotalBytes: 100,
              ),
            ),
          ),
        );
        return find.byType(CircularProgressIndicator).evaluate().length;
      }

      expect(await spinnersWhileDownloading(false), 0); // onboarding
      expect(await spinnersWhileDownloading(true), 1); // rest of the app
    });

    testWidgets('closing Onboarding releases the preloaded images', (
      tester,
    ) async {
      final preloader = FakePreloader();
      await pumpApp(
        tester,
        AppRoutes.onboarding,
        dependencies: AppDependencies(onboardingPreloader: preloader),
      );
      await tester.tap(find.text('Explore Now'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      expect(preloader.releaseCalls, 0);
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(find.text('Forget Password ?'), findsOneWidget); // Login
      expect(preloader.releaseCalls, 1);
    });
  });
}
