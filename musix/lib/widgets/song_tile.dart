import 'dart:math';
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
    // Only rebuild THIS tile when its own active/playing/favorite status changes
    final tileState = context.select<AudioProvider,
        ({bool isCurrent, bool isPlaying, bool isFav})>((p) {
      final current = p.currentSong?.id == song.id;
      return (
        isCurrent: current,
        isPlaying: current && p.player.playing,
        isFav: p.isFavorite(song.id),
      );
    });

    final isCurrent = tileState.isCurrent;
    final isPlaying = tileState.isPlaying;
    final isFav = tileState.isFav;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        gradient: isCurrent
            ? const LinearGradient(
                colors: [Color(0xFF281652), Color(0xFF1A1038)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isCurrent ? null : AppTheme.bgCard.withOpacity(0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrent
              ? const Color(0xFFC084FC)
              : Colors.white.withOpacity(0.06),
          width: isCurrent ? 1.5 : 1.0,
        ),
        boxShadow: isCurrent
            ? [
                BoxShadow(
                  color: const Color(0xFF8B3DFF).withOpacity(0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            // Live Animated Bottom Neon Wave on the Currently Selected Song Tile
            if (isCurrent)
              Positioned(
                left: 72,
                right: 12,
                bottom: 0,
                height: 20,
                child: IgnorePointer(
                  child: _AnimatedTileWave(isPlaying: isPlaying),
                ),
              ),

            ListTile(
              onTap: onTap,
              contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              leading: Stack(
                alignment: Alignment.center,
                children: [
                  SongArtwork(song: song, size: 50, borderRadius: 13),
                  if (isCurrent)
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(13),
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
                        color: isCurrent ? Colors.white : AppTheme.textPrimary,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (song.isOnline) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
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
                    Flexible(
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
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '•',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Text(
                      song.formattedDuration,
                      style: TextStyle(
                        color: AppTheme.textSecondary.withOpacity(0.9),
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
                    onPressed: () =>
                        context.read<AudioProvider>().toggleFavorite(song),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFav
                          ? const Color(0xFFC084FC)
                          : AppTheme.textSecondary,
                      size: 21,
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
                      } else if (value == 'remove' &&
                          onRemoveFromPlaylist != null) {
                        onRemoveFromPlaylist!();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'playlist',
                        child: Row(
                          children: [
                            Icon(
                              Icons.playlist_add_rounded,
                              color: AppTheme.purpleGlow,
                              size: 20,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Add to Playlist',
                              style: TextStyle(color: AppTheme.textPrimary),
                            ),
                          ],
                        ),
                      ),
                      if (!song.isOnline)
                        const PopupMenuItem(
                          value: 'ringtone',
                          child: Row(
                            children: [
                              Icon(
                                Icons.content_cut_rounded,
                                color: AppTheme.purpleGlow,
                                size: 19,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Cut Ringtone',
                                style: TextStyle(color: AppTheme.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      if (onRemoveFromPlaylist != null)
                        const PopupMenuItem(
                          value: 'remove',
                          child: Row(
                            children: [
                              Icon(
                                Icons.remove_circle_outline_rounded,
                                color: Colors.redAccent,
                                size: 19,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Remove from Playlist',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ],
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
    );
  }
}

class _AnimatedTileWave extends StatefulWidget {
  final bool isPlaying;
  const _AnimatedTileWave({required this.isPlaying});

  @override
  State<_AnimatedTileWave> createState() => _AnimatedTileWaveState();
}

class _AnimatedTileWaveState extends State<_AnimatedTileWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedTileWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        return CustomPaint(
          painter: _LiveTileWavePainter(
            phase: _controller.value * 2 * pi,
            isPlaying: widget.isPlaying,
          ),
        );
      },
    );
  }
}

class _LiveTileWavePainter extends CustomPainter {
  final double phase;
  final bool isPlaying;

  const _LiveTileWavePainter({
    required this.phase,
    required this.isPlaying,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const int count = 42;
    final step = size.width / count;
    final paint = Paint()
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < count; i++) {
      final t = i / count;
      final envelope = sin(t * pi);
      final wave1 = sin(t * pi * 6 - phase * 2).abs();
      final wave2 = cos(t * pi * 11 + phase * 3).abs();
      final amp = isPlaying
          ? (envelope * (0.2 + 0.55 * wave1 + 0.25 * wave2)).clamp(0.12, 1.0)
          : (envelope * 0.22).clamp(0.1, 0.3);

      final h = size.height * amp;
      final x = i * step + step / 2;
      paint.color = Color.lerp(
        const Color(0xFF9333EA),
        const Color(0xFFE9D5FF),
        amp,
      )!
          .withOpacity(0.45 + 0.48 * amp);

      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - h),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiveTileWavePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.isPlaying != isPlaying;
}