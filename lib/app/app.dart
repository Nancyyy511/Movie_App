import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/app/routes/app_router.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/theme/app_theme.dart';

/// Root widget.
///
/// App-wide cubits are provided ABOVE [MaterialApp] so every route can use
/// them (Profile + Library are shared by Register, Details and Profile).
/// Feature cubits are provided per route in [AppRouter].
class MoviesApp extends StatelessWidget {
  const MoviesApp({
    super.key,
    required this.dependencies,
    this.initialRoute = AppRoutes.splash,
  });

  final AppDependencies dependencies;

  /// Lets tests start directly on a given screen.
  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    final router = AppRouter(dependencies);

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => dependencies.createProfileCubit()),
        BlocProvider(create: (_) => dependencies.createLibraryCubit()),
      ],
      child: MaterialApp(
        title: 'Movies',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        initialRoute: initialRoute,
        routes: router.routes,
        // By default a route like '/login' also pushes '/' (Splash) beneath
        // it. We only want the requested screen, so we build just that one.
        onGenerateInitialRoutes: (name) => [
          MaterialPageRoute(
            settings: RouteSettings(name: name),
            builder: router.routes[name] ?? router.routes[AppRoutes.splash]!,
          ),
        ],
      ),
    );
  }
}
