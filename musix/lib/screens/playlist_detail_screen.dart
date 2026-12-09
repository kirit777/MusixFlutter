import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/playlist_model.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

class PlaylistDetailScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Color> gradientColors;
  final String? userPlaylistId;
  final List<SongItem>? smartSongs;

  const PlaylistDetailScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.gradientColors,
    this.userPlaylistId,
    this.smartSongs,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();

    UserPlaylist? userPlaylist;
    if (userPlaylistId != null) {
      final idx = provider.playlists.indexWhere((p) => p.id == userPlaylistId);
      if (idx >= 0) {
        userPlaylist = provider.playlists[idx];
      }
    }

    final songs = userPlaylist != null
        ? provider.getSongsForPlaylist(userPlaylist)
        : (smartSongs ?? const <SongItem>[]);

    return Scaffold(
      appBar: AppBar(
        title: Text(userPlaylist?.name ?? title),
        actions: [
          if (userPlaylist != null)
            IconButton(
              tooltip: 'Share Playlist',
              icon: const Icon(Icons.share_rounded, color: AppTheme.purpleGlow),
              onPressed: () {
                final onlineCount = songs.where((s) => s.isOnline).length;
                if (onlineCount == 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Add Streaming songs to this playlist to share playable tracks with friends.',
                      ),
                      backgroundColor: AppTheme.bgElevated,
                    ),
                  );
                  return;
                }
                provider.sharePlaylist(userPlaylist!);
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradientColors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.queue_music_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userPlaylist?.name ?? title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$subtitle • ${songs.length} songs',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: songs.isEmpty
                                ? null
                                : () => provider.playSongs(songs, initialIndex: 0),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text('Play All'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.bgDark,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: songs.isEmpty
                                ? null
                                : () => provider.playSongs(
                                      songs,
                                      initialIndex: 0,
                                      shuffle: true,
                                    ),
                            icon: const Icon(Icons.shuffle_rounded, size: 16),
                            label: const Text('Shuffle'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: songs.isEmpty
                ? const Center(
                    child: Text(
                      'No songs in this playlist yet.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 95),
                    itemCount: songs.length,
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      return SongTile(
                        song: song,
                        onTap: () => provider.playSongs(
                          songs,
                          initialIndex: index,
                        ),
                        onRemoveFromPlaylist: userPlaylist != null
                            ? () => provider.removeSongFromPlaylist(
                                  userPlaylist!.id,
                                  song.id,
                                )
                            : null,
                      );
                    },
                  ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}