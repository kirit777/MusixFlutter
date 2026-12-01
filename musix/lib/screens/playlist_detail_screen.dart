import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

    List<SongItem> songs = smartSongs ?? [];
    if (userPlaylistId != null) {
      final matching = provider.playlists.where((p) => p.id == userPlaylistId);
      if (matching.isNotEmpty) {
        songs = provider.getSongsForPlaylist(matching.first);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (userPlaylistId != null)
            IconButton(
              onPressed: () => _openMultiSongPicker(context, provider, userPlaylistId!),
              tooltip: 'Add Songs',
              icon: const Icon(Icons.playlist_add_rounded, color: AppTheme.purpleGlow),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            padding: const EdgeInsets.all(16),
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
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.queue_music_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$subtitle • ${songs.length} tracks',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 13,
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
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'No tracks in this playlist yet.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                        if (userPlaylistId != null) ...[
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _openMultiSongPicker(
                              context,
                              provider,
                              userPlaylistId!,
                            ),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Select Songs to Add'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.purplePrimary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 90),
                    itemCount: songs.length,
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      return SongTile(
                        song: song,
                        onTap: () => provider.playSongs(songs, initialIndex: index),
                        onRemoveFromPlaylist: userPlaylistId != null
                            ? () => provider.removeSongFromPlaylist(
                                  userPlaylistId!,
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

  void _openMultiSongPicker(
    BuildContext context,
    AudioProvider provider,
    String playlistId,
  ) {
    final all = provider.allSongs;
    final selectedIds = <int>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.78,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Select Songs (${selectedIds.length})',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        ElevatedButton(
                          onPressed: selectedIds.isEmpty
                              ? null
                              : () async {
                                  await provider.addSongsToPlaylist(
                                    playlistId,
                                    selectedIds.toList(),
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.purplePrimary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Add Selected'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: all.length,
                      itemBuilder: (_, idx) {
                        final s = all[idx];
                        final checked = selectedIds.contains(s.id);
                        return CheckboxListTile(
                          value: checked,
                          activeColor: AppTheme.purplePrimary,
                          title: Text(
                            s.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppTheme.textPrimary),
                          ),
                          subtitle: Text(
                            s.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                selectedIds.add(s.id);
                              } else {
                                selectedIds.remove(s.id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}