import 'package:dio/dio.dart';

import 'package:movie/core/network/dio_factory.dart';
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
import 'package:movie/features/profile/data/datasources/profile_local_data_source.dart';
import 'package:movie/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:movie/features/profile/domain/repositories/profile_repository.dart';
import 'package:movie/features/profile/domain/usecases/library_usecases.dart';
import 'package:movie/features/profile/domain/usecases/profile_usecases.dart';
import 'package:movie/features/profile/presentation/cubit/library_cubit.dart';
import 'package:movie/features/profile/presentation/cubit/profile_cubit.dart';

/// Dependency Injection container: the ONE place where concrete classes are
/// chosen and wired together (data source -> repository -> use cases).
///
/// Everything else depends on abstractions. To switch to the YTS API, only
/// the data source argument changes:
/// ```dart
/// AppDependencies(movieDataSource: MovieRemoteDataSource(apiClient))
/// ```
///
/// `late final` = created on first use, then reused (a lazy singleton per
/// container). main.dart creates one container; tests create a fresh one
/// per test so state never leaks between tests.
class AppDependencies {
  AppDependencies({
    MovieDataSource? movieDataSource,
    ProfileLocalDataSource? profileDataSource,
  }) : _movieDataSource = movieDataSource ?? const MovieSampleDataSource(),
       _profileDataSource = profileDataSource ?? InMemoryProfileDataSource();

  /// Production wiring: movies come from the YTS API.
  ///
  /// Dio -> MovieApiService -> MovieRemoteDataSource, created ONCE per
  /// container and shared by every movie feature. [dio] is used as is
  /// (tests pass one with a fake adapter); when omitted,
  /// [DioFactory.create] builds the app's configured instance.
  factory AppDependencies.remote({Dio? dio}) => AppDependencies(
    movieDataSource: MovieRemoteDataSource(
      MovieApiService(dio ?? DioFactory.create()),
    ),
  );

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

  // ---- Profile (profile, watch list, history) ---------------------------
  final ProfileLocalDataSource _profileDataSource;

  late final ProfileRepository profileRepository = ProfileRepositoryImpl(
    _profileDataSource,
  );

  late final getProfile = GetProfileUseCase(profileRepository);
  late final updateProfile = UpdateProfileUseCase(profileRepository);
  late final getLibrary = GetLibraryUseCase(profileRepository);
  late final toggleWatchList = ToggleWatchListUseCase(profileRepository);
  late final addToHistory = AddToHistoryUseCase(profileRepository);
  late final clearLibrary = ClearLibraryUseCase(profileRepository);

  // ---- App-wide cubits (created once, above MaterialApp) ---------------
  ProfileCubit createProfileCubit() =>
      ProfileCubit(getProfile: getProfile, updateProfile: updateProfile)
        ..load();

  LibraryCubit createLibraryCubit() => LibraryCubit(
    getLibrary: getLibrary,
    toggleWatchList: toggleWatchList,
    addToHistory: addToHistory,
    clearLibrary: clearLibrary,
  )..load();
}
