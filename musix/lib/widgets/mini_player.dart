import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../screens/now_playing_screen.dart';
import '../theme/app_theme.dart';
import 'song_artwork.dart';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer>
    with SingleTickerProviderStateMixin {
  OverlayEntry? _dragOverlay;
  late final AnimationController _snapController;
  final ValueNotifier<double> _dragOffsetNotifier = ValueNotifier<double>(0.0);

  double _screenHeight = 800.0;
  double _snapStart = 0.0;
  double _snapEnd = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        _dragOffsetNotifier.value = _snapStart +
            (_snapEnd - _snapStart) *
                Curves.easeOutCubic.transform(_snapController.value);
      });
  }

  @override
  void dispose() {
    _removeOverlay();
    _snapController.dispose();
    _dragOffsetNotifier.dispose();
    super.dispose();
  }

  void _removeOverlay() {
    _dragOverlay?.remove();
    _dragOverlay = null;
  }

  void _openNowPlayingNormal() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const NowPlayingScreen(),
        transitionsBuilder: (_, animation, __, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: child,
          );
        },
      ),
    );
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (_snapController.isAnimating) return;
    _screenHeight = MediaQuery.of(context).size.height;
    _isDragging = true;
    _dragOffsetNotifier.value = _screenHeight;

    _removeOverlay();
    _dragOverlay = OverlayEntry(
      builder: (_) {
        return ValueListenableBuilder<double>(
          valueListenable: _dragOffsetNotifier,
          builder: (_, offsetY, child) {
            final progress =
                (1.0 - (offsetY / _screenHeight)).clamp(0.0, 1.0);
            return Stack(
              children: [
                // Subtle dimming scrim behind the rising Now Playing screen
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Colors.black.withOpacity(0.55 * progress),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, offsetY),
                  child: child,
                ),
              ],
            );
          },
          child: const Material(
            color: Colors.transparent,
            child: NowPlayingScreen(),
          ),
        );
      },
    );

    Overlay.of(context).insert(_dragOverlay!);
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || _dragOverlay == null) return;
    final nextOffset =
        (_dragOffsetNotifier.value + details.delta.dy).clamp(0.0, _screenHeight);
    _dragOffsetNotifier.value = nextOffset;
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (!_isDragging || _dragOverlay == null) return;
    _isDragging = false;

    final velocityY = details.primaryVelocity ?? 0.0;
    final draggedFraction =
        1.0 - (_dragOffsetNotifier.value / _screenHeight);

    final shouldOpen = velocityY < -350 || draggedFraction > 0.22;

    _snapStart = _dragOffsetNotifier.value;
    _snapEnd = shouldOpen ? 0.0 : _screenHeight;

    _snapController.forward(from: 0.0).whenComplete(() {
      if (!mounted) {
        _removeOverlay();
        return;
      }

      if (shouldOpen) {
        // Push NowPlayingScreen with zero-ms transition and drop overlay on next frame
        Navigator.of(context).push(
          PageRouteBuilder(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: const Duration(milliseconds: 280),
            pageBuilder: (_, __, ___) => const NowPlayingScreen(),
            transitionsBuilder: (_, animation, __, child) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                )),
                child: child,
              );
            },
          ),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _removeOverlay();
        });
      } else {
        _removeOverlay();
      }
    });
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString();
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final song = provider.currentSong;

    if (song == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: _openNowPlayingNormal,
      onVerticalDragStart: _onVerticalDragStart,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF28154F), Color(0xFF170D33)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: const Color(0xFFA855F7).withOpacity(0.75),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B3DFF).withOpacity(0.4),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Subtle Drag-Up Handle Indicator
            Container(
              width: 30,
              height: 3,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFC084FC).withOpacity(0.45),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Row(
              children: [
                SongArtwork(song: song, size: 46, borderRadius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: provider.seekToPrevious,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.skip_previous_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 2),
                GestureDetector(
                  onTap: provider.togglePlayPause,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppTheme.primaryGradient,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFC084FC).withOpacity(0.55),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: Icon(
                      provider.player.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  onPressed: provider.seekToNext,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.skip_next_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            StreamBuilder<Duration>(
              stream: provider.player.positionStream,
              builder: (context, snapshot) {
                final pos = snapshot.data ?? Duration.zero;
                final total = provider.player.duration ??
                    Duration(milliseconds: song.durationMs);
                final maxMs =
                    total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1.0;
                final currentMs =
                    pos.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

                return Row(
                  children: [
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3.0,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5.5,
                          ),
                          overlayShape: SliderComponentShape.noOverlay,
                          activeTrackColor: const Color(0xFFC084FC),
                          inactiveTrackColor: Colors.white.withOpacity(0.14),
                          thumbColor: const Color(0xFFE9D5FF),
                        ),
                        child: Slider(
                          value: currentMs,
                          min: 0,
                          max: maxMs,
                          onChanged: (val) {
                            provider.seek(Duration(milliseconds: val.toInt()));
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${_formatDuration(pos)} / ${_formatDuration(total)}',
                      style: const TextStyle(
                        color: Color(0xFFD5CEE8),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}