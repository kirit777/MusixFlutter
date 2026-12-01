import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

class CollectionSongsScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final int artworkId;
  final ArtworkType artworkType;
  final Future<List<SongItem>> futureSongs;

  const CollectionSongsScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.artworkId,
    required this.artworkType,
    required this.futureSongs,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AudioProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: FutureBuilder<List<SongItem>>(
        future: futureSongs,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.purpleGlow),
            );
          }

          final songs = snapshot.data ?? [];

          return Column(
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AppTheme.cardGradient,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppTheme.purplePrimary.withOpacity(0.35),
                  ),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: QueryArtworkWidget(
                        controller: provider.audioQuery,
                        id: artworkId,
                        type: artworkType,
                        artworkWidth: 76,
                        artworkHeight: 76,
                        nullArtworkWidget: Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                            gradient: AppTheme.primaryGradient,
                          ),
                          child: Icon(
                            artworkType == ArtworkType.ALBUM
                                ? Icons.album_rounded
                                : Icons.person_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$subtitle • ${songs.length} songs',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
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
                                  backgroundColor: AppTheme.purplePrimary,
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
                                  foregroundColor: AppTheme.purpleGlow,
                                  side: const BorderSide(color: AppTheme.purplePrimary),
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
                          'No songs found in this collection.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 90),
                        itemCount: songs.length,
                        itemBuilder: (context, index) {
                          return SongTile(
                            song: songs[index],
                            onTap: () => provider.playSongs(
                              songs,
                              initialIndex: index,
                            ),
                          );
                        },
                      ),
              ),
              const MiniPlayer(),
            ],
          );
        },
      ),
    );
  }
}