import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';

class SongArtwork extends StatelessWidget {
  final SongItem song;
  final double size;
  final double borderRadius;
  final double iconSize;

  const SongArtwork({
    super.key,
    required this.song,
    this.size = 50,
    this.borderRadius = 12,
    this.iconSize = 26,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AudioProvider>();

    Widget fallback() {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: AppTheme.cardGradient,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Icon(
          Icons.music_note_rounded,
          color: AppTheme.purpleGlow,
          size: iconSize,
        ),
      );
    }

    if (song.isOnline && song.artworkUrl != null && song.artworkUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          song.artworkUrl!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback(),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: QueryArtworkWidget(
        controller: provider.audioQuery,
        id: song.id,
        type: ArtworkType.AUDIO,
        artworkWidth: size,
        artworkHeight: size,
        artworkFit: BoxFit.cover,
        nullArtworkWidget: fallback(),
      ),
    );
  }
}