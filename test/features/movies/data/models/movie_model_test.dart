import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import 'package:movie/features/movies/data/models/cast_model.dart';
import 'package:movie/features/movies/data/models/movie_model.dart';
import 'package:movie/features/movies/domain/entities/cast.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';
import 'package:movie/features/movies/domain/entities/movie_genres.dart';

// ---------------------------------------------------------------------------
// REAL YTS responses (saved in the project's Postman collection), shortened:
// fields the app does not read (torrents, slug, imdb_code, synopsis ...) were
// removed, and each list keeps only a few of its movies. Every value left
// here is exactly what the API returned.
// ---------------------------------------------------------------------------

/// list_movies.json -> `data.movies` (real: 20 movies, movie_count 78606).
const _listMoviesResponse = r'''
{
  "status": "ok",
  "status_message": "Query was successful",
  "data": {
    "movie_count": 78606,
    "limit": 20,
    "page_number": 1,
    "movies": [
      {
        "id": 79994,
        "title": "Beyond the Witching Hour",
        "year": 2025,
        "rating": 6.6,
        "runtime": 85,
        "genres": ["Horror"],
        "summary": "Two friends who run the YouTube channel Beyond the Witching Horror head to a remote Peak District cottage to explore a witch legend. As they interview locals and document strange events in the house, their footage reveals a slow, unsettling shift that turns their investigation into something far darker.",
        "description_full": "Two friends who run the YouTube channel Beyond the Witching Horror head to a remote Peak District cottage to explore a witch legend. As they interview locals and document strange events in the house, their footage reveals a slow, unsettling shift that turns their investigation into something far darker.",
        "background_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/background.jpg",
        "small_cover_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/small-cover.jpg",
        "medium_cover_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/medium-cover.jpg",
        "large_cover_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/large-cover.jpg"
      },
      {
        "id": 79984,
        "title": "Unbearable Christmas",
        "year": 2026,
        "rating": 0,
        "runtime": 0,
        "genres": ["Comedy", "Family"],
        "summary": "Three days before Christmas, out-of-work weatherman Troy Tipton drags his family on a cross-country mission to recover a priceless heirloom, sparking chaos, emotional blowups, and unexpected holiday magic.",
        "description_full": "Three days before Christmas, out-of-work weatherman Troy Tipton drags his family on a cross-country mission to recover a priceless heirloom, sparking chaos, emotional blowups, and unexpected holiday magic.",
        "background_image": "https://yts.pw/assets/images/movies/unbearable_christmas_2026/background.jpg",
        "small_cover_image": "https://yts.pw/assets/images/movies/unbearable_christmas_2026/small-cover.jpg",
        "medium_cover_image": "https://yts.pw/assets/images/movies/unbearable_christmas_2026/medium-cover.jpg",
        "large_cover_image": "https://yts.pw/assets/images/movies/unbearable_christmas_2026/large-cover.jpg"
      },
      {
        "id": 79975,
        "title": "Christmas at Fields Ranch",
        "year": 2025,
        "rating": 6,
        "runtime": 84,
        "genres": ["Romance"],
        "summary": "Daisy inherits her grandfather's ranch before Christmas, reconnecting with childhood crush Ben, a ranch hand. As feelings deepen amidst holiday memories, she faces a choice between career and love.",
        "description_full": "Daisy inherits her grandfather's ranch before Christmas, reconnecting with childhood crush Ben, a ranch hand. As feelings deepen amidst holiday memories, she faces a choice between career and love.",
        "background_image": "https://yts.pw/assets/images/movies/christmas_at_fields_ranch_2025/background.jpg",
        "small_cover_image": "https://yts.pw/assets/images/movies/christmas_at_fields_ranch_2025/small-cover.jpg",
        "medium_cover_image": "https://yts.pw/assets/images/movies/christmas_at_fields_ranch_2025/medium-cover.jpg",
        "large_cover_image": "https://yts.pw/assets/images/movies/christmas_at_fields_ranch_2025/large-cover.jpg"
      }
    ]
  }
}
''';

/// movie_details.json?movie_id=79994&with_cast=true&with_images=true
/// -> `data.movie`. No `summary`; cast has no `url_small_image`.
const _movieDetailsResponse = r'''
{
  "status": "ok",
  "status_message": "Query was successful",
  "data": {
    "movie": {
      "id": 79994,
      "title": "Beyond the Witching Hour",
      "year": 2025,
      "rating": 6.6,
      "runtime": 85,
      "genres": ["Horror"],
      "like_count": 0,
      "description_full": "Two friends who run the YouTube channel Beyond the Witching Horror head to a remote Peak District cottage to explore a witch legend. As they interview locals and document strange events in the house, their footage reveals a slow, unsettling shift that turns their investigation into something far darker.",
      "background_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/background.jpg",
      "small_cover_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/small-cover.jpg",
      "medium_cover_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/medium-cover.jpg",
      "large_cover_image": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/large-cover.jpg",
      "medium_screenshot_image1": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/medium-screenshot1.jpg",
      "medium_screenshot_image2": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/medium-screenshot2.jpg",
      "medium_screenshot_image3": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/medium-screenshot3.jpg",
      "large_screenshot_image1": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/large-screenshot1.jpg",
      "large_screenshot_image2": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/large-screenshot2.jpg",
      "large_screenshot_image3": "https://yts.pw/assets/images/movies/beyond_the_witching_hour_2025/large-screenshot3.jpg",
      "cast": [
        {"name": "Charles O'Neill", "character_name": "Bob Waite", "imdb_code": "5764657"},
        {"name": "Darren McAree", "character_name": "Daz", "imdb_code": "1559617"},
        {"name": "John Solomonides", "character_name": "Jon", "imdb_code": "4755386"},
        {"name": "Shelly Walsh", "character_name": "Coven member", "imdb_code": "10776931"}
      ]
    }
  }
}
''';

/// movie_suggestions.json -> `data.movies` (real: 4 movies) while
/// `movie_count` is 0. No `large_cover_image`, no limit/page_number.
const _movieSuggestionsResponse = r'''
{
  "status": "ok",
  "status_message": "Query was successful",
  "data": {
    "movie_count": 0,
    "movies": [
      {
        "id": 10358,
        "title": "Hell House LLC",
        "year": 2015,
        "rating": 6.4,
        "runtime": 93,
        "genres": ["Action", "Horror", "Mystery", "Thriller"],
        "summary": "Five years after an unexplained malfunction causes the death of 15 tour-goers and staff on the opening night of a Halloween haunted house tour, a documentary crew travels back to the scene of the tragedy to find out what really happened.",
        "description_full": "Five years after an unexplained malfunction causes the death of 15 tour-goers and staff on the opening night of a Halloween haunted house tour, a documentary crew travels back to the scene of the tragedy to find out what really happened.",
        "background_image": "https://yts.pw/assets/images/movies/hell_house_llc_2015/background.jpg",
        "small_cover_image": "https://yts.pw/assets/images/movies/hell_house_llc_2015/small-cover.jpg",
        "medium_cover_image": "https://yts.pw/assets/images/movies/hell_house_llc_2015/medium-cover.jpg"
      }
    ]
  }
}
''';

/// Real movie object for an UNKNOWN id (`status` is still "ok").
const _unknownIdMovie = r'''
{
  "id": 0,
  "title": null,
  "year": 0,
  "rating": 0,
  "runtime": 0,
  "genres": ["Action", "Adventure", "Animation"],
  "like_count": 0,
  "description_full": null
}
''';

// Each helper decodes a FRESH copy, so tests can change it freely.
Map<String, dynamic> _data(String response) =>
    (jsonDecode(response) as Map<String, dynamic>)['data']
        as Map<String, dynamic>;

List<Map<String, dynamic>> _listMovies() =>
    (_data(_listMoviesResponse)['movies'] as List).cast<Map<String, dynamic>>();

Map<String, dynamic> _listMovie() => _listMovies()[0]; // 79994, rating 6.6

Map<String, dynamic> _detailsMovie() =>
    _data(_movieDetailsResponse)['movie'] as Map<String, dynamic>;

Map<String, dynamic> _suggestionMovie() =>
    (_data(_movieSuggestionsResponse)['movies'] as List).first
        as Map<String, dynamic>;

const _base = 'https://yts.pw/assets/images/movies';

void main() {
  group('real response envelopes (handled later, NOT by MovieModel)', () {
    test('list_movies: movies are in data.movies; movie_count != length', () {
      final data = _data(_listMoviesResponse);
      expect(data['movies'], isA<List<dynamic>>());
      expect(data.containsKey('movie'), isFalse);
      // movie_count is the total across ALL pages, not this page's size.
      expect(data['movie_count'], 78606);
      expect((data['movies'] as List).length, lessThan(78606));
    });

    test('movie_details: ONE movie in data.movie', () {
      final data = _data(_movieDetailsResponse);
      expect(data['movie'], isA<Map<String, dynamic>>());
      expect(data.containsKey('movies'), isFalse);
    });

    test(
      'movie_suggestions: data.movies has movies while movie_count is 0',
      () {
        final data = _data(_movieSuggestionsResponse);
        expect(data['movie_count'], 0);
        expect(data['movies'], isNotEmpty);
      },
    );

    test('MovieModel parses the movie OBJECT, not the envelope', () {
      // Passing the whole `data` map is a mistake: there is no id/title.
      expect(
        () => MovieModel.fromJson(_data(_movieDetailsResponse)),
        throwsA(isA<MissingRequiredKeysException>()),
      );
    });
  });

  group('parsing real movies', () {
    test('list_movies item', () {
      final model = MovieModel.fromJson(_listMovie());

      expect(model.id, 79994);
      expect(model.title, 'Beyond the Witching Hour');
      expect(model.year, 2025);
      expect(model.rating, 6.6);
      expect(model.runtimeMinutes, 85);
      expect(model.likes, 0); // like_count is not sent by lists
      expect(model.genres, ['Horror']);
      expect(model.summary, startsWith('Two friends who run'));
      expect(
        model.largeCoverImage,
        '$_base/beyond_the_witching_hour_2025/large-cover.jpg',
      );
      expect(model.largeScreenshotImage1, isNull); // details only
      expect(model.cast, isEmpty); // details only
    });

    test('every list item of the real page parses', () {
      final models = _listMovies().map(MovieModel.fromJson).toList();
      expect(models.map((m) => m.id), [79994, 79984, 79975]);
    });

    test('movie_details item (screenshots, likes, cast, no summary)', () {
      final model = MovieModel.fromJson(_detailsMovie());

      expect(model.id, 79994);
      expect(model.likes, 0);
      expect(model.summary, isNull); // details has no "summary" key
      expect(model.descriptionFull, startsWith('Two friends who run'));
      expect(
        model.largeScreenshotImage1,
        '$_base/beyond_the_witching_hour_2025/large-screenshot1.jpg',
      );
      expect(
        model.mediumScreenshotImage3,
        '$_base/beyond_the_witching_hour_2025/medium-screenshot3.jpg',
      );
      expect(model.cast, hasLength(4));
    });

    test('movie_suggestions item (no large cover)', () {
      final model = MovieModel.fromJson(_suggestionMovie());

      expect(model.id, 10358);
      expect(model.title, 'Hell House LLC');
      expect(model.largeCoverImage, isNull);
      expect(
        model.mediumCoverImage,
        '$_base/hell_house_llc_2015/medium-cover.jpg',
      );
    });
  });

  group('required fields: id, title, year', () {
    for (final key in ['id', 'title', 'year']) {
      test('missing "$key" -> MissingRequiredKeysException', () {
        final json = _listMovie()..remove(key);
        expect(
          () => MovieModel.fromJson(json),
          throwsA(isA<MissingRequiredKeysException>()),
        );
      });

      test('"$key": null -> DisallowedNullValueException', () {
        final json = _listMovie()..[key] = null;
        expect(
          () => MovieModel.fromJson(json),
          throwsA(isA<DisallowedNullValueException>()),
        );
      });
    }

    test('real unknown-id object (title: null) is rejected, not defaulted', () {
      // The data source must detect `id == 0` BEFORE calling fromJson.
      final json = jsonDecode(_unknownIdMovie) as Map<String, dynamic>;
      expect(
        () => MovieModel.fromJson(json),
        throwsA(isA<DisallowedNullValueException>()),
      );
    });

    test('wrong types throw a TypeError', () {
      expect(
        () => MovieModel.fromJson(_listMovie()..['id'] = '79994'),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => MovieModel.fromJson(_listMovie()..['title'] = 42),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => MovieModel.fromJson(_listMovie()..['genres'] = 'Horror'),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('rating (int OR double in the real API)', () {
    test('double 6.6', () {
      expect(MovieModel.fromJson(_listMovies()[0]).rating, 6.6);
    });

    test('int 6 -> 6.0 (real: "Christmas at Fields Ranch")', () {
      final rating = MovieModel.fromJson(_listMovies()[2]).rating;
      expect(rating, 6.0);
      expect(rating, isA<double>());
    });

    test('int 0 -> 0.0 (real: unrated new movie)', () {
      expect(MovieModel.fromJson(_listMovies()[1]).rating, 0.0);
    });

    test('missing or null -> 0.0', () {
      expect(MovieModel.fromJson(_listMovie()..remove('rating')).rating, 0.0);
      expect(MovieModel.fromJson(_listMovie()..['rating'] = null).rating, 0.0);
    });
  });

  group('runtime and likes', () {
    test('runtime 0 is valid data (real: "Unbearable Christmas")', () {
      expect(MovieModel.fromJson(_listMovies()[1]).runtimeMinutes, 0);
    });

    test('missing runtime -> 0', () {
      final model = MovieModel.fromJson(_listMovie()..remove('runtime'));
      expect(model.runtimeMinutes, 0);
    });

    test('like_count missing in list and suggestions -> 0', () {
      expect(_listMovie().containsKey('like_count'), isFalse);
      expect(MovieModel.fromJson(_listMovie()).likes, 0);
      expect(MovieModel.fromJson(_suggestionMovie()).likes, 0);
    });

    test('like_count from details is read', () {
      final model = MovieModel.fromJson(_detailsMovie()..['like_count'] = 15);
      expect(model.likes, 15);
    });
  });

  group('genres', () {
    test('keeps ALL API genres, even ones not in MovieGenres.all', () {
      final genres = MovieModel.fromJson(_listMovies()[1]).genres;

      expect(genres, ['Comedy', 'Family']);
      expect(MovieGenres.all, isNot(contains('Family'))); // still kept
      expect(MovieModel.fromJson(_listMovie()).genres, ['Horror']);
    });

    test('missing genres -> empty list (real: 1 movie in 100)', () {
      final model = MovieModel.fromJson(_listMovie()..remove('genres'));
      expect(model.genres, isEmpty);
    });
  });

  group('toEntity: poster fallback large -> medium -> small', () {
    test('large cover when present', () {
      final movie = MovieModel.fromJson(_listMovie()).toEntity();
      expect(
        movie.posterUrl,
        '$_base/beyond_the_witching_hour_2025/large-cover.jpg',
      );
    });

    test('real suggestion without large cover -> medium', () {
      final movie = MovieModel.fromJson(_suggestionMovie()).toEntity();
      expect(movie.posterUrl, '$_base/hell_house_llc_2015/medium-cover.jpg');
    });

    test('large "" and medium missing -> small', () {
      final json = _listMovie()
        ..['large_cover_image'] = ''
        ..remove('medium_cover_image');
      expect(
        MovieModel.fromJson(json).toEntity().posterUrl,
        '$_base/beyond_the_witching_hour_2025/small-cover.jpg',
      );
    });

    test('no cover at all -> "" (AppImage placeholder)', () {
      final json = _listMovie()
        ..remove('large_cover_image')
        ..remove('medium_cover_image')
        ..['small_cover_image'] = '  ';
      expect(MovieModel.fromJson(json).toEntity().posterUrl, '');
    });
  });

  group('toEntity: backdrop', () {
    test('background_image -> backdropUrl', () {
      expect(
        MovieModel.fromJson(_listMovie()).toEntity().backdropUrl,
        '$_base/beyond_the_witching_hour_2025/background.jpg',
      );
    });

    test('missing or empty -> null', () {
      final missing = _listMovie()..remove('background_image');
      final empty = _listMovie()..['background_image'] = '';
      expect(MovieModel.fromJson(missing).toEntity().backdropUrl, isNull);
      expect(MovieModel.fromJson(empty).toEntity().backdropUrl, isNull);
    });
  });

  group('toEntity: summary -> description_full -> ""', () {
    test('list item uses summary', () {
      final json = _listMovie()..['description_full'] = 'other text';
      expect(
        MovieModel.fromJson(json).toEntity().summary,
        startsWith('Two friends who run'),
      );
    });

    test('real details item (no summary) uses description_full', () {
      expect(
        MovieModel.fromJson(_detailsMovie()).toEntity().summary,
        startsWith('Two friends who run'),
      );
    });

    test('empty summary "" falls back to description_full', () {
      final json = _listMovie()
        ..['summary'] = ''
        ..['description_full'] = 'Full text';
      expect(MovieModel.fromJson(json).toEntity().summary, 'Full text');
    });

    test('both missing or empty -> ""', () {
      final json = _listMovie()
        ..remove('summary')
        ..['description_full'] = '';
      expect(MovieModel.fromJson(json).toEntity().summary, '');
    });
  });

  group('toEntity: screenshots', () {
    test('real details: the 3 LARGE screenshots, in order', () {
      expect(MovieModel.fromJson(_detailsMovie()).toEntity().screenshots, [
        '$_base/beyond_the_witching_hour_2025/large-screenshot1.jpg',
        '$_base/beyond_the_witching_hour_2025/large-screenshot2.jpg',
        '$_base/beyond_the_witching_hour_2025/large-screenshot3.jpg',
      ]);
    });

    test('missing/empty large -> matching medium; none -> omitted', () {
      final json = _detailsMovie()
        ..remove('large_screenshot_image1') // -> medium 1
        ..['large_screenshot_image2'] =
            '' // -> medium 2
        ..remove('large_screenshot_image3') // and no medium 3
        ..remove('medium_screenshot_image3'); // -> omitted
      expect(MovieModel.fromJson(json).toEntity().screenshots, [
        '$_base/beyond_the_witching_hour_2025/medium-screenshot1.jpg',
        '$_base/beyond_the_witching_hour_2025/medium-screenshot2.jpg',
      ]);
    });

    test('list and suggestion items -> empty list', () {
      expect(MovieModel.fromJson(_listMovie()).toEntity().screenshots, isEmpty);
      expect(
        MovieModel.fromJson(_suggestionMovie()).toEntity().screenshots,
        isEmpty,
      );
    });
  });

  group('cast (uses the existing CastModel)', () {
    test('real details cast -> CastModel -> Cast entities', () {
      final model = MovieModel.fromJson(_detailsMovie());
      expect(model.cast.first, isA<CastModel>());

      final cast = model.toEntity().cast;
      expect(cast, hasLength(4));
      expect(cast.first, isA<Cast>());
      expect(cast.first.name, "Charles O'Neill");
      expect(cast.first.character, 'Bob Waite');
      // Real: these actors have no url_small_image -> '' (placeholder).
      expect(cast.first.imageUrl, '');
      expect(cast.map((c) => c.name).last, 'Shelly Walsh');
    });

    test('missing cast -> empty list (real: 7% of details)', () {
      final model = MovieModel.fromJson(_detailsMovie()..remove('cast'));
      expect(model.cast, isEmpty);
      expect(model.toEntity().cast, isEmpty);
    });

    test('an actor without a name is kept with name "" (CastModel.name is '
        'lenient)', () {
      final json = _detailsMovie()
        ..['cast'] = [
          {'character_name': 'Nobody'},
        ];

      final cast = MovieModel.fromJson(json).toEntity().cast;

      expect(cast.single.name, '');
      expect(cast.single.character, 'Nobody');
    });
  });

  test('toEntity maps EVERY Movie entity field (real details movie)', () {
    final movie = MovieModel.fromJson(
      _detailsMovie()..['like_count'] = 15,
    ).toEntity();

    expect(movie, isA<Movie>());
    expect(movie.id, 79994);
    expect(movie.title, 'Beyond the Witching Hour');
    expect(movie.year, 2025);
    expect(
      movie.posterUrl,
      '$_base/beyond_the_witching_hour_2025/large-cover.jpg',
    );
    expect(
      movie.backdropUrl,
      '$_base/beyond_the_witching_hour_2025/background.jpg',
    );
    expect(movie.rating, 6.6);
    expect(movie.runtimeMinutes, 85);
    expect(movie.likes, 15);
    expect(movie.genres, ['Horror']);
    expect(movie.summary, startsWith('Two friends who run'));
    expect(movie.screenshots, hasLength(3));
    expect(movie.cast, hasLength(4));
  });

  group('toJson', () {
    test('uses the API key names', () {
      final json = MovieModel.fromJson(_detailsMovie()).toJson();

      expect(json['id'], 79994);
      expect(json['runtime'], 85);
      expect(json['like_count'], 0);
      expect(json['description_full'], startsWith('Two friends'));
      expect(
        json['large_screenshot_image1'],
        '$_base/beyond_the_witching_hour_2025/large-screenshot1.jpg',
      );
    });

    test('cast is written as plain JSON maps (explicitToJson)', () {
      final json = MovieModel.fromJson(_detailsMovie()).toJson();

      final cast = json['cast'] as List;
      expect(cast.first, isA<Map<String, dynamic>>());
      expect((cast.first as Map)['name'], "Charles O'Neill");
    });

    test('round trip through real JSON text keeps every entity field', () {
      for (final original in [
        MovieModel.fromJson(_listMovie()),
        MovieModel.fromJson(_detailsMovie()),
        MovieModel.fromJson(_suggestionMovie()),
      ]) {
        final text = jsonEncode(original.toJson()); // must be valid JSON
        final copy = MovieModel.fromJson(
          jsonDecode(text) as Map<String, dynamic>,
        );

        final a = original.toEntity();
        final b = copy.toEntity();
        expect(b.id, a.id);
        expect(b.title, a.title);
        expect(b.year, a.year);
        expect(b.posterUrl, a.posterUrl);
        expect(b.backdropUrl, a.backdropUrl);
        expect(b.rating, a.rating);
        expect(b.runtimeMinutes, a.runtimeMinutes);
        expect(b.likes, a.likes);
        expect(b.genres, a.genres);
        expect(b.summary, a.summary);
        expect(b.screenshots, a.screenshots);
        expect(b.cast.map((c) => c.name), a.cast.map((c) => c.name));
      }
    });
  });
}
