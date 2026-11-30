import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/presentation/paging/paged_movies.dart';

/// A movie whose [title] tells copies of the same id apart.
Movie _movie(int id, [String title = '']) => Movie(
  id: id,
  title: title.isEmpty ? 'Movie $id' : title,
  year: 2020,
  posterUrl: '',
  rating: 7,
  runtimeMinutes: 100,
  likes: 0,
  genres: const ['Action'],
  summary: '',
);

List<Movie> _movies(List<int> ids) => [for (final id in ids) _movie(id)];

List<int> _ids(PagedMovies feed) => [for (final m in feed.movies) m.id];

void main() {
  group('empty()', () {
    test('nothing loaded, page 1 next', () {
      const feed = PagedMovies.empty();

      expect(feed.movies, isEmpty);
      expect(feed.nextPage, 1);
      expect(feed.hasMore, isTrue);
      expect(feed.isLoadingMore, isFalse);
      expect(feed.loadMoreError, isNull);
    });
  });

  group('firstPage()', () {
    test('represents page 1: nextPage = 2, hasMore for a non-empty page', () {
      final feed = PagedMovies.firstPage(_movies([1, 2, 3]));

      expect(_ids(feed), [1, 2, 3]);
      expect(feed.nextPage, 2);
      expect(feed.hasMore, isTrue);
      expect(feed.isLoadingMore, isFalse);
      expect(feed.loadMoreError, isNull);
      expect(feed.canLoadMore, isTrue);
    });

    test('empty first page -> hasMore false, cannot load more', () {
      final feed = PagedMovies.firstPage(const []);

      expect(feed.movies, isEmpty);
      expect(feed.nextPage, 2);
      expect(feed.hasMore, isFalse);
      expect(feed.canLoadMore, isFalse);
    });

    test('removes duplicate ids, keeping the FIRST occurrence and order', () {
      final feed = PagedMovies.firstPage([
        _movie(1, 'first 1'),
        _movie(2),
        _movie(1, 'second 1'),
        _movie(3),
        _movie(2, 'second 2'),
      ]);

      expect(_ids(feed), [1, 2, 3]);
      expect(feed.movies.first.title, 'first 1');
      expect(feed.movies[1].title, 'Movie 2');
    });
  });

  group('appendPage()', () {
    test('appends a page in order and increments nextPage', () {
      final page1 = PagedMovies.firstPage(_movies([1, 2]));
      final page2 = page1.startLoadingMore().appendPage(_movies([3, 4]));
      final page3 = page2.startLoadingMore().appendPage(_movies([5]));

      expect(_ids(page2), [1, 2, 3, 4]);
      expect(page2.nextPage, 3);
      expect(_ids(page3), [1, 2, 3, 4, 5]);
      expect(page3.nextPage, 4);
      expect(page3.hasMore, isTrue);
    });

    test('adds only new ids (first occurrence kept)', () {
      final feed = PagedMovies.firstPage([_movie(1, 'original'), _movie(2)])
          .startLoadingMore()
          .appendPage([_movie(2), _movie(1, 'copy'), _movie(3)]);

      expect(_ids(feed), [1, 2, 3]);
      expect(feed.movies.first.title, 'original');
    });

    test('duplicates inside the same page are added once', () {
      final feed = PagedMovies.firstPage(
        _movies([1]),
      ).startLoadingMore().appendPage(_movies([2, 2, 3, 3]));

      expect(_ids(feed), [1, 2, 3]);
    });

    test('a page of ONLY duplicates: no new movies but hasMore stays true', () {
      // E.g. new uploads shifted the pages: the raw page was not empty, so
      // the end has not been reached.
      final feed = PagedMovies.firstPage(
        _movies([1, 2, 3]),
      ).startLoadingMore().appendPage(_movies([2, 3]));

      expect(_ids(feed), [1, 2, 3]);
      expect(feed.hasMore, isTrue);
      expect(feed.nextPage, 3);
      expect(feed.canLoadMore, isTrue);
    });

    test('empty raw page -> hasMore false, no more loading', () {
      final feed = PagedMovies.firstPage(
        _movies([1, 2]),
      ).startLoadingMore().appendPage(const []);

      expect(_ids(feed), [1, 2]);
      expect(feed.hasMore, isFalse);
      expect(feed.canLoadMore, isFalse);
    });

    test('ends loading and clears any error', () {
      final feed = PagedMovies.firstPage(
        _movies([1]),
      ).startLoadingMore().appendPage(_movies([2]));

      expect(feed.isLoadingMore, isFalse);
      expect(feed.loadMoreError, isNull);
    });
  });

  group('startLoadingMore() and canLoadMore', () {
    test('marks loading; movies and nextPage unchanged', () {
      final feed = PagedMovies.firstPage(_movies([1, 2]));
      final loading = feed.startLoadingMore();

      expect(loading.isLoadingMore, isTrue);
      expect(loading.canLoadMore, isFalse);
      expect(_ids(loading), [1, 2]);
      expect(loading.nextPage, 2);
      expect(loading.hasMore, isTrue);
    });

    test('a second start while loading is a bug (assert)', () {
      final loading = PagedMovies.firstPage(_movies([1])).startLoadingMore();
      expect(loading.startLoadingMore, throwsA(isA<AssertionError>()));
    });

    test('starting when there is no more is a bug (assert)', () {
      final ended = PagedMovies.firstPage(const []);
      expect(ended.startLoadingMore, throwsA(isA<AssertionError>()));
    });
  });

  group('failLoadMore() and retry', () {
    test('keeps movies, nextPage and hasMore; stores the error', () {
      final failed = PagedMovies.firstPage(
        _movies([1, 2]),
      ).startLoadingMore().failLoadMore('No internet');

      expect(_ids(failed), [1, 2]);
      expect(failed.nextPage, 2, reason: 'not incremented');
      expect(failed.hasMore, isTrue);
      expect(failed.isLoadingMore, isFalse);
      expect(failed.loadMoreError, 'No internet');
    });

    test('after a failure, canLoadMore is false (no retry loop on scroll)', () {
      final failed = PagedMovies.firstPage(
        _movies([1]),
      ).startLoadingMore().failLoadMore('No internet');

      expect(failed.canLoadMore, isFalse);
    });

    test('retry: startLoadingMore clears the error, SAME page', () {
      final failed = PagedMovies.firstPage(
        _movies([1]),
      ).startLoadingMore().failLoadMore('No internet');
      final retrying = failed.startLoadingMore();

      expect(retrying.loadMoreError, isNull);
      expect(retrying.isLoadingMore, isTrue);
      expect(retrying.nextPage, 2, reason: 'page 2 is requested again');
      expect(_ids(retrying), [1]);
    });

    test('failures do not skip pages: fail, fail, succeed -> page 2 loaded '
        'once, then page 3 is next', () {
      var feed = PagedMovies.firstPage(_movies([1, 2]));
      feed = feed.startLoadingMore().failLoadMore('timeout');
      feed = feed.startLoadingMore().failLoadMore('timeout');
      expect(feed.nextPage, 2);

      feed = feed.startLoadingMore().appendPage(_movies([3, 4]));

      expect(_ids(feed), [1, 2, 3, 4]);
      expect(feed.nextPage, 3);
      expect(feed.loadMoreError, isNull);
      expect(feed.canLoadMore, isTrue);
    });
  });

  group('immutability', () {
    test('movies is unmodifiable', () {
      final feed = PagedMovies.firstPage(_movies([1]));
      expect(() => feed.movies.add(_movie(2)), throwsUnsupportedError);
      expect(feed.movies.clear, throwsUnsupportedError);

      final appended = feed.startLoadingMore().appendPage(_movies([2]));
      expect(() => appended.movies.removeAt(0), throwsUnsupportedError);
    });

    test('firstPage copies its input: changing the input later has no '
        'effect', () {
      final input = _movies([1, 2]);
      final feed = PagedMovies.firstPage(input);

      input
        ..add(_movie(3))
        ..removeAt(0);

      expect(_ids(feed), [1, 2]);
    });

    test('appendPage does not change its input or the previous feed', () {
      final before = PagedMovies.firstPage(_movies([1, 2]));
      final loading = before.startLoadingMore();
      final page = _movies([2, 3]);

      final after = loading.appendPage(page);

      expect(_ids(after), [1, 2, 3]);
      expect(_ids(before), [1, 2], reason: 'previous feed unchanged');
      expect(before.nextPage, 2);
      expect(_ids(loading), [1, 2]);
      expect(loading.isLoadingMore, isTrue);
      expect([for (final m in page) m.id], [2, 3], reason: 'input unchanged');
      expect(identical(after, loading), isFalse);
    });

    test('start / fail return new objects and leave the old one unchanged', () {
      final feed = PagedMovies.firstPage(_movies([1]));
      final loading = feed.startLoadingMore();
      final failed = loading.failLoadMore('error');

      expect(feed.isLoadingMore, isFalse);
      expect(feed.loadMoreError, isNull);
      expect(loading.isLoadingMore, isTrue);
      expect(loading.loadMoreError, isNull);
      expect(failed.loadMoreError, 'error');
      expect(identical(feed, loading) || identical(loading, failed), isFalse);
    });
  });

  test('full scenario: 3 pages, a duplicate, a failure + retry, the end', () {
    var feed = PagedMovies.firstPage(_movies([1, 2, 3])); // page 1
    expect(feed.nextPage, 2);

    feed = feed.startLoadingMore().appendPage(_movies([3, 4, 5])); // page 2
    expect(_ids(feed), [1, 2, 3, 4, 5]);

    feed = feed.startLoadingMore().failLoadMore('offline'); // page 3 fails
    expect(feed.canLoadMore, isFalse);
    expect(feed.nextPage, 3);

    feed = feed.startLoadingMore().appendPage(_movies([6])); // retry page 3
    expect(_ids(feed), [1, 2, 3, 4, 5, 6]);
    expect(feed.nextPage, 4);

    feed = feed.startLoadingMore().appendPage(const []); // page 4: the end
    expect(feed.hasMore, isFalse);
    expect(feed.canLoadMore, isFalse);
    expect(_ids(feed), [1, 2, 3, 4, 5, 6]);
  });

  // ===========================================================================
  // Phase 6: optional pageSize (short-page detection, opt-in).
  group('pageSize (a page shorter than pageSize is the last one)', () {
    test('null (default): only an EMPTY page ends the feed (as before)', () {
      final feed = PagedMovies.firstPage(_movies([1, 2]));

      expect(feed.pageSize, isNull);
      expect(feed.hasMore, isTrue, reason: 'short but not empty');
      expect(feed.appendPage(_movies([3])).hasMore, isTrue);
      expect(feed.appendPage(const []).hasMore, isFalse);
    });

    test('a FULL first page keeps paging', () {
      final feed = PagedMovies.firstPage(_movies([1, 2, 3]), pageSize: 3);

      expect(feed.hasMore, isTrue);
      expect(feed.canLoadMore, isTrue);
    });

    test('a SHORT first page ends the feed (no extra empty request)', () {
      final feed = PagedMovies.firstPage(_movies([1, 2]), pageSize: 3);

      expect(feed.hasMore, isFalse);
      expect(feed.canLoadMore, isFalse);
      expect(_ids(feed), [1, 2]);
    });

    test('an empty first page ends the feed', () {
      expect(PagedMovies.firstPage(const [], pageSize: 3).hasMore, isFalse);
    });

    test('a full page then a short page: the short one is the last', () {
      final feed = PagedMovies.firstPage(
        _movies([1, 2, 3]),
        pageSize: 3,
      ).startLoadingMore().appendPage(_movies([4]));

      expect(feed.hasMore, isFalse);
      expect(_ids(feed), [1, 2, 3, 4]);
      expect(feed.nextPage, 3);
    });

    test('uses the RAW page length: a FULL page of duplicates keeps '
        'paging', () {
      final feed = PagedMovies.firstPage(
        _movies([1, 2, 3]),
        pageSize: 3,
      ).startLoadingMore().appendPage(_movies([1, 2, 3]));

      expect(_ids(feed), [1, 2, 3], reason: 'nothing new added');
      expect(feed.hasMore, isTrue, reason: '3 raw movies = a full page');
      expect(feed.nextPage, 3);
    });

    test('a SHORT page of duplicates ends the feed (raw length counts)', () {
      final feed = PagedMovies.firstPage(
        _movies([1, 2, 3]),
        pageSize: 3,
      ).startLoadingMore().appendPage(_movies([1, 2]));

      expect(feed.hasMore, isFalse);
    });

    test('a page bigger than pageSize keeps paging', () {
      final feed = PagedMovies.firstPage(_movies([1, 2, 3, 4]), pageSize: 3);

      expect(feed.hasMore, isTrue);
    });

    test('pageSize is kept through loading, failure and retry', () {
      final first = PagedMovies.firstPage(_movies([1, 2]), pageSize: 2);
      final loading = first.startLoadingMore();
      final failed = loading.failLoadMore('boom');
      final retried = failed.startLoadingMore().appendPage(_movies([3]));

      expect(loading.pageSize, 2);
      expect(failed.pageSize, 2);
      expect(retried.pageSize, 2);
      expect(retried.hasMore, isFalse, reason: '1 < 2 after the retry');
    });

    test('a non-positive pageSize is rejected', () {
      expect(
        () => PagedMovies.firstPage(_movies([1]), pageSize: 0),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
