import 'package:movie/features/movies/domain/entities/cast.dart';

/// A movie as the UI needs it.
///
/// The fields mirror what the YTS API returns (rating, runtime, likes,
/// screenshots, cast...), so when we add the API later we only need a
/// `Movie.fromJson` factory - the screens will not change.
class Movie {
  const Movie({
    required this.id,
    required this.title,
    required this.year,
    required this.posterUrl,
    required this.rating,
    required this.runtimeMinutes,
    required this.likes,
    required this.genres,
    required this.summary,
    this.backdropUrl,
    this.screenshots = const [],
    this.cast = const [],
  });

  final int id;
  final String title;
  final int year;
  final String posterUrl;
  final String? backdropUrl;
  final double rating;
  final int runtimeMinutes;
  final int likes;
  final List<String> genres;
  final String summary;
  final List<String> screenshots;
  final List<Cast> cast;

  // Two movies are "equal" when they have the same id. This makes
  // `list.contains(movie)` work for the watch list.
  @override
  bool operator ==(Object other) => other is Movie && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
