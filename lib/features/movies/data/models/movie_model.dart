import 'package:json_annotation/json_annotation.dart';

import 'package:movie/features/movies/data/models/cast_model.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';

part 'movie_model.g.dart';

@JsonSerializable(explicitToJson: true)
class MovieModel {
  const MovieModel({
    required this.id,
    required this.title,
    required this.year,

    required this.rating,
    required this.runtimeMinutes,
    required this.likes,
    required this.genres,
    required this.cast,
    this.summary,
    this.descriptionFull,
    this.largeCoverImage,
    this.mediumCoverImage,
    this.smallCoverImage,
    this.backgroundImage,
    this.largeScreenshotImage1,
    this.largeScreenshotImage2,
    this.largeScreenshotImage3,
    this.mediumScreenshotImage1,
    this.mediumScreenshotImage2,
    this.mediumScreenshotImage3,
  });

  factory MovieModel.fromJson(Map<String, dynamic> json) =>
      _$MovieModelFromJson(json);

  // Required: a missing key or null value throws
  @JsonKey(required: true, disallowNullValue: true)
  final int id;

  @JsonKey(required: true, disallowNullValue: true)
  final String title;

  @JsonKey(required: true, disallowNullValue: true)
  final int year;

  //  Numbers with safe defaults

  @JsonKey(defaultValue: 0.0)
  final double rating;

  /// `0` is real API data (runtime unknown), not an error.
  @JsonKey(name: 'runtime', defaultValue: 0)
  final int runtimeMinutes;

  /// Only `movie_details.json` sends `like_count`.
  @JsonKey(name: 'like_count', defaultValue: 0)
  final int likes;

  /// ALL genres the API sends, including ones the Browse tab does not
  /// list (Horror, Family ...). Missing -> empty list.
  @JsonKey(defaultValue: <String>[])
  final List<String> genres;

  // Text
  /// Lists and suggestions send `summary`; details does not.
  final String? summary;

  @JsonKey(name: 'description_full')
  final String? descriptionFull;

  @JsonKey(name: 'large_cover_image')
  final String? largeCoverImage;

  @JsonKey(name: 'medium_cover_image')
  final String? mediumCoverImage;

  @JsonKey(name: 'small_cover_image')
  final String? smallCoverImage;

  @JsonKey(name: 'background_image')
  final String? backgroundImage;

  @JsonKey(name: 'large_screenshot_image1')
  final String? largeScreenshotImage1;

  @JsonKey(name: 'large_screenshot_image2')
  final String? largeScreenshotImage2;

  @JsonKey(name: 'large_screenshot_image3')
  final String? largeScreenshotImage3;

  @JsonKey(name: 'medium_screenshot_image1')
  final String? mediumScreenshotImage1;

  @JsonKey(name: 'medium_screenshot_image2')
  final String? mediumScreenshotImage2;

  @JsonKey(name: 'medium_screenshot_image3')
  final String? mediumScreenshotImage3;

  // Cast
  /// Details only (with `with_cast=true`), and missing for some movies.
  @JsonKey(defaultValue: <CastModel>[])
  final List<CastModel> cast;

  Map<String, dynamic> toJson() => _$MovieModelToJson(this);

  /// Converts to the domain entity the UI uses.
  Movie toEntity() {
    final screenshots = [
      _nonEmpty(largeScreenshotImage1) ?? _nonEmpty(mediumScreenshotImage1),
      _nonEmpty(largeScreenshotImage2) ?? _nonEmpty(mediumScreenshotImage2),
      _nonEmpty(largeScreenshotImage3) ?? _nonEmpty(mediumScreenshotImage3),
    ];

    return Movie(
      id: id,
      title: title,
      year: year,

      posterUrl:
          _nonEmpty(largeCoverImage) ??
          _nonEmpty(mediumCoverImage) ??
          _nonEmpty(smallCoverImage) ??
          '',
      backdropUrl: _nonEmpty(backgroundImage),
      rating: rating,
      runtimeMinutes: runtimeMinutes,
      likes: likes,
      genres: genres,
      summary: _nonEmpty(summary) ?? _nonEmpty(descriptionFull) ?? '',
      // `?x` adds x only when it is not null.
      screenshots: [for (final url in screenshots) ?url],
      cast: [for (final person in cast) person.toEntity()],
    );
  }

  /// `null` for null, empty or blank text; otherwise the text itself.
  static String? _nonEmpty(String? value) =>
      (value == null || value.trim().isEmpty) ? null : value;
}
