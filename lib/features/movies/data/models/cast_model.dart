import 'package:json_annotation/json_annotation.dart';

import 'package:movie/features/movies/domain/entities/cast.dart';

part 'cast_model.g.dart';

/// One actor as the YTS API sends it, inside `movie_details.json`
/// (only when the request has `with_cast=true`).
///
/// Real JSON item:
/// ```json
/// {
///   "name": "Jason Statham",
///   "character_name": "Jasper",
///   "url_small_image": "https://yts.pw/assets/images/actors/thumb/nm0005458.jpg",
///   "imdb_code": "0005458"
/// }
/// ```
///
/// What a survey of 365 real cast items showed:
/// - `name` was always a string.
/// - `character_name` was always present, but sometimes `""`.
/// - `url_small_image` was MISSING for ~30% of actors (never `null`).
/// - `imdb_code` is not used by the app, so it is not read (json_serializable
///   ignores keys the model does not declare).
///
/// This is a DATA layer class: only the data layer knows JSON keys. The rest
/// of the app uses the domain [Cast] entity, created by [toEntity].
@JsonSerializable()
class CastModel {
  const CastModel({
    required this.name,
    required this.characterName,
    this.imageUrl,
  });

  factory CastModel.fromJson(Map<String, dynamic> json) =>
      _$CastModelFromJson(json);

  /// Required: a missing key or `null` value throws (never becomes `''`).
  @JsonKey(required: true, disallowNullValue: true)
  final String name;

  /// Missing or `null` -> `''`. The API also sends `""` for some actors.
  @JsonKey(name: 'character_name', defaultValue: '')
  final String characterName;

  /// 60x60 photo. Nullable because the API often leaves the key out.
  @JsonKey(name: 'url_small_image')
  final String? imageUrl;

  Map<String, dynamic> toJson() => _$CastModelToJson(this);

  /// Converts to the domain entity the UI uses.
  ///
  /// The entity requires a non-null `imageUrl`; a missing photo becomes
  /// `''`, which `AppImage` already shows as a "person" placeholder.
  Cast toEntity() =>
      Cast(name: name, character: characterName, imageUrl: imageUrl ?? '');
}
