import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie/app/app.dart';
import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/app/routes/app_router.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';

/// Shared helpers for widget tests.
///
/// Every test gets a NEW [AppDependencies], so in-memory state (watch list,
/// history, profile) never leaks from one test to the next.

/// Sets the test screen size (logical pixels).
void setScreenSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Pumps the real app starting on [route].
Future<AppDependencies> pumpApp(
  WidgetTester tester,
  String route, {
  AppDependencies? dependencies,
  Size size = const Size(430, 932),
}) async {
  setScreenSize(tester, size);
  final deps = dependencies ?? AppDependencies();
  await tester.pumpWidget(MoviesApp(dependencies: deps, initialRoute: route));
  await tester.pump(const Duration(milliseconds: 100));
  return deps;
}

/// Pumps the app directly on Movie Details for [movie] (a route that needs
/// an argument, which `initialRoute` can't pass).
Future<void> pumpMovieDetails(
  WidgetTester tester,
  Movie movie, {
  AppDependencies? dependencies,
  Size size = const Size(430, 932),
}) async {
  setScreenSize(tester, size);
  final deps = dependencies ?? AppDependencies();
  final router = AppRouter(deps);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => deps.createProfileCubit()),
        // A signed-in test user, so Details can save bookmarks/history.
        BlocProvider(create: (_) => deps.createLibraryCubit()..load(testUid)),
      ],
      child: MaterialApp(
        routes: router.routes,
        onGenerateInitialRoutes: (_) => [
          MaterialPageRoute(
            settings: RouteSettings(
              name: AppRoutes.movieDetails,
              arguments: movie,
            ),
            builder: router.routes[AppRoutes.movieDetails]!,
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// UID of the user [pumpMovieDetails] signs in to the library.
const String testUid = 'test-user';

/// The app-wide cubits, read from the running widget tree.
LibraryCubit libraryCubitOf(WidgetTester tester) =>
    tester.element(find.byType(Navigator).first).read<LibraryCubit>();

ProfileCubit profileCubitOf(WidgetTester tester) =>
    tester.element(find.byType(Navigator).first).read<ProfileCubit>();

/// Finds a widget whose accessibility label starts with [text]
/// (MovieCard labels look like "The Dark Knight, rating 9.0").
Finder byLabelStart(String text) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(text)}'));
