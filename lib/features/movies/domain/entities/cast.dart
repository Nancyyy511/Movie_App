/// One actor in a movie's cast list.
class Cast {
  const Cast({
    required this.name,
    required this.character,
    required this.imageUrl,
  });

  final String name;
  final String character;
  final String imageUrl;
}
