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
  Future<List<Movie>> getMovies({required int limit, int page = 1}) =>
      throw Exception('network down');
  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) =>
      throw Exception('network down');
  @override
  Future<Movie> getMovieDetails(int movieId) => throw Exception('network down');
  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit}) =>
      throw Exception('network down');
  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) =>
      throw Exception('network down');
}

/// Records the arguments each list call receives (pass-through checks).
class _RecordingDataSource implements MovieDataSource {
  final calls = <String>[];

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) async {
    calls.add('getMovies(limit: $limit, page: $page)');
    return const [];
  }

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) async {
    calls.add('searchMovies($query, page: $page)');
    return const [];
  }

  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) async {
    calls.add('getMoviesByGenre($genre, page: $page)');
    return const [];
  }

  @override
  Future<Movie> getMovieDetails(int movieId) => throw UnimplementedError();

  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit}) =>
      throw UnimplementedError();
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

  group('pagination: MovieSampleDataSource slices pages like the API', () {
    const source = MovieSampleDataSource();
    final all = MovieSampleDataSource.movies;
    List<int> ids(List<Movie> movies) => [for (final m in movies) m.id];

    test('getMovies: page 1, 2, 3 are consecutive slices of [limit]', () async {
      expect(all.length, greaterThan(16), reason: 'needs 3 pages of 8');

      final page1 = await source.getMovies(limit: 8);
      final page2 = await source.getMovies(limit: 8, page: 2);
      final page3 = await source.getMovies(limit: 8, page: 3);

      expect(ids(page1), ids(all.sublist(0, 8)));
      expect(ids(page2), ids(all.sublist(8, 16)));
      expect(ids(page3), ids(all.skip(16).take(8).toList()));
    });

    test('getMovies: page 1 is the default', () async {
      expect(
        ids(await source.getMovies(limit: 5)),
        ids(await source.getMovies(limit: 5, page: 1)),
      );
    });

    test('getMovies: pages never repeat the same movies', () async {
      final seen = <int>{};
      for (var page = 1; page <= 4; page++) {
        for (final m in await source.getMovies(limit: 7, page: page)) {
          expect(seen.add(m.id), isTrue, reason: 'id ${m.id} on page $page');
        }
      }
      expect(seen.length, all.length, reason: 'every movie exactly once');
    });

    test('getMovies: last page can be partial; after the end -> []', () async {
      final lastPage = (all.length / 10).ceil(); // 23 movies -> page 3
      expect(
        await source.getMovies(limit: 10, page: lastPage),
        hasLength(all.length - (lastPage - 1) * 10),
      );
      expect(await source.getMovies(limit: 10, page: lastPage + 1), isEmpty);
      expect(await source.getMovies(limit: 8, page: 99), isEmpty);
    });

    test('searchMovies: pages of MovieDataSource.pageSize', () async {
      // " " trims to "" which matches every title (23): 20 + 3.
      expect(all.length, greaterThan(MovieDataSource.pageSize));
      final page1 = await source.searchMovies(' ');
      final page2 = await source.searchMovies(' ', page: 2);
      final page3 = await source.searchMovies(' ', page: 3);

      expect(page1, hasLength(MovieDataSource.pageSize));
      expect(ids(page1), ids(all.sublist(0, 20)));
      expect(ids(page2), ids(all.skip(20).toList()));
      expect(page3, isEmpty);
    });

    test('searchMovies: a small result set is all on page 1', () async {
      final page1 = await source.searchMovies('dark');
      expect(page1.map((m) => m.title), contains('The Dark Knight'));
      expect(await source.searchMovies('dark', page: 2), isEmpty);
    });

    test(
      'getMoviesByGenre: page 1 = all matches (< pageSize), page 2 = []',
      () async {
        final action = all.where((m) => m.genres.contains('Action')).toList();
        expect(action.length, lessThan(MovieDataSource.pageSize));

        expect(ids(await source.getMoviesByGenre('Action')), ids(action));
        expect(await source.getMoviesByGenre('Action', page: 2), isEmpty);
      },
    );

    test('page < 1 is rejected', () {
      expect(() => source.getMovies(limit: 8, page: 0), throwsArgumentError);
      expect(() => source.searchMovies('a', page: 0), throwsArgumentError);
      expect(
        () => source.getMoviesByGenre('Action', page: -1),
        throwsArgumentError,
      );
    });
  });

  group('pagination: repository and use cases pass page through', () {
    late _RecordingDataSource source;
    late MovieRepositoryImpl repo;

    setUp(() {
      source = _RecordingDataSource();
      repo = MovieRepositoryImpl(source);
    });

    test('defaults to page 1', () async {
      await GetMoviesUseCase(repo)();
      await SearchMoviesUseCase(repo)('matrix');
      await GetMoviesByGenreUseCase(repo)('Action');

      expect(source.calls, [
        'getMovies(limit: ${GetMoviesUseCase.defaultLimit}, page: 1)',
        'searchMovies(matrix, page: 1)',
        'getMoviesByGenre(Action, page: 1)',
      ]);
    });

    test('passes page (and limit) unchanged', () async {
      await GetMoviesUseCase(repo)(limit: 8, page: 3);
      await SearchMoviesUseCase(repo)('  matrix  ', page: 2);
      await GetMoviesByGenreUseCase(repo)('Sci-Fi', page: 4);

      expect(source.calls, [
        'getMovies(limit: 8, page: 3)',
        'searchMovies(matrix, page: 2)', // trimmed by the use case
        'getMoviesByGenre(Sci-Fi, page: 4)',
      ]);
    });

    test('blank search: no repository call, on any page', () async {
      expect(await SearchMoviesUseCase(repo)('   ', page: 2), isEmpty);
      expect(source.calls, isEmpty);
    });

    test('errors on a later page still become a Failure', () async {
      final broken = MovieRepositoryImpl(_BrokenDataSource());
      await expectLater(
        broken.getMovies(limit: 8, page: 2),
        throwsA(isA<Failure>()),
      );
      await expectLater(
        broken.searchMovies('x', page: 2),
        throwsA(isA<Failure>()),
      );
      await expectLater(
        broken.getMoviesByGenre('Action', page: 2),
        throwsA(isA<Failure>()),
      );
    });
  });
}
