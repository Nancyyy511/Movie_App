import 'package:flutter_test/flutter_test.dart';
import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/home/presentation/cubit/home_cubit.dart';
import 'package:movie/features/home/presentation/cubit/home_state.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_cubit.dart';
import 'package:movie/features/movie_details/presentation/cubit/movie_details_state.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movie_details_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_similar_movies_usecase.dart';
import 'package:movie/features/movies/domain/usecases/search_movies_usecase.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';

/// A data source that is always offline (to test error states).
class _OfflineDataSource implements MovieDataSource {
  Never _fail() => throw Exception('offline');
  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) async =>
      _fail();
  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) async =>
      _fail();
  @override
  Future<Movie> getMovieDetails(int movieId) async => _fail();
  @override
  Future<List<Movie>> getSimilarMovies(
    int movieId, {
    required int limit,
  }) async => _fail();
  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) async =>
      _fail();
}

void main() {
  const online = MovieRepositoryImpl(MovieSampleDataSource());
  final offline = MovieRepositoryImpl(_OfflineDataSource());

  HomeCubit home(repo) => HomeCubit(
    getMovies: GetMoviesUseCase(repo),
    getMoviesByGenre: GetMoviesByGenreUseCase(repo),
  );

  test('HomeCubit: loading -> loaded with carousel and sections', () async {
    final cubit = home(online);
    expect(cubit.state, isA<HomeLoading>());
    await cubit.load();
    final state = cubit.state as HomeLoaded;
    expect(state.featured.length, GetMoviesUseCase.defaultLimit);
    expect(state.sections.map((s) => s.genre), HomeCubit.sectionGenres);
    await cubit.close();
  });

  test('HomeCubit: offline -> error state', () async {
    final cubit = home(offline);
    await cubit.load();
    expect(cubit.state, isA<HomeError>());
    await cubit.close();
  });

  test('SearchCubit: initial, results, empty, cleared', () async {
    final cubit = SearchCubit(searchMovies: const SearchMoviesUseCase(online));
    expect(cubit.state, isA<SearchInitial>());
    await cubit.search('coco');
    expect((cubit.state as SearchLoaded).results.single.title, 'Coco');
    await cubit.search('zzzz');
    expect(cubit.state, isA<SearchEmpty>());
    await cubit.search('  ');
    expect(cubit.state, isA<SearchInitial>());
    await cubit.close();
  });

  test('SearchCubit: offline -> error', () async {
    final cubit = SearchCubit(searchMovies: SearchMoviesUseCase(offline));
    await cubit.search('dark');
    expect(cubit.state, isA<SearchError>());
    await cubit.close();
  });

  test('BrowseCubit: selecting a genre loads its movies', () async {
    final cubit = BrowseCubit(
      getMoviesByGenre: const GetMoviesByGenreUseCase(online),
    );
    await cubit.selectGenre('Animation');
    expect(cubit.state.selectedGenre, 'Animation');
    expect(cubit.state.status, BrowseStatus.loaded);
    expect(
      cubit.state.movies.every((m) => m.genres.contains('Animation')),
      isTrue,
    );
    await cubit.close();
  });

  test(
    'MovieDetailsCubit: loads similar; offline keeps movie + error',
    () async {
      final movie = MovieSampleDataSource.movies.first;

      final ok = MovieDetailsCubit(
        movie: movie,
        getMovieDetails: const GetMovieDetailsUseCase(online),
        getSimilarMovies: const GetSimilarMoviesUseCase(online),
      );
      await ok.load();
      expect(ok.state.status, MovieDetailsStatus.loaded);
      expect(ok.state.similar, isNotEmpty);
      await ok.close();

      final failing = MovieDetailsCubit(
        movie: movie,
        getMovieDetails: GetMovieDetailsUseCase(offline),
        getSimilarMovies: GetSimilarMoviesUseCase(offline),
      );
      await failing.load();
      expect(failing.state.status, MovieDetailsStatus.failure);
      expect(failing.state.movie, movie); // poster/title still shown
      await failing.close();
    },
  );
}
