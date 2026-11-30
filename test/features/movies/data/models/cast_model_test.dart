import 'package:flutter_test/flutter_test.dart';

import 'package:movie/features/movies/data/models/cast_model.dart';
import 'package:movie/features/movies/domain/entities/cast.dart';

/// CastModel: JSON -> model -> Cast entity, using real YTS cast items.
void main() {
  // Copied from a real movie_details.json?with_cast=true response.
  Map<String, dynamic> realCastJson() => {
    'name': 'Jason Statham',
    'character_name': 'Jasper',
    'url_small_image':
        'https://yts.pw/assets/images/actors/thumb/nm0005458.jpg',
    'imdb_code': '0005458',
  };

  group('fromJson', () {
    test('valid cast JSON', () {
      final model = CastModel.fromJson(realCastJson());

      expect(model.name, 'Jason Statham');
      expect(model.characterName, 'Jasper');
      expect(
        model.imageUrl,
        'https://yts.pw/assets/images/actors/thumb/nm0005458.jpg',
      );
    });

    test('keeps non-English characters (UTF-8)', () {
      final model = CastModel.fromJson({
        ...realCastJson(),
        'name': 'Alexander Skarsgård',
      });
      expect(model.name, 'Alexander Skarsgård');
    });

    test('missing optional fields -> defaults (real: no url_small_image)', () {
      // Real case: ~30% of actors have no "url_small_image" key at all.
      final model = CastModel.fromJson({'name': 'Chris Evans'});

      expect(model.name, 'Chris Evans');
      expect(model.characterName, '');
      expect(model.imageUrl, isNull);
    });

    test('explicit null optional values -> same defaults as missing', () {
      final model = CastModel.fromJson({
        'name': 'Chris Evans',
        'character_name': null,
        'url_small_image': null,
      });

      expect(model.name, 'Chris Evans');
      expect(model.characterName, '');
      expect(model.imageUrl, isNull);
    });

    test('empty character_name "" (real API value) is kept as ""', () {
      final model = CastModel.fromJson({
        ...realCastJson(),
        'character_name': '',
      });
      expect(model.characterName, '');
    });

    // `name` is lenient (`@JsonKey(defaultValue: '')`): one actor without
    // a name must not fail the whole movie_details response.
    group('name is lenient (missing / null -> "")', () {
      test('missing "name" key -> ""', () {
        final json = realCastJson()..remove('name');

        final model = CastModel.fromJson(json);

        expect(model.name, '');
        expect(model.characterName, 'Jasper', reason: 'other fields kept');
      });

      test('completely empty object -> every field has its default', () {
        final model = CastModel.fromJson({});

        expect(model.name, '');
        expect(model.characterName, '');
        expect(model.imageUrl, isNull);
      });

      test('"name": null -> ""', () {
        final model = CastModel.fromJson({...realCastJson(), 'name': null});

        expect(model.name, '');
      });

      test('missing or null name never throws (no BadKeyException)', () {
        expect(() => CastModel.fromJson({}), returnsNormally);
        expect(() => CastModel.fromJson({'name': null}), returnsNormally);
      });

      test('empty string "" is kept as ""', () {
        final model = CastModel.fromJson({...realCastJson(), 'name': ''});
        expect(model.name, '');
      });

      test('a nameless actor still maps to a Cast entity', () {
        final cast = CastModel.fromJson({'character_name': 'Guard'}).toEntity();

        expect(cast.name, '');
        expect(cast.character, 'Guard');
        expect(cast.imageUrl, '');
      });
    });

    test('unknown extra keys (imdb_code) are ignored', () {
      // Would throw if the model did not ignore undeclared keys.
      expect(() => CastModel.fromJson(realCastJson()), returnsNormally);
    });

    test('unexpected types throw a TypeError (default, unchecked config)', () {
      // json_serializable casts with `as String?`: a number where a string
      // belongs is a broken response, so it fails loudly instead of
      // inventing a value. The data source will turn this into an error.
      expect(
        () => CastModel.fromJson({...realCastJson(), 'name': 42}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => CastModel.fromJson({...realCastJson(), 'url_small_image': 1}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => CastModel.fromJson({
          ...realCastJson(),
          'character_name': ['x'],
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('toEntity', () {
    test('maps every field to the Cast entity', () {
      final cast = CastModel.fromJson(realCastJson()).toEntity();

      expect(cast, isA<Cast>());
      expect(cast.name, 'Jason Statham');
      expect(cast.character, 'Jasper');
      expect(
        cast.imageUrl,
        'https://yts.pw/assets/images/actors/thumb/nm0005458.jpg',
      );
    });

    test('missing photo -> "" (AppImage shows the person placeholder)', () {
      final cast = CastModel.fromJson({'name': 'Chris Evans'}).toEntity();

      expect(cast.imageUrl, '');
      expect(cast.character, '');
    });
  });

  group('toJson', () {
    test('uses the API key names', () {
      final json = CastModel.fromJson(realCastJson()).toJson();

      expect(json, {
        'name': 'Jason Statham',
        'character_name': 'Jasper',
        'url_small_image':
            'https://yts.pw/assets/images/actors/thumb/nm0005458.jpg',
      });
    });

    test('a missing photo is written as null', () {
      final json = const CastModel(name: 'A', characterName: 'B').toJson();

      expect(json, {
        'name': 'A',
        'character_name': 'B',
        'url_small_image': null,
      });
    });

    test('toJson -> fromJson round trip keeps the values', () {
      final original = CastModel.fromJson(realCastJson());
      final copy = CastModel.fromJson(original.toJson());

      expect(copy.name, original.name);
      expect(copy.characterName, original.characterName);
      expect(copy.imageUrl, original.imageUrl);
    });
  });
}
