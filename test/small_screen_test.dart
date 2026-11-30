import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';

import 'helpers/fake_firebase.dart';
import 'helpers/test_app.dart';

/// Renders every screen on a small phone (320 x 568, e.g. iPhone SE 1st gen)
/// and the Figma size. Any "RenderFlex overflowed" error fails the test.
void main() {
  const sizes = {
    'small 320x568': Size(320, 568),
    'large 430x932': Size(430, 932),
  };

  for (final entry in sizes.entries) {
    group(entry.key, () {
      Future<void> pumpRoute(WidgetTester tester, String route) async {
        // Signed in, so the profile screens have a profile to show.
        await pumpApp(
          tester,
          route,
          size: entry.value,
          dependencies: SignedInSession().dependencies,
        );
        await tester.pumpAndSettle();
      }

      for (final route in [
        AppRoutes.onboarding,
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.forgetPassword,
        AppRoutes.updateProfile,
      ]) {
        testWidgets('$route has no overflow', (tester) async {
          await pumpRoute(tester, route);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('splash has no overflow', (tester) async {
        await pumpRoute(tester, AppRoutes.splash);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 3)); // let the timer finish
        await tester.pumpAndSettle();
      });

      testWidgets('all onboarding pages have no overflow', (tester) async {
        await pumpRoute(tester, AppRoutes.onboarding);
        await tester.tap(find.text('Explore Now'));
        await tester.pumpAndSettle();
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Finish'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('all 4 tabs have no overflow', (tester) async {
        await pumpRoute(tester, AppRoutes.mainLayout);
        for (final tab in ['Search', 'Browse', 'Profile', 'Home']) {
          await tester.tap(find.byTooltip(tab));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: tab);
        }
      });

      testWidgets('movie details has no overflow (scrolled to end)', (
        tester,
      ) async {
        // Long title on purpose.
        await pumpMovieDetails(
          tester,
          MovieSampleDataSource.movies[16],
          size: entry.value,
        );
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -5000),
        );
        await tester.pumpAndSettle();
        expect(find.text('Genres'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
