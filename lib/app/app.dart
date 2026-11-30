import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/app/routes/app_router.dart';
import 'package:movie/app/routes/current_route_observer.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/theme/app_theme.dart';
import 'package:movie/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/auth_state.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';

/// Root widget.
///
/// App-wide cubits are provided ABOVE [MaterialApp] so every route can use
/// them (Auth, Profile and Library are shared by Login, Register, Details
/// and Profile). Feature cubits are provided per route in [AppRouter].
///
/// It also reacts to the session ([_onAuthChanged]):
/// - a session restored at app start -> load that user's profile,
/// - a signed-in user signing out -> clear their data, back to Login.
class MoviesApp extends StatefulWidget {
  const MoviesApp({
    super.key,
    required this.dependencies,
    this.initialRoute = AppRoutes.splash,
  });

  final AppDependencies dependencies;

  /// Lets tests start directly on a given screen.
  final String initialRoute;

  @override
  State<MoviesApp> createState() => _MoviesAppState();
}

class _MoviesAppState extends State<MoviesApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _routeObserver = CurrentRouteObserver();
  late final _router = AppRouter(widget.dependencies);

  void _onAuthChanged(BuildContext context, AuthState state) {
    switch (state) {
      case AuthAuthenticated(:final user, :final restored):
        // Every sign-in (and a restored session) shows THIS user's saved
        // Watch List and History; the previous user's are never kept.
        context.read<LibraryCubit>().load(user.uid);
        // A restored session must load its profile; explicit sign-ins
        // already passed theirs to ProfileCubit.
        if (restored) {
          context.read<ProfileCubit>().restore(
            uid: user.uid,
            email: user.email,
            displayName: user.displayName,
          );
        }
      case AuthUnauthenticated(signedOut: true):
        // Clear ONLY this user's data (YTS movie data is public and stays).
        context.read<ProfileCubit>().clear();
        context.read<LibraryCubit>().clear();
        if (!_routeObserver.isOnPublicRoute) {
          // Login becomes the only route: authenticated screens can't be
          // reached with Back after logout.
          _navigatorKey.currentState?.pushNamedAndRemoveUntil(
            AppRoutes.login,
            (_) => false,
          );
        }
      case AuthInitial() || AuthUnauthenticated(signedOut: false):
        break; // sign-in screens handle their own navigation
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.dependencies;
    final routes = _router.routes;

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => deps.createAuthCubit()),
        BlocProvider(create: (_) => deps.createProfileCubit()),
        BlocProvider(create: (_) => deps.createLibraryCubit()),
      ],
      child: BlocListener<AuthCubit, AuthState>(
        listener: _onAuthChanged,
        child: MaterialApp(
          title: 'Movies',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          navigatorKey: _navigatorKey,
          navigatorObservers: [_routeObserver],
          initialRoute: widget.initialRoute,
          routes: routes,
          // By default a route like '/login' also pushes '/' (Splash) beneath
          // it. We only want the requested screen, so we build just that one.
          onGenerateInitialRoutes: (name) => [
            MaterialPageRoute(
              settings: RouteSettings(name: name),
              builder: routes[name] ?? routes[AppRoutes.splash]!,
            ),
          ],
        ),
      ),
    );
  }
}
