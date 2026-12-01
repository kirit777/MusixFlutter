class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({
    required this.timestamp,
    required this.text,
  });
}

class LyricsData {
  final List<LyricLine> lines;
  final bool isSynced;
  final String source;

  const LyricsData({
    required this.lines,
    required this.isSynced,
    required this.source,
  });

  bool get isEmpty => lines.isEmpty;
}