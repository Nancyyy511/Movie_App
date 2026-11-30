import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/browse/presentation/cubit/browse_cubit.dart';
import 'package:movie/features/browse/presentation/cubit/browse_state.dart';
import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/data/repositories/movie_repository_impl.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/usecases/get_movies_by_genre_usecase.dart';

/// One getMoviesByGenre call that the TEST decides when (and how) to answer.
class _Request {
  _Request(this.genre, this.page);

  final String genre;
  final int page;
  final _completer = Completer<List<Movie>>();

  void answer(List<int> ids) => _completer.complete(_movies(ids));
  void fail() => _completer.completeError(Exception('network down'));

  @override
  String toString() => '$genre/$page';
}

/// A fake data source: no network, every request stays open until the test
/// answers it. That makes "slow" and out-of-order answers easy to test.
class _ControlledDataSource implements MovieDataSource {
  final requests = <_Request>[];

  _Request get last => requests.last;

  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) {
    final request = _Request(genre, page);
    requests.add(request);
    return request._completer.future;
  }

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<Movie> getMovieDetails(int movieId) => throw UnimplementedError();
  @override
  Future<List<Movie>> getSimilarMovies(int movieId, {required int limit}) =>
      throw UnimplementedError();
}

Movie _movie(int id) => Movie(
  id: id,
  title: 'Movie $id',
  year: 2020,
  posterUrl: '',
  rating: 7,
  runtimeMinutes: 100,
  likes: 0,
  genres: const ['Action'],
  summary: '',
);

List<Movie> _movies(List<int> ids) => [for (final id in ids) _movie(id)];

void main() {
  late _ControlledDataSource source;
  late BrowseCubit cubit;

  setUp(() {
    source = _ControlledDataSource();
    // Real use case + repository: a failing request becomes a Failure.
    cubit = BrowseCubit(
      getMoviesByGenre: GetMoviesByGenreUseCase(MovieRepositoryImpl(source)),
    );
  });

  tearDown(() => cubit.close());

  List<int> ids() => [for (final m in cubit.state.movies) m.id];
  List<String> requested() => [for (final r in source.requests) '$r'];

  /// Selects [genre] and answers its page 1 with [pageIds].
  Future<void> loadGenre(String genre, List<int> pageIds) async {
    final done = cubit.selectGenre(genre);
    source.last.answer(pageIds);
    await done;
  }

  /// Calls loadMore and answers the request with [pageIds].
  Future<void> loadMoreWith(List<int> pageIds) async {
    final done = cubit.loadMore();
    source.last.answer(pageIds);
    await done;
  }

  group('initial load (page 1)', () {
    test('loading -> loaded with page 1 of the selected genre', () async {
      final done = cubit.load();

      expect(cubit.state.status, BrowseStatus.loading);
      expect(cubit.state.selectedGenre, 'Action');
      expect(requested(), ['Action/1']);

      source.last.answer([1, 2, 3]);
      await done;

      expect(cubit.state.status, BrowseStatus.loaded);
      expect(ids(), [1, 2, 3]);
      expect(cubit.state.feed.nextPage, 2);
      expect(cubit.state.feed.hasMore, isTrue);
      expect(cubit.state.movies, same(cubit.state.feed.movies));
    });

    test('page 1 failure -> failure status with message (as before)', () async {
      final done = cubit.load();
      source.last.fail();
      await done;

      expect(cubit.state.status, BrowseStatus.failure);
      expect(cubit.state.errorMessage, isNotEmpty);
      expect(cubit.state.movies, isEmpty);
    });

    test('"Try Again" (load) after a failure loads page 1 again', () async {
      final failed = cubit.load();
      source.last.fail();
      await failed;

      await loadGenre('Action', [1]);

      expect(requested(), ['Action/1', 'Action/1']);
      expect(cubit.state.status, BrowseStatus.loaded);
      expect(cubit.state.errorMessage, isNull);
    });

    test('empty page 1 -> loaded, no movies, no more pages', () async {
      await loadGenre('Action', []);

      expect(cubit.state.status, BrowseStatus.loaded);
      expect(cubit.state.movies, isEmpty);
      expect(cubit.state.feed.hasMore, isFalse);
    });
  });

  group('loadMore', () {
    test('requests page 2 and appends it', () async {
      await loadGenre('Action', [1, 2]);

      await loadMoreWith([3, 4]);

      expect(requested(), ['Action/1', 'Action/2']);
      expect(ids(), [1, 2, 3, 4]);
      expect(cubit.state.feed.nextPage, 3);
      expect(cubit.state.feed.isLoadingMore, isFalse);
    });

    test('next page number advances 2 -> 3 -> 4', () async {
      await loadGenre('Action', [1]);
      await loadMoreWith([2]);
      await loadMoreWith([3]);
      await loadMoreWith([4]);

      expect(requested(), ['Action/1', 'Action/2', 'Action/3', 'Action/4']);
      expect(ids(), [1, 2, 3, 4]);
      expect(cubit.state.feed.nextPage, 5);
    });

    test('duplicate ids from the next page are not added twice', () async {
      await loadGenre('Action', [1, 2, 3]);
      await loadMoreWith([3, 4]);

      expect(ids(), [1, 2, 3, 4]);
    });

    test('empty page -> no more pages; later loadMore sends nothing', () async {
      await loadGenre('Action', [1, 2]);
      await loadMoreWith([]);

      expect(cubit.state.feed.hasMore, isFalse);
      expect(cubit.state.feed.canLoadMore, isFalse);

      await cubit.loadMore();
      expect(requested(), ['Action/1', 'Action/2']);
      expect(ids(), [1, 2]);
    });

    test('no request while page 1 is still loading', () async {
      final firstPage = cubit.load();

      await cubit.loadMore();
      expect(requested(), ['Action/1']);

      source.last.answer([1]);
      await firstPage;
    });

    test('no request after a page-1 failure', () async {
      final done = cubit.load();
      source.last.fail();
      await done;

      await cubit.loadMore();
      expect(requested(), ['Action/1']);
    });

    test('no duplicate request while a page is loading', () async {
      await loadGenre('Action', [1]);

      final first = cubit.loadMore();
      expect(cubit.state.feed.isLoadingMore, isTrue);
      final second = cubit.loadMore(); // e.g. another scroll event
      final third = cubit.loadMore();

      expect(requested(), ['Action/1', 'Action/2'], reason: 'ONE request');
      source.last.answer([2]);
      await Future.wait([first, second, third]);

      expect(ids(), [1, 2]);
      expect(cubit.state.feed.nextPage, 3);
    });
  });

  group('load-more failure and retry', () {
    Future<void> failPage2() async {
      await loadGenre('Action', [1, 2]);
      final done = cubit.loadMore();
      source.last.fail();
      await done;
    }

    test('failure keeps the loaded movies and the page number', () async {
      await failPage2();

      expect(cubit.state.status, BrowseStatus.loaded, reason: 'grid stays');
      expect(ids(), [1, 2]);
      expect(cubit.state.feed.loadMoreError, isNotEmpty);
      expect(cubit.state.feed.nextPage, 2);
      expect(cubit.state.feed.isLoadingMore, isFalse);
      expect(cubit.state.errorMessage, isNull, reason: 'not a page-1 error');
    });

    test('after a failure, scrolling (loadMore) does not retry', () async {
      await failPage2();

      await cubit.loadMore();
      expect(requested(), ['Action/1', 'Action/2']);
    });

    test('retryLoadMore requests the SAME page and clears the error', () async {
      await failPage2();

      final done = cubit.retryLoadMore();
      expect(requested(), ['Action/1', 'Action/2', 'Action/2']);
      expect(cubit.state.feed.loadMoreError, isNull, reason: 'cleared');
      expect(cubit.state.feed.isLoadingMore, isTrue);

      source.last.answer([3, 4]);
      await done;

      expect(ids(), [1, 2, 3, 4]);
      expect(cubit.state.feed.nextPage, 3);
    });

    test('a failed retry keeps movies and can be retried again', () async {
      await failPage2();

      final retry1 = cubit.retryLoadMore();
      source.last.fail();
      await retry1;
      expect(ids(), [1, 2]);
      expect(cubit.state.feed.loadMoreError, isNotEmpty);

      final retry2 = cubit.retryLoadMore();
      source.last.answer([3]);
      await retry2;

      expect(requested(), ['Action/1', 'Action/2', 'Action/2', 'Action/2']);
      expect(ids(), [1, 2, 3]);
    });

    test('retryLoadMore does nothing without a failure', () async {
      await loadGenre('Action', [1]);
      await cubit.retryLoadMore();
      expect(requested(), ['Action/1']);
    });

    test('no duplicate retry while the retry is running', () async {
      await failPage2();

      final first = cubit.retryLoadMore();
      final second = cubit.retryLoadMore();
      final scroll = cubit.loadMore();
      expect(requested(), ['Action/1', 'Action/2', 'Action/2']);

      source.last.answer([3]);
      await Future.wait([first, second, scroll]);
      expect(ids(), [1, 2, 3]);
    });
  });

  group('genre change', () {
    test('resets pagination and loads page 1 of the new genre', () async {
      await loadGenre('Action', [1, 2]);
      await loadMoreWith([3]);
      expect(cubit.state.feed.nextPage, 3);

      final done = cubit.selectGenre('Comedy');
      expect(cubit.state.selectedGenre, 'Comedy');
      expect(cubit.state.status, BrowseStatus.loading);
      expect(cubit.state.movies, isEmpty, reason: 'old movies cleared');
      expect(cubit.state.feed.nextPage, 1);
      expect(source.last.toString(), 'Comedy/1');

      source.last.answer([10, 11]);
      await done;

      expect(ids(), [10, 11]);
      expect(cubit.state.feed.nextPage, 2);
      await loadMoreWith([12]);
      expect(source.last.toString(), 'Comedy/2');
    });

    test('selecting the same genre again reloads from page 1', () async {
      await loadGenre('Action', [1]);
      await loadMoreWith([2]);

      await loadGenre('Action', [1]);

      expect(source.last.toString(), 'Action/1');
      expect(ids(), [1]);
      expect(cubit.state.feed.nextPage, 2);
    });
  });

  group('stale responses are ignored', () {
    test('old genre page 1 arriving AFTER the new genre is ignored', () async {
      final action = cubit.selectGenre('Action');
      final actionRequest = source.last;
      final comedy = cubit.selectGenre('Comedy');
      final comedyRequest = source.last;

      comedyRequest.answer([10]);
      await comedy;
      actionRequest.answer([1, 2, 3]); // late answer
      await action;

      expect(cubit.state.selectedGenre, 'Comedy');
      expect(ids(), [10]);
      expect(cubit.state.status, BrowseStatus.loaded);
    });

    test(
      'old genre page 1 arriving FIRST does not fill the new genre',
      () async {
        final action = cubit.selectGenre('Action');
        final actionRequest = source.last;
        final comedy = cubit.selectGenre('Comedy');

        actionRequest.answer([1, 2, 3]);
        await action;

        expect(cubit.state.selectedGenre, 'Comedy');
        expect(
          cubit.state.status,
          BrowseStatus.loading,
          reason: 'still waiting',
        );
        expect(cubit.state.movies, isEmpty);

        source.last.answer([10]);
        await comedy;
        expect(ids(), [10]);
      },
    );

    test('old genre page-1 FAILURE does not affect the new genre', () async {
      final action = cubit.selectGenre('Action');
      final actionRequest = source.last;
      await loadGenre('Comedy', [10]);

      actionRequest.fail();
      await action;

      expect(cubit.state.status, BrowseStatus.loaded);
      expect(cubit.state.errorMessage, isNull);
      expect(ids(), [10]);
    });

    test(
      'Action -> Comedy -> Action: the first Action answer is ignored',
      () async {
        final first = cubit.selectGenre('Action');
        final firstAction = source.last;
        cubit.selectGenre('Comedy');
        final second = cubit.selectGenre('Action');
        final secondAction = source.last;

        firstAction.answer([1]); // same genre name, but an older request
        await first;
        expect(cubit.state.status, BrowseStatus.loading);

        secondAction.answer([2]);
        await second;
        expect(ids(), [2]);
      },
    );

    test('old load-more page cannot be appended to the new genre', () async {
      await loadGenre('Action', [1, 2]);
      final actionMore = cubit.loadMore();
      final actionPage2 = source.last;

      await loadGenre('Comedy', [10, 11]);
      actionPage2.answer([3, 4]); // late Action page 2
      await actionMore;

      expect(cubit.state.selectedGenre, 'Comedy');
      expect(ids(), [10, 11]);
      expect(cubit.state.feed.nextPage, 2, reason: 'Comedy still on page 2');
      expect(cubit.state.feed.isLoadingMore, isFalse);
    });

    test(
      'old load-more FAILURE does not mark the new genre as failed',
      () async {
        await loadGenre('Action', [1]);
        final actionMore = cubit.loadMore();
        final actionPage2 = source.last;

        await loadGenre('Comedy', [10]);
        actionPage2.fail();
        await actionMore;

        expect(cubit.state.feed.loadMoreError, isNull);
        expect(cubit.state.feed.canLoadMore, isTrue);
        expect(ids(), [10]);
      },
    );

    test(
      'loadMore of the new genre works while an old one is pending',
      () async {
        await loadGenre('Action', [1]);
        final actionMore = cubit.loadMore();
        final actionPage2 = source.last;

        await loadGenre('Comedy', [10]);
        await loadMoreWith([11]); // Comedy page 2, not blocked by Action

        actionPage2.answer([2]);
        await actionMore;

        expect(source.requests.last.toString(), 'Comedy/2');
        expect(ids(), [10, 11]);
        expect(cubit.state.feed.nextPage, 3);
      },
    );
  });

  test('an answer after close() is ignored (no emit after close)', () async {
    final done = cubit.load();
    await cubit.close();

    source.last.answer([1]);
    await expectLater(done, completes);
  });
}
