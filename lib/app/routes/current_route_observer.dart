import 'package:flutter/widgets.dart';

import 'package:movie/core/routing/app_routes.dart';

/// Remembers the name of the route on top of the navigator.
///
/// Used on sign-out: a user inside the app (Home, Details, Profile...) is
/// sent back to Login, but a user who is already on a public screen (for
/// example Register, when a failed registration is rolled back) stays where
/// they are.
class CurrentRouteObserver extends NavigatorObserver {
  String? _current;

  String? get currentRoute => _current;

  /// Screens that can be used without being signed in.
  static const Set<String> publicRoutes = {
    AppRoutes.splash,
    AppRoutes.onboarding,
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgetPassword,
  };

  bool get isOnPublicRoute => publicRoutes.contains(_current);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _track(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _track(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _track(previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name == _current) _track(previousRoute);
  }

  void _track(Route<dynamic>? route) {
    // Dialogs and bottom sheets have no name: keep the screen below them.
    final name = route?.settings.name;
    if (route is PageRoute && name != null) _current = name;
  }
}
