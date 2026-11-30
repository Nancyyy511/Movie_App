import 'package:dio/dio.dart';

import 'package:movie/core/network/dio_factory.dart';
import 'package:movie/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:movie/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:movie/features/auth/domain/repositories/auth_repository.dart';
import 'package:movie/features/auth/domain/usecases/auth_usecases.dart';
import 'package:movie/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:movie/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:movie/features/movies/data/datasources/movie_api_service.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/datasources/movie_remote_data_source.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/repositories/movie_repository.dart';
import 'package:movie/features/movies/domain/usecases/get_movie_details_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_similar_movies_usecase.dart';
import 'package:movie/features/movies/domain/usecases/search_movies_usecase.dart';
import 'package:movie/features/onboarding/presentation/onboarding_image_preloader.dart';
import 'package:movie/features/profile/data/datasources/library_data_source.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';

/// Dependency Injection container: the ONE place where concrete classes are
/// chosen and wired together (data source -> repository -> use cases).
///
/// Everything else depends on abstractions. The configurations differ only
/// in their data sources:
/// - [AppDependencies.remote]: the YTS API, plus Firebase Auth + Firestore
///   when `firebase: true` (main.dart, on Android/iOS),
/// - [AppDependencies.new]: local [MovieSampleDataSource] and "unavailable"
///   auth/profile sources by default (used by tests, which pass fakes when
///   they need a signed-in user, so they never touch the network).
///
/// `late final` = created on first use, then reused (a lazy singleton per
/// container). main.dart creates one container; tests create a fresh one
/// per test so state never leaks between tests.
class AppDependencies {
  AppDependencies({
    MovieDataSource? movieDataSource,
    LibraryDataSource? libraryDataSource,
    ProfileRemoteDataSource? profileRemoteDataSource,
    AuthRemoteDataSource? authDataSource,
    this.onboardingPreloader,
  }) : _movieDataSource = movieDataSource ?? const MovieSampleDataSource(),
       _libraryDataSource = libraryDataSource ?? InMemoryLibraryDataSource(),
       _profileRemoteDataSource =
           profileRemoteDataSource ??
           const UnavailableProfileRemoteDataSource(),
       _authDataSource =
           authDataSource ?? const UnavailableAuthRemoteDataSource();

  /// Production wiring: movies come from the YTS API.
  ///
  /// Dio -> MovieApiService -> MovieRemoteDataSource, created ONCE per
  /// container and shared by every movie feature. [dio] is used as is
  /// (tests pass one with a fake adapter); when omitted,
  /// [DioFactory.create] builds the app's configured instance.
  ///
  /// [firebase]: use Firebase Auth + Cloud Firestore. Only pass true where
  /// `Firebase.initializeApp` ran (Android/iOS, see main.dart); elsewhere
  /// sign-in reports "not available" instead of crashing.
  factory AppDependencies.remote({Dio? dio, bool firebase = false}) =>
      AppDependencies(
        movieDataSource: MovieRemoteDataSource(
          MovieApiService(dio ?? DioFactory.create()),
        ),
        authDataSource: firebase ? FirebaseAuthRemoteDataSource() : null,
        profileRemoteDataSource: firebase
            ? FirestoreProfileRemoteDataSource()
            : null,
        libraryDataSource: firebase ? FirestoreLibraryDataSource() : null,
        onboardingPreloader: OnboardingImagePreloader(),
      );

  // ---- Onboarding -------------------------------------------------------
  /// Downloads the onboarding images while Splash is shown. Null (the
  /// default, used by tests) = nothing to prepare, no network.
  final OnboardingPreloader? onboardingPreloader;

  // ---- Movies -----------------------------------------------------------
  final MovieDataSource _movieDataSource;

  late final MovieRepository movieRepository = MovieRepositoryImpl(
    _movieDataSource,
  );

  late final getMovies = GetMoviesUseCase(movieRepository);
  late final searchMovies = SearchMoviesUseCase(movieRepository);
  late final getMovieDetails = GetMovieDetailsUseCase(movieRepository);
  late final getSimilarMovies = GetSimilarMoviesUseCase(movieRepository);
  late final getMoviesByGenre = GetMoviesByGenreUseCase(movieRepository);

  // ---- Profile, Watch List, History (Firestore, per UID) ----------------
  final LibraryDataSource _libraryDataSource;
  final ProfileRemoteDataSource _profileRemoteDataSource;

  late final ProfileRepository profileRepository = ProfileRepositoryImpl(
    _profileRemoteDataSource,
    _libraryDataSource,
  );

  late final getProfile = GetProfileUseCase(profileRepository);
  late final createProfile = CreateProfileUseCase(profileRepository);
  late final ensureProfile = EnsureProfileUseCase(profileRepository);
  late final updateProfile = UpdateProfileUseCase(profileRepository);
  late final getLibrary = GetLibraryUseCase(profileRepository);
  late final toggleWatchList = ToggleWatchListUseCase(profileRepository);
  late final addToHistory = AddToHistoryUseCase(profileRepository);

  // ---- Auth (Firebase Auth + Google Sign-In) ----------------------------
  final AuthRemoteDataSource _authDataSource;

  late final AuthRepository authRepository = AuthRepositoryImpl(
    _authDataSource,
  );

  late final register = RegisterUseCase(authRepository, createProfile);
  late final login = LoginUseCase(authRepository, ensureProfile);
  late final googleSignIn = GoogleSignInUseCase(authRepository, ensureProfile);
  late final forgotPassword = ForgotPasswordUseCase(authRepository);
  late final logout = LogoutUseCase(authRepository);
  late final getCurrentUser = GetCurrentUserUseCase(authRepository);
  late final watchAuthState = WatchAuthStateUseCase(authRepository);

  // ---- App-wide cubits (created once, above MaterialApp) ---------------
  AuthCubit createAuthCubit() =>
      AuthCubit(watchAuthState: watchAuthState, logout: logout);

  /// Both start empty: the profile is set by a sign-in or restored for a
  /// saved session, and the lists are loaded for whoever signs in (see
  /// MoviesApp).
  ProfileCubit createProfileCubit() =>
      ProfileCubit(ensureProfile: ensureProfile, updateProfile: updateProfile);

  LibraryCubit createLibraryCubit() => LibraryCubit(
    getLibrary: getLibrary,
    toggleWatchList: toggleWatchList,
    addToHistory: addToHistory,
  );
}
