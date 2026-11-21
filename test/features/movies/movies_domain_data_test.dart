import 'package:flutter_test/flutter_test.dart';
import 'package:movie/core/error/failure.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/datasources/movie_sample_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movie_details_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_usecase.dart';
import 'package:movie/features/movies/domain/usecases/get_similar_movies_usecase.dart';
import 'package:movie/features/movies/domain/usecases/search_movies_usecase.dart';

/// A data source that always fails, to check the repository's error mapping.
class _BrokenDataSource implements MovieDataSource {
  @override
  Future<List<Movie>> getMovies({required int limit}) =>
      throw Exception('network down');
  @override
  Future<List<Movie>> searchMovies(String query) =>
      throw Exception('network down');
  @override
  Future<Movie> getMovieDetails(int movieId) => throw Exception('network down');
  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit}) =>
      throw Exception('network down');
  @override
  Future<List<Movie>> getMoviesByGenre(String genre) =>
      throw Exception('network down');
}

void main() {
  const repository = MovieRepositoryImpl(MovieSampleDataSource());
  final first = MovieSampleDataSource.movies.first;

  test('GetMoviesUseCase returns the carousel limit', () async {
    final movies = await const GetMoviesUseCase(repository)();
    expect(movies.length, GetMoviesUseCase.defaultLimit);
  });

  test('SearchMoviesUseCase: blank query returns nothing', () async {
    expect(await const SearchMoviesUseCase(repository)('   '), isEmpty);
  });

  test('SearchMoviesUseCase: case-insensitive title match', () async {
    final results = await const SearchMoviesUseCase(repository)('DARK');
    expect(results.map((m) => m.title), contains('The Dark Knight'));
  });

  test('GetMovieDetailsUseCase finds by id', () async {
    final movie = await const GetMovieDetailsUseCase(repository)(first.id);
    expect(movie, first);
  });

  test('GetSimilarMoviesUseCase excludes the movie itself', () async {
    final similar = await const GetSimilarMoviesUseCase(repository)(first.id);
    expect(similar, isNotEmpty);
    expect(similar.length, lessThanOrEqualTo(4));
    expect(similar, isNot(contains(first)));
    for (final m in similar) {
      expect(m.genres.any(first.genres.contains), isTrue);
    }
  });

  test('GetMoviesByGenreUseCase filters by genre', () async {
    final movies = await const GetMoviesByGenreUseCase(repository)('Animation');
    expect(movies, isNotEmpty);
    expect(movies.every((m) => m.genres.contains('Animation')), isTrue);
  });

  test('Repository turns data-source errors into a Failure', () async {
    final broken = MovieRepositoryImpl(_BrokenDataSource());
    await expectLater(broken.getMovies(), throwsA(isA<Failure>()));
    await expectLater(broken.getMovieDetails(1), throwsA(isA<Failure>()));
  });

  test('Unknown movie id becomes a Failure', () async {
    await expectLater(repository.getMovieDetails(-1), throwsA(isA<Failure>()));
  });
}
