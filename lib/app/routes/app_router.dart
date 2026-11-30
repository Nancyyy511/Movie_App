import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/app/di/app_dependencies.dart';
import 'package:movie/core/routing/app_routes.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/home/presentation/cubit/home_cubit.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_cubit.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';
import 'package:movie/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/login_cubit.dart';
import 'package:movie/features/auth/presentation/cubit/register_cubit.dart';
import 'package:movie/features/auth/presentation/screens/forget_password_screen.dart';
import 'package:movie/features/auth/presentation/screens/login_screen.dart';
import 'package:movie/features/auth/presentation/screens/register_screen.dart';
import 'package:movie/features/main_layout/presentation/screens/main_layout.dart';
import 'package:movie/features/movie_details/presentation/screens/movie_details_screen.dart';
import 'package:movie/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:movie/features/profile/presentation/screens/update_profile_screen.dart';
import 'package:movie/features/splash/presentation/screens/splash_screen.dart';

/// The route table: which screen each [AppRoutes] name builds.
///
/// Routes that need a feature cubit create it here (with dependencies from
/// [AppDependencies]), so screens never build their own dependencies.
class AppRouter {
  const AppRouter(this._dependencies);

  final AppDependencies _dependencies;

  Map<String, WidgetBuilder> get routes => {
    AppRoutes.splash: (_) =>
        SplashScreen(preloader: _dependencies.onboardingPreloader),
    AppRoutes.onboarding: (_) =>
        OnboardingScreen(preloader: _dependencies.onboardingPreloader),
    AppRoutes.login: (_) => BlocProvider(
      create: (_) => LoginCubit(
        login: _dependencies.login,
        googleSignIn: _dependencies.googleSignIn,
      ),
      child: const LoginScreen(),
    ),
    AppRoutes.register: (_) => BlocProvider(
      create: (_) => RegisterCubit(register: _dependencies.register),
      child: const RegisterScreen(),
    ),
    AppRoutes.forgetPassword: (_) => BlocProvider(
      create: (_) =>
          ForgotPasswordCubit(forgotPassword: _dependencies.forgotPassword),
      child: const ForgetPasswordScreen(),
    ),
    AppRoutes.mainLayout: _mainLayout,
    AppRoutes.movieDetails: _movieDetails,
    AppRoutes.updateProfile: (_) => const UpdateProfileScreen(),
  };

  /// The 4-tab screen with the cubits of its tabs. They live as long as
  /// MainLayout, so each tab keeps its data while switching tabs.
  /// (Profile's cubits are app-wide, see MoviesApp.)
  Widget _mainLayout(BuildContext context) {
    final deps = _dependencies;
    return MultiBlocProvider(
      providers: [
        // Page sizes = what each request ASKS for, so a shorter page ends
        // its feed (no extra empty-page request).
        BlocProvider(
          create: (_) => HomeCubit(
            getMovies: deps.getMovies,
            getMoviesByGenre: deps.getMoviesByGenre,
            featuredPageSize: GetMoviesUseCase.defaultLimit,
            sectionPageSize: MovieDataSource.pageSize,
          )..load(),
        ),
        BlocProvider(
          create: (_) => SearchCubit(
            searchMovies: deps.searchMovies,
            pageSize: MovieDataSource.pageSize,
          ),
        ),
        BlocProvider(
          create: (_) => BrowseCubit(
            getMoviesByGenre: deps.getMoviesByGenre,
            pageSize: MovieDataSource.pageSize,
          )..load(),
        ),
      ],
      child: const MainLayout(),
    );
  }

  /// Details needs the Movie passed as the route argument.
  Widget _movieDetails(BuildContext context) {
    final movie = ModalRoute.of(context)?.settings.arguments;
    if (movie is! Movie) {
      return const Scaffold(body: ErrorView(message: 'Movie not found.'));
    }
    return BlocProvider(
      create: (_) => MovieDetailsCubit(
        movie: movie,
        getMovieDetails: _dependencies.getMovieDetails,
        getSimilarMovies: _dependencies.getSimilarMovies,
      )..load(),
      child: const MovieDetailsScreen(),
    );
  }
}
