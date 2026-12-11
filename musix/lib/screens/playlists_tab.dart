import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/playlist_qr_sheet.dart';
import 'playlist_detail_screen.dart';
import 'qr_scanner_screen.dart';

const List<List<Color>> kPlaylistGradients = [
  [Color(0xFF7C3AED), Color(0xFFA855F7)],
  [Color(0xFF2563EB), Color(0xFF7C3AED)],
  [Color(0xFFDB2777), Color(0xFF9333EA)],
  [Color(0xFF059669), Color(0xFF0D9488)],
  [Color(0xFFD97706), Color(0xFFDC2626)],
];

class PlaylistsTab extends StatelessWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final customPlaylists = provider.playlists;

    final smartPlaylists = [
      {
        'title': 'Most Played',
        'subtitle': 'Your top tracks',
        'icon': Icons.local_fire_department_rounded,
        'songs': provider.mostPlayedSongs,
        'colors': const [Color(0xFFEC4899), Color(0xFF8B5CF6)],
      },
      {
        'title': 'Recently Added',
        'subtitle': 'Newest on device',
        'icon': Icons.new_releases_rounded,
        'songs': provider.recentlyAddedSongs,
        'colors': const [Color(0xFF6366F1), Color(0xFFA855F7)],
      },
      {
        'title': 'Forgotten Gems',
        'subtitle': 'Never played yet',
        'icon': Icons.diamond_rounded,
        'songs': provider.forgottenGemsSongs,
        'colors': const [Color(0xFF0EA5E9), Color(0xFF6366F1)],
      },
      {
        'title': 'Long Mixes',
        'subtitle': '5+ minute tracks',
        'icon': Icons.timelapse_rounded,
        'songs': provider.longMixesSongs,
        'colors': const [Color(0xFF8B5CF6), Color(0xFF4C1D95)],
      },
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 105),
      children: [
        const Text(
          'SMART AUTO-PLAYLISTS',
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 1.55,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: smartPlaylists.length,
          itemBuilder: (context, index) {
            final item = smartPlaylists[index];
            final songs = item['songs'] as List<SongItem>;
            final colors = item['colors'] as List<Color>;

            return GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlaylistDetailScreen(
                      title: item['title'] as String,
                      subtitle: item['subtitle'] as String,
                      gradientColors: colors,
                      smartSongs: songs,
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          item['icon'] as IconData,
                          color: Colors.white,
                          size: 26,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${songs.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title'] as String,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          item['subtitle'] as String,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.82),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            const Text(
              'YOUR PLAYLISTS',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: () => showImportPlaylistDialog(context),
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
              label: const Text('Scan / Import'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.purpleGlow,
                side: const BorderSide(color: AppTheme.purplePrimary),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () => showCreatePlaylistDialog(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.purplePrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (customPlaylists.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.queue_music_rounded,
                  size: 44,
                  color: AppTheme.purpleGlow.withOpacity(0.65),
                ),
                const SizedBox(height: 10),
                const Text(
                  'No Custom Playlists Yet',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Create a playlist and share its QR code with friends, or tap Scan / Import to add a friend\'s playlist.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          )
        else
          ...customPlaylists.map((playlist) {
            final colors =
                kPlaylistGradients[playlist.colorIndex % kPlaylistGradients.length];
            final trackCount = provider.getSongsForPlaylist(playlist).length;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withOpacity(0.06)),
              ),
              child: ListTile(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlaylistDetailScreen(
                        title: playlist.name,
                        subtitle: 'Custom Playlist',
                        gradientColors: colors,
                        userPlaylistId: playlist.id,
                      ),
                    ),
                  );
                },
                leading: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: colors),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.playlist_play_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                title: Text(
                  playlist.name,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '$trackCount songs',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Share QR / Link',
                      icon: const Icon(
                        Icons.qr_code_2_rounded,
                        color: AppTheme.purpleGlow,
                        size: 22,
                      ),
                      onPressed: () =>
                          showPlaylistQrShareSheet(context, playlist),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppTheme.textSecondary,
                        size: 20,
                      ),
                      onPressed: () => provider.deletePlaylist(playlist.id),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

Future<void> showImportPlaylistDialog(BuildContext context) async {
  final controller = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: const Text(
          'Add Shared Playlist',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const QrScannerScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
              label: const Text(
                'Scan Playlist QR Code',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.purplePrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Or paste a shared Musix link:',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              maxLines: 2,
              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'musix://playlist?d=...',
                hintStyle: const TextStyle(color: AppTheme.textSecondary),
                filled: true,
                fillColor: AppTheme.bgElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final raw = controller.text.trim();
              if (raw.isEmpty) return;
              final provider = context.read<AudioProvider>();
              final imported = await provider.importSharedPlaylist(raw);
              if (!ctx.mounted) return;
              Navigator.pop(ctx);

              if (imported == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Invalid or empty playlist link'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.bgElevated,
              foregroundColor: AppTheme.purpleGlow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Save Link'),
          ),
        ],
      );
    },
  );
}

Future<void> showCreatePlaylistDialog(
  BuildContext context, {
  List<SongItem> initialSongs = const [],
}) async {
  final controller = TextEditingController();
  int selectedColor = 0;

  await showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: AppTheme.bgCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text(
              'Create Playlist',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Playlist name (e.g. Bollywood Mix)',
                    hintStyle: const TextStyle(color: AppTheme.textSecondary),
                    filled: true,
                    fillColor: AppTheme.bgElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Cover Theme',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(kPlaylistGradients.length, (i) {
                    final selected = selectedColor == i;
                    return GestureDetector(
                      onTap: () => setState(() => selectedColor = i),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: kPlaylistGradients[i]),
                          shape: BoxShape.circle,
                          border: selected
                              ? Border.all(color: Colors.white, width: 2.5)
                              : null,
                        ),
                        child: selected
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  final name = controller.text.trim();
                  if (name.isEmpty) return;
                  final provider = context.read<AudioProvider>();
                  final created = await provider.createPlaylist(
                    name,
                    colorIndex: selectedColor,
                  );
                  if (initialSongs.isNotEmpty) {
                    await provider.addSongsToPlaylist(
                      created.id,
                      initialSongs.map((s) => s.id).toList(),
                      onlineSongs: initialSongs.where((s) => s.isOnline).toList(),
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.purplePrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Create'),
              ),
            ],
          );
        },
      );
    },
  );
}

void showAddToPlaylistSheet(BuildContext context, SongItem song) {
  showModalBottomSheet(
    context: context,
    builder: (ctx) {
      final provider = ctx.watch<AudioProvider>();
      final playlists = provider.playlists;

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Add to Playlist',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              onTap: () {
                Navigator.pop(ctx);
                showCreatePlaylistDialog(context, initialSongs: [song]);
              },
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white),
              ),
              title: const Text(
                'Create New Playlist',
                style: TextStyle(
                  color: AppTheme.purpleGlow,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Divider(color: Colors.white10),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Tap "Create New Playlist" above to start grouping songs.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (_, index) {
                    final p = playlists[index];
                    final alreadyAdded = p.songIds.contains(song.id);
                    return ListTile(
                      onTap: () async {
                        await provider.addSongsToPlaylist(
                          p.id,
                          [song.id],
                          onlineSongs: song.isOnline ? [song] : const [],
                        );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Added to "${p.name}"'),
                              backgroundColor: AppTheme.purpleVibrant,
                            ),
                          );
                        }
                      },
                      leading: const Icon(
                        Icons.queue_music_rounded,
                        color: AppTheme.purpleGlow,
                      ),
                      title: Text(
                        p.name,
                        style: const TextStyle(color: AppTheme.textPrimary),
                      ),
                      trailing: alreadyAdded
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppTheme.purpleGlow,
                            )
                          : null,
                    );
                  },
                ),
              ),
          ],
        ),
      );
    },
  );
}