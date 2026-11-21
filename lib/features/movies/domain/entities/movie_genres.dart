/// The genres the app lets users browse (order = Browse tab order in Figma).
///
/// A domain rule, not UI: the same list is valid for the sample data and for
/// the YTS API (which filters by these genre names).
class MovieGenres {
  MovieGenres._();

  static const List<String> all = [
    'Action',
    'Adventure',
    'Animation',
    'Biography',
    'Comedy',
    'Crime',
    'Drama',
    'History',
    'Sci-Fi',
    'Thriller',
    'War',
  ];
}
