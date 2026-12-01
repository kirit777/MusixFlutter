import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../screens/playlists_tab.dart';
import '../screens/ringtone_cutter_screen.dart';
import '../theme/app_theme.dart';
import 'playing_visualizer.dart';
import 'song_artwork.dart';

class SongTile extends StatelessWidget {
  final SongItem song;
  final VoidCallback onTap;
  final VoidCallback? onRemoveFromPlaylist;

  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.onRemoveFromPlaylist,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final isCurrent = provider.currentSong?.id == song.id;
    final isPlaying = isCurrent && provider.player.playing;
    final isFav = provider.isFavorite(song.id);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: isCurrent ? AppTheme.bgElevated : AppTheme.bgCard.withOpacity(0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrent
              ? AppTheme.purplePrimary.withOpacity(0.65)
              : Colors.white.withOpacity(0.05),
          width: 1,
        ),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        leading: Stack(
          alignment: Alignment.center,
          children: [
            SongArtwork(song: song, size: 50, borderRadius: 12),
            if (isCurrent)
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: PlayingVisualizer(isPlaying: isPlaying),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isCurrent ? AppTheme.purpleGlow : AppTheme.textPrimary,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
            if (song.isOnline) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.purplePrimary.withOpacity(0.24),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppTheme.purpleGlow.withOpacity(0.45),
                    width: 0.8,
                  ),
                ),
                child: const Text(
                  'INDIA',
                  style: TextStyle(
                    color: AppTheme.purpleGlow,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                song.formattedDuration,
                style: TextStyle(
                  color: AppTheme.textSecondary.withOpacity(0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: () => provider.toggleFavorite(song),
              visualDensity: VisualDensity.compact,
              icon: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? AppTheme.purpleGlow : AppTheme.textSecondary,
                size: 20,
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert_rounded,
                color: AppTheme.textSecondary,
                size: 20,
              ),
              color: AppTheme.bgElevated,
              onSelected: (value) {
                if (value == 'playlist') {
                  showAddToPlaylistSheet(context, song);
                } else if (value == 'ringtone' && !song.isOnline) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RingtoneCutterScreen(song: song),
                    ),
                  );
                } else if (value == 'remove' && onRemoveFromPlaylist != null) {
                  onRemoveFromPlaylist!();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'playlist',
                  child: Row(
                    children: [
                      Icon(Icons.playlist_add_rounded, color: AppTheme.purpleGlow, size: 20),
                      SizedBox(width: 10),
                      Text('Add to Playlist', style: TextStyle(color: AppTheme.textPrimary)),
                    ],
                  ),
                ),
                if (!song.isOnline)
                  const PopupMenuItem(
                    value: 'ringtone',
                    child: Row(
                      children: [
                        Icon(Icons.content_cut_rounded, color: AppTheme.purpleGlow, size: 19),
                        SizedBox(width: 10),
                        Text('Cut Ringtone', style: TextStyle(color: AppTheme.textPrimary)),
                      ],
                    ),
                  ),
                if (onRemoveFromPlaylist != null)
                  const PopupMenuItem(
                    value: 'remove',
                    child: Row(
                      children: [
                        Icon(Icons.remove_circle_outline_rounded, color: Colors.redAccent, size: 19),
                        SizedBox(width: 10),
                        Text('Remove from Playlist', style: TextStyle(color: Colors.redAccent)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}