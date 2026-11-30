/// Content of onboarding pages 2-6 (page 1 is the poster-collage intro).
class OnboardingItem {
  const OnboardingItem({
    required this.imageUrl,
    required this.title,
    this.description,
  });

  final String imageUrl;
  final String title;
  final String? description;
}

class OnboardingData {
  OnboardingData._();

  static const intro = (
    title: 'Find Your Next\nFavorite Movie Here',
    description:
        'Get access to a huge library of movies to suit all tastes. You will surely like it.',
  );

  /// Posters for the tilted collage on the intro page. Static marketing
  /// content of this screen - deliberately NOT loaded from the movies data,
  /// so onboarding works even before any API call.
  static const List<String> collagePosters = [
    '$_collage/or06FN3Dka5tukK1e9sl16pB3iy.jpg',
    '$_collage/8Gxv8gSFCU0XGDykEGv7zR1n2ua.jpg',
    '$_collage/y95lQLnuNKdPAzw9F9Ab8kJ80c3.jpg',
    '$_collage/d5NXSklXo0qyIYkgV94XAgMIckC.jpg',
    '$_collage/iZf0KyrE25z1sage4SYFLCCrMi9.jpg',
    '$_collage/qJ2tW6WMUDux911r6m7haRef0WH.jpg',
    '$_collage/9gk7adHYeDvHkCSEqAvQNLV5Uge.jpg',
    '$_collage/gEU2QniE6E77NI6lCU6MxlNBvIx.jpg',
    '$_collage/udDclJoHjfjb8Ekgsd4FDteOkCU.jpg',
    '$_collage/pB8BM7pdSp6B6Ih7QZ4DrQ3PmJK.jpg',
    '$_collage/d5iIlFn5s0ImszYzBPb8JPIfbXD.jpg',
    '$_collage/3bhkrj58Vtu7enYsRolD1fZdja1.jpg',
    '$_collage/9cqNxx0GxF0bflZmeSMuL5tnGzr.jpg',
    '$_collage/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg',
    '$_collage/fZPSd91yGE9fCcCe6OoQr6E3Bev.jpg',
    '$_collage/8tZYtuWezp8JbcsvHYO0O46tFbo.jpg',
    '$_collage/1g0dhYtq4irTY1GPXvft6k4YLjm.jpg',
    '$_collage/kyeqWdyUXW608qlYkRqosgbbJyK.jpg',
    '$_collage/ty8TGRuvJLPUmAR1H1nRIsgwvim.jpg',
    '$_collage/iiZZdoQBEYBv6id8su7ImL0oCbD.jpg',
    '$_collage/gGEsBPAijhVUFoiNpgZXqRVWJt2.jpg',
    '$_collage/uXDfjJbdP4ijW5hWSBrPrlKpxab.jpg',
    '$_collage/vpnVM9B6NMmQpWeZvzLvDESb2QY.jpg',
  ];

  /// Collage tiles are about 120 logical px wide (about 330 physical px on a
  /// typical phone), so TMDB's 342 px width is enough: half the download
  /// and decoded memory of the 500 px version, same look.
  static const String _collage = 'https://image.tmdb.org/t/p/w342';

  static const String _poster = 'https://image.tmdb.org/t/p/w780';

  static const List<OnboardingItem> pages = [
    OnboardingItem(
      imageUrl: '$_poster/or06FN3Dka5tukK1e9sl16pB3iy.jpg', // Avengers
      title: 'Discover Movies',
      description:
          'Explore a vast collection of movies in all qualities and genres. '
          'Find your next favorite film with ease.',
    ),
    OnboardingItem(
      imageUrl: '$_poster/8Gxv8gSFCU0XGDykEGv7zR1n2ua.jpg', // Oppenheimer
      title: 'Explore All Genres',
      description:
          'Discover movies from every genre, in all available qualities. '
          'Find something new and exciting to watch every day.',
    ),
    OnboardingItem(
      imageUrl: '$_poster/y95lQLnuNKdPAzw9F9Ab8kJ80c3.jpg', // Bad Boys
      title: 'Create Watchlists',
      description:
          'Save movies to your watchlist to keep track of what you want to '
          'watch next. Enjoy films in various qualities and genres.',
    ),
    OnboardingItem(
      imageUrl: '$_poster/udDclJoHjfjb8Ekgsd4FDteOkCU.jpg', // Joker
      title: 'Rate, Review, and Learn',
      description:
          'Share your thoughts on the movies you\'ve watched. Dive deep into film '
          'details and help others discover great movies with your reviews.',
    ),
    OnboardingItem(
      imageUrl: '$_poster/iZf0KyrE25z1sage4SYFLCCrMi9.jpg', // 1917
      title: 'Start Watching Now',
    ),
  ];

  /// Every image the onboarding pages show (all network images), in the
  /// order they appear. Splash preloads exactly these, nothing else.
  static List<String> get imageUrls => [
    ...collagePosters,
    for (final page in pages) page.imageUrl,
  ];
}
