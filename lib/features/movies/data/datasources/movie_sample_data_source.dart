import 'package:movie/features/movies/data/datasources/movie_data_source.dart';
import 'package:movie/features/movies/domain/entities/cast.dart';
import 'package:movie/features/movies/domain/entities/movie.dart';

/// Local, offline implementation of [MovieDataSource] with fixed sample
/// movies.
///
/// The app uses `MovieRemoteDataSource` (YTS API), wired by
/// `AppDependencies.remote()`. This class is the DEFAULT of
/// `AppDependencies()`, which the widget and cubit tests use: they run the
/// real repository, use cases, cubits and screens without any network.
/// Keep it; deleting it would break those tests.
///
/// - Posters/backdrops: real TMDB image URLs (verified to load).
/// - Cast photos: random placeholder portraits from i.pravatar.cc - they are
///   NOT the real actors.
/// - Ratings, runtimes and likes are approximate sample values.
class MovieSampleDataSource implements MovieDataSource {
  const MovieSampleDataSource();

  static const String _poster = 'https://image.tmdb.org/t/p/w500';
  static const String _backdrop = 'https://image.tmdb.org/t/p/w780';

  static List<Cast> _cast(List<List<String>> people, int photoSeed) {
    return [
      for (var i = 0; i < people.length; i++)
        Cast(
          name: people[i][0],
          character: people[i][1],
          imageUrl: 'https://i.pravatar.cc/150?img=${(photoSeed + i) % 70 + 1}',
        ),
    ];
  }

  static Movie _movie({
    required int id,
    required String title,
    required int year,
    required String posterPath,
    String? backdropPath,
    required double rating,
    required int runtime,
    required int likes,
    required List<String> genres,
    required String summary,
    required List<List<String>> cast,
  }) {
    final poster = '$_poster/$posterPath.jpg';
    final wide = '$_backdrop/$posterPath.jpg';
    final backdrop = backdropPath == null
        ? null
        : '$_backdrop/$backdropPath.jpg';
    return Movie(
      id: id,
      title: title,
      year: year,
      posterUrl: poster,
      backdropUrl: backdrop,
      rating: rating,
      runtimeMinutes: runtime,
      likes: likes,
      genres: genres,
      summary: summary,
      // Placeholder screenshots: the backdrop (if we have one) + the poster.
      // The Screenshots section crops each one differently.
      screenshots: [?backdrop, wide, wide],
      cast: _cast(cast, id * 3),
    );
  }

  /// The sample catalogue (public so tests can pick known movies).
  static final List<Movie> movies = [
    _movie(
      id: 1,
      title: 'Avengers: Endgame',
      year: 2019,
      posterPath: 'or06FN3Dka5tukK1e9sl16pB3iy',
      backdropPath: '7RyHsO4yDXtBv1zUU3mTpHeQ0d5',
      rating: 8.4,
      runtime: 181,
      likes: 15,
      genres: ['Action', 'Adventure', 'Sci-Fi'],
      summary:
          'After the devastating events of Infinity War, the universe is in ruins. '
          'With the help of their remaining allies, the Avengers assemble once more '
          'to reverse Thanos\' actions and restore balance to the universe.',
      cast: [
        ['Robert Downey Jr.', 'Tony Stark'],
        ['Chris Evans', 'Steve Rogers'],
        ['Scarlett Johansson', 'Natasha Romanoff'],
      ],
    ),
    _movie(
      id: 2,
      title: 'Oppenheimer',
      year: 2023,
      posterPath: '8Gxv8gSFCU0XGDykEGv7zR1n2ua',
      backdropPath: 'fm6KqXpk3M2HVveHwCrBSSBaO0V',
      rating: 8.3,
      runtime: 180,
      likes: 22,
      genres: ['Biography', 'Drama', 'History'],
      summary:
          'The story of J. Robert Oppenheimer and his role in the development of '
          'the atomic bomb during World War II, and the consequences that followed.',
      cast: [
        ['Cillian Murphy', 'J. Robert Oppenheimer'],
        ['Emily Blunt', 'Kitty Oppenheimer'],
        ['Robert Downey Jr.', 'Lewis Strauss'],
      ],
    ),
    _movie(
      id: 3,
      title: 'Bad Boys for Life',
      year: 2020,
      posterPath: 'y95lQLnuNKdPAzw9F9Ab8kJ80c3',
      rating: 6.5,
      runtime: 124,
      likes: 9,
      genres: ['Action', 'Comedy', 'Crime'],
      summary:
          'Miami detectives Mike Lowrey and Marcus Burnett reunite for one last '
          'ride when a dangerous figure from Mike\'s past comes back for revenge.',
      cast: [
        ['Will Smith', 'Mike Lowrey'],
        ['Martin Lawrence', 'Marcus Burnett'],
        ['Vanessa Hudgens', 'Kelly'],
      ],
    ),
    _movie(
      id: 4,
      title: 'Dune',
      year: 2021,
      posterPath: 'd5NXSklXo0qyIYkgV94XAgMIckC',
      backdropPath: 'jYEW5xZkZk2WTrdbMGAPFuBqbDc',
      rating: 8.0,
      runtime: 155,
      likes: 18,
      genres: ['Action', 'Adventure', 'Sci-Fi'],
      summary:
          'Paul Atreides, a brilliant young man, travels to the most dangerous '
          'planet in the universe to secure the future of his family and his people.',
      cast: [
        ['Timothée Chalamet', 'Paul Atreides'],
        ['Rebecca Ferguson', 'Lady Jessica'],
        ['Zendaya', 'Chani'],
      ],
    ),
    _movie(
      id: 5,
      title: '1917',
      year: 2019,
      posterPath: 'iZf0KyrE25z1sage4SYFLCCrMi9',
      rating: 8.2,
      runtime: 119,
      likes: 12,
      genres: ['Drama', 'War', 'History'],
      summary:
          'Two young British soldiers are given an impossible mission: cross enemy '
          'territory to deliver a message that could save 1,600 men.',
      cast: [
        ['George MacKay', 'Schofield'],
        ['Dean-Charles Chapman', 'Blake'],
        ['Mark Strong', 'Captain Smith'],
      ],
    ),
    _movie(
      id: 6,
      title: 'The Dark Knight',
      year: 2008,
      posterPath: 'qJ2tW6WMUDux911r6m7haRef0WH',
      backdropPath: 'nMKdUUepR0i5zn0y1T4CsSB5chy',
      rating: 9.0,
      runtime: 152,
      likes: 30,
      genres: ['Action', 'Crime', 'Drama'],
      summary:
          'Batman raises the stakes in his war on crime, but soon finds himself '
          'facing a criminal mastermind known as the Joker who wants to plunge '
          'Gotham City into anarchy.',
      cast: [
        ['Christian Bale', 'Bruce Wayne'],
        ['Heath Ledger', 'Joker'],
        ['Gary Oldman', 'James Gordon'],
      ],
    ),
    _movie(
      id: 7,
      title: 'Inception',
      year: 2010,
      posterPath: '9gk7adHYeDvHkCSEqAvQNLV5Uge',
      backdropPath: 's3TBrRGB1iav7gFOCNx3H31MoES',
      rating: 8.8,
      runtime: 148,
      likes: 25,
      genres: ['Action', 'Sci-Fi', 'Thriller'],
      summary:
          'A skilled thief who steals secrets from deep within the subconscious is '
          'offered a chance to have his past erased - if he can plant an idea in '
          'a target\'s mind.',
      cast: [
        ['Leonardo DiCaprio', 'Cobb'],
        ['Joseph Gordon-Levitt', 'Arthur'],
        ['Elliot Page', 'Ariadne'],
      ],
    ),
    _movie(
      id: 8,
      title: 'Interstellar',
      year: 2014,
      posterPath: 'gEU2QniE6E77NI6lCU6MxlNBvIx',
      backdropPath: 'xJHokMbljvjADYdit5fK5VQsXEG',
      rating: 8.7,
      runtime: 169,
      likes: 27,
      genres: ['Adventure', 'Drama', 'Sci-Fi'],
      summary:
          'With Earth becoming uninhabitable, a team of explorers travels through '
          'a wormhole in space in an attempt to ensure humanity\'s survival.',
      cast: [
        ['Matthew McConaughey', 'Cooper'],
        ['Anne Hathaway', 'Brand'],
        ['Jessica Chastain', 'Murph'],
      ],
    ),
    _movie(
      id: 9,
      title: 'Joker',
      year: 2019,
      posterPath: 'udDclJoHjfjb8Ekgsd4FDteOkCU',
      rating: 8.4,
      runtime: 122,
      likes: 20,
      genres: ['Crime', 'Drama', 'Thriller'],
      summary:
          'A failed comedian, ignored by society, slowly descends into madness and '
          'becomes a symbol of chaos in Gotham City.',
      cast: [
        ['Joaquin Phoenix', 'Arthur Fleck'],
        ['Robert De Niro', 'Murray Franklin'],
        ['Zazie Beetz', 'Sophie'],
      ],
    ),
    _movie(
      id: 10,
      title: 'Fight Club',
      year: 1999,
      posterPath: 'pB8BM7pdSp6B6Ih7QZ4DrQ3PmJK',
      rating: 8.8,
      runtime: 139,
      likes: 19,
      genres: ['Drama', 'Thriller'],
      summary:
          'An insomniac office worker and a careless soap maker form an underground '
          'fight club that evolves into something much, much more.',
      cast: [
        ['Brad Pitt', 'Tyler Durden'],
        ['Edward Norton', 'The Narrator'],
        ['Helena Bonham Carter', 'Marla Singer'],
      ],
    ),
    _movie(
      id: 11,
      title: 'Pulp Fiction',
      year: 1994,
      posterPath: 'd5iIlFn5s0ImszYzBPb8JPIfbXD',
      rating: 8.9,
      runtime: 154,
      likes: 21,
      genres: ['Crime', 'Drama'],
      summary:
          'The lives of two mob hitmen, a boxer, a gangster and his wife intertwine '
          'in four tales of violence and redemption.',
      cast: [
        ['John Travolta', 'Vincent Vega'],
        ['Samuel L. Jackson', 'Jules Winnfield'],
        ['Uma Thurman', 'Mia Wallace'],
      ],
    ),
    _movie(
      id: 12,
      title: 'The Godfather',
      year: 1972,
      posterPath: '3bhkrj58Vtu7enYsRolD1fZdja1',
      rating: 9.2,
      runtime: 175,
      likes: 33,
      genres: ['Crime', 'Drama'],
      summary:
          'The aging patriarch of an organized crime dynasty transfers control of '
          'his empire to his reluctant youngest son.',
      cast: [
        ['Marlon Brando', 'Vito Corleone'],
        ['Al Pacino', 'Michael Corleone'],
        ['James Caan', 'Sonny Corleone'],
      ],
    ),
    _movie(
      id: 13,
      title: 'The Shawshank Redemption',
      year: 1994,
      posterPath: '9cqNxx0GxF0bflZmeSMuL5tnGzr',
      rating: 9.3,
      runtime: 142,
      likes: 35,
      genres: ['Drama'],
      summary:
          'Two imprisoned men bond over a number of years, finding solace and '
          'eventual redemption through acts of common decency.',
      cast: [
        ['Tim Robbins', 'Andy Dufresne'],
        ['Morgan Freeman', 'Ellis Redding'],
        ['Bob Gunton', 'Warden Norton'],
      ],
    ),
    _movie(
      id: 14,
      title: 'The Matrix',
      year: 1999,
      posterPath: 'f89U3ADr1oiB1s9GkdPOEpXUk5H',
      rating: 8.7,
      runtime: 136,
      likes: 24,
      genres: ['Action', 'Sci-Fi'],
      summary:
          'A computer hacker learns from mysterious rebels about the true nature '
          'of his reality and his role in the war against its controllers.',
      cast: [
        ['Keanu Reeves', 'Neo'],
        ['Laurence Fishburne', 'Morpheus'],
        ['Carrie-Anne Moss', 'Trinity'],
      ],
    ),
    _movie(
      id: 15,
      title: 'John Wick',
      year: 2014,
      posterPath: 'fZPSd91yGE9fCcCe6OoQr6E3Bev',
      rating: 7.4,
      runtime: 101,
      likes: 16,
      genres: ['Action', 'Thriller', 'Crime'],
      summary:
          'An ex-hitman comes out of retirement to track down the gangsters who '
          'took everything from him.',
      cast: [
        ['Keanu Reeves', 'John Wick'],
        ['Michael Nyqvist', 'Viggo Tarasov'],
        ['Alfie Allen', 'Iosef Tarasov'],
      ],
    ),
    _movie(
      id: 16,
      title: 'Mad Max: Fury Road',
      year: 2015,
      posterPath: '8tZYtuWezp8JbcsvHYO0O46tFbo',
      rating: 8.1,
      runtime: 120,
      likes: 17,
      genres: ['Action', 'Adventure', 'Sci-Fi'],
      summary:
          'In a post-apocalyptic wasteland, a woman rebels against a tyrannical '
          'ruler in search of her homeland with the help of a drifter named Max.',
      cast: [
        ['Tom Hardy', 'Max Rockatansky'],
        ['Charlize Theron', 'Furiosa'],
        ['Nicholas Hoult', 'Nux'],
      ],
    ),
    _movie(
      id: 17,
      title: 'Spider-Man: No Way Home',
      year: 2021,
      posterPath: '1g0dhYtq4irTY1GPXvft6k4YLjm',
      rating: 8.2,
      runtime: 148,
      likes: 23,
      genres: ['Action', 'Adventure', 'Sci-Fi'],
      summary:
          'With Spider-Man\'s identity revealed, Peter asks Doctor Strange for help. '
          'When a spell goes wrong, dangerous foes from other worlds start to appear.',
      cast: [
        ['Tom Holland', 'Peter Parker'],
        ['Zendaya', 'MJ'],
        ['Benedict Cumberbatch', 'Doctor Strange'],
      ],
    ),
    _movie(
      id: 18,
      title: 'Avatar',
      year: 2009,
      posterPath: 'kyeqWdyUXW608qlYkRqosgbbJyK',
      rating: 7.9,
      runtime: 162,
      likes: 14,
      genres: ['Action', 'Adventure', 'Sci-Fi'],
      summary:
          'A paraplegic Marine dispatched to the moon Pandora on a unique mission '
          'becomes torn between following orders and protecting the world he '
          'feels is his home.',
      cast: [
        ['Sam Worthington', 'Jake Sully'],
        ['Zoe Saldaña', 'Neytiri'],
        ['Sigourney Weaver', 'Dr. Grace Augustine'],
      ],
    ),
    _movie(
      id: 19,
      title: 'Gladiator',
      year: 2000,
      posterPath: 'ty8TGRuvJLPUmAR1H1nRIsgwvim',
      rating: 8.5,
      runtime: 155,
      likes: 20,
      genres: ['Action', 'Adventure', 'Drama', 'History'],
      summary:
          'A former Roman general sets out to exact vengeance against the corrupt '
          'emperor who murdered his family and sent him into slavery.',
      cast: [
        ['Russell Crowe', 'Maximus'],
        ['Joaquin Phoenix', 'Commodus'],
        ['Connie Nielsen', 'Lucilla'],
      ],
    ),
    _movie(
      id: 20,
      title: 'Spider-Man: Into the Spider-Verse',
      year: 2018,
      posterPath: 'iiZZdoQBEYBv6id8su7ImL0oCbD',
      rating: 8.4,
      runtime: 117,
      likes: 19,
      genres: ['Animation', 'Action', 'Adventure'],
      summary:
          'Teen Miles Morales becomes the Spider-Man of his universe and must join '
          'with five spider-powered individuals from other dimensions to stop a '
          'threat for all realities.',
      cast: [
        ['Shameik Moore', 'Miles Morales'],
        ['Jake Johnson', 'Peter B. Parker'],
        ['Hailee Steinfeld', 'Gwen Stacy'],
      ],
    ),
    _movie(
      id: 21,
      title: 'Coco',
      year: 2017,
      posterPath: 'gGEsBPAijhVUFoiNpgZXqRVWJt2',
      rating: 8.4,
      runtime: 105,
      likes: 18,
      genres: ['Animation', 'Adventure', 'Comedy'],
      summary:
          'Aspiring musician Miguel enters the Land of the Dead to find his '
          'great-great-grandfather, a legendary singer.',
      cast: [
        ['Anthony Gonzalez', 'Miguel'],
        ['Gael García Bernal', 'Héctor'],
        ['Benjamin Bratt', 'Ernesto de la Cruz'],
      ],
    ),
    _movie(
      id: 22,
      title: 'Toy Story',
      year: 1995,
      posterPath: 'uXDfjJbdP4ijW5hWSBrPrlKpxab',
      rating: 8.3,
      runtime: 81,
      likes: 16,
      genres: ['Animation', 'Adventure', 'Comedy'],
      summary:
          'A cowboy doll is profoundly threatened and jealous when a new spaceman '
          'action figure supplants him as top toy in a boy\'s bedroom.',
      cast: [
        ['Tom Hanks', 'Woody'],
        ['Tim Allen', 'Buzz Lightyear'],
        ['Don Rickles', 'Mr. Potato Head'],
      ],
    ),
    _movie(
      id: 23,
      title: 'Inside Out 2',
      year: 2024,
      posterPath: 'vpnVM9B6NMmQpWeZvzLvDESb2QY',
      rating: 7.6,
      runtime: 96,
      likes: 13,
      genres: ['Animation', 'Comedy', 'Adventure'],
      summary:
          'Teenager Riley\'s mind headquarters is undergoing a sudden demolition to '
          'make room for something entirely unexpected: new Emotions!',
      cast: [
        ['Amy Poehler', 'Joy'],
        ['Maya Hawke', 'Anxiety'],
        ['Kensington Tallman', 'Riley'],
      ],
    ),
  ];

  // ---- MovieDataSource implementation -----------------------------------
  // `async` makes these behave like real network calls (they return a
  // Future), so the layers above are already written for the API.

  @override
  Future<List<Movie>> getMovies({required int limit, int page = 1}) async =>
      _page(movies, page: page, size: limit);

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1}) async {
    final q = query.trim().toLowerCase();
    final matches = movies.where((m) => m.title.toLowerCase().contains(q));
    return _page(matches, page: page, size: MovieDataSource.pageSize);
  }

  @override
  Future<Movie> getMovieDetails(int movieId) async {
    return movies.firstWhere(
      (m) => m.id == movieId,
      orElse: () => throw StateError('Movie $movieId not found'),
    );
  }

  @override
  Future<List<Movie>> getSimilarMovies(
    int movieId, {
    required int limit,
  }) async {
    final movie = await getMovieDetails(movieId);
    return movies
        .where((m) => m != movie && m.genres.any(movie.genres.contains))
        .take(limit)
        .toList();
  }

  @override
  Future<List<Movie>> getMoviesByGenre(String genre, {int page = 1}) async =>
      _page(
        movies.where((m) => m.genres.contains(genre)),
        page: page,
        size: MovieDataSource.pageSize,
      );

  /// One page of [items], like the API: page 1 = items 0..size-1,
  /// page 2 = items size..2*size-1, ... A page after the end is empty.
  static List<Movie> _page(
    Iterable<Movie> items, {
    required int page,
    required int size,
  }) {
    if (page < 1) throw ArgumentError.value(page, 'page', 'must be >= 1');
    return items.skip((page - 1) * size).take(size).toList();
  }
}
