class OnlineArtist {
  final String id;
  final String name;
  final String subtitle;
  final String? imageUrl;
  final String? token;

  const OnlineArtist({
    required this.id,
    required this.name,
    required this.subtitle,
    this.imageUrl,
    this.token,
  });
}