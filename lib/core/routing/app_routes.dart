/// Route NAMES only.
///
/// Features import this file to navigate:
/// `Navigator.pushNamed(context, AppRoutes.login);`
///
/// The route TABLE (which screen each name builds) lives in
/// `app/routes/app_router.dart`. Keeping them apart means `core` and the
/// features never import each other in a circle.
///
/// Movie Details expects a `Movie` entity as the route argument:
/// `Navigator.pushNamed(context, AppRoutes.movieDetails, arguments: movie);`
class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgetPassword = '/forget-password';
  static const String mainLayout = '/main';
  static const String movieDetails = '/movie-details';
  static const String updateProfile = '/update-profile';
}
