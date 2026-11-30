// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'movie_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MovieModel _$MovieModelFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['id', 'title', 'year'],
    disallowNullValues: const ['id', 'title', 'year'],
  );
  return MovieModel(
    id: (json['id'] as num).toInt(),
    title: json['title'] as String,
    year: (json['year'] as num).toInt(),
    rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
    runtimeMinutes: (json['runtime'] as num?)?.toInt() ?? 0,
    likes: (json['like_count'] as num?)?.toInt() ?? 0,
    genres:
        (json['genres'] as List<dynamic>?)?.map((e) => e as String).toList() ??
        [],
    cast:
        (json['cast'] as List<dynamic>?)
            ?.map((e) => CastModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
    summary: json['summary'] as String?,
    descriptionFull: json['description_full'] as String?,
    largeCoverImage: json['large_cover_image'] as String?,
    mediumCoverImage: json['medium_cover_image'] as String?,
    smallCoverImage: json['small_cover_image'] as String?,
    backgroundImage: json['background_image'] as String?,
    largeScreenshotImage1: json['large_screenshot_image1'] as String?,
    largeScreenshotImage2: json['large_screenshot_image2'] as String?,
    largeScreenshotImage3: json['large_screenshot_image3'] as String?,
    mediumScreenshotImage1: json['medium_screenshot_image1'] as String?,
    mediumScreenshotImage2: json['medium_screenshot_image2'] as String?,
    mediumScreenshotImage3: json['medium_screenshot_image3'] as String?,
  );
}

Map<String, dynamic> _$MovieModelToJson(MovieModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'year': instance.year,
      'rating': instance.rating,
      'runtime': instance.runtimeMinutes,
      'like_count': instance.likes,
      'genres': instance.genres,
      'summary': instance.summary,
      'description_full': instance.descriptionFull,
      'large_cover_image': instance.largeCoverImage,
      'medium_cover_image': instance.mediumCoverImage,
      'small_cover_image': instance.smallCoverImage,
      'background_image': instance.backgroundImage,
      'large_screenshot_image1': instance.largeScreenshotImage1,
      'large_screenshot_image2': instance.largeScreenshotImage2,
      'large_screenshot_image3': instance.largeScreenshotImage3,
      'medium_screenshot_image1': instance.mediumScreenshotImage1,
      'medium_screenshot_image2': instance.mediumScreenshotImage2,
      'medium_screenshot_image3': instance.mediumScreenshotImage3,
      'cast': instance.cast.map((e) => e.toJson()).toList(),
    };
