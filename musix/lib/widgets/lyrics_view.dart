import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/lyric_line.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';

class LyricsView extends StatefulWidget {
  const LyricsView({super.key});

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  int _lastActiveIndex = -1;
  int? _lastSongId;
  bool _userIsScrolling = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForIndex(int index) {
    return _lineKeys.putIfAbsent(index, () => GlobalKey());
  }

  int _findActiveIndex(List<LyricLine> lines, Duration position) {
    if (lines.isEmpty) return -1;
    final target = position + const Duration(milliseconds: 180);
    int active = -1;
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= target) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scrollToLine(int index) {
    if (_userIsScrolling || index < 0) return;
    final ctx = _lineKeys[index]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.48,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final song = provider.currentSong;
    final lyrics = provider.currentLyrics;
    final isLoading = provider.isLoadingLyrics;

    if (song != null && song.id != _lastSongId) {
      _lastSongId = song.id;
      _lastActiveIndex = -1;
      _lineKeys.clear();
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppTheme.bgCard.withOpacity(0.72),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppTheme.purplePrimary.withOpacity(0.32),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.purpleVibrant.withOpacity(0.22),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: isLoading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppTheme.purpleGlow),
                    SizedBox(height: 14),
                    Text(
                      'Searching offline & online lyrics...',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              )
            : (lyrics == null || lyrics.isEmpty)
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lyrics_outlined,
                            size: 46,
                            color: AppTheme.purpleGlow.withOpacity(0.6),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No lyrics found for this track',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Checked local .lrc files, embedded song tags, and online database.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: provider.refreshLyrics,
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text('Retry Search'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.purpleGlow,
                              side: const BorderSide(
                                color: AppTheme.purplePrimary,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      // Top Source Pill
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.bgElevated,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    lyrics.isSynced
                                        ? Icons.sync_rounded
                                        : Icons.notes_rounded,
                                    size: 13,
                                    color: AppTheme.purpleGlow,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    lyrics.source,
                                    style: const TextStyle(
                                      color: AppTheme.purpleGlow,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: provider.refreshLyrics,
                              tooltip: 'Re-fetch Lyrics',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.refresh_rounded,
                                size: 18,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Variable-Height Synced Lyrics List (Zero Two-Line Clipping)
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final verticalPad =
                                (constraints.maxHeight * 0.34).clamp(36.0, 130.0);

                            return StreamBuilder<Duration>(
                              stream: provider.player.positionStream,
                              builder: (context, snapshot) {
                                final pos = snapshot.data ?? provider.player.position;
                                final activeIdx = lyrics.isSynced
                                    ? _findActiveIndex(lyrics.lines, pos)
                                    : -1;

                                if (lyrics.isSynced &&
                                    activeIdx != _lastActiveIndex &&
                                    activeIdx >= 0) {
                                  _lastActiveIndex = activeIdx;
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    _scrollToLine(activeIdx);
                                  });
                                }

                                return NotificationListener<ScrollNotification>(
                                  onNotification: (notification) {
                                    if (notification is ScrollStartNotification &&
                                        notification.dragDetails != null) {
                                      _userIsScrolling = true;
                                    } else if (notification
                                        is ScrollEndNotification) {
                                      Future.delayed(
                                        const Duration(seconds: 2),
                                        () {
                                          if (mounted) {
                                            _userIsScrolling = false;
                                          }
                                        },
                                      );
                                    }
                                    return false;
                                  },
                                  child: ShaderMask(
                                    shaderCallback: (Rect rect) {
                                      return const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.white,
                                          Colors.white,
                                          Colors.transparent,
                                        ],
                                        stops: [0.0, 0.1, 0.9, 1.0],
                                      ).createShader(rect);
                                    },
                                    blendMode: BlendMode.dstIn,
                                    child: SingleChildScrollView(
                                      controller: _scrollController,
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: verticalPad,
                                      ),
                                      child: Column(
                                        children: List.generate(
                                          lyrics.lines.length,
                                          (index) {
                                            final line = lyrics.lines[index];
                                            final isCurrent =
                                                lyrics.isSynced && index == activeIdx;

                                            return GestureDetector(
                                              key: _keyForIndex(index),
                                              onTap: lyrics.isSynced
                                                  ? () => provider.seek(line.timestamp)
                                                  : null,
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(
                                                  vertical: 9,
                                                ),
                                                child: AnimatedDefaultTextStyle(
                                                  duration: const Duration(
                                                    milliseconds: 240,
                                                  ),
                                                  curve: Curves.easeOutCubic,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: isCurrent ? 19.0 : 14.5,
                                                    fontWeight: isCurrent
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                    color: isCurrent
                                                        ? AppTheme.purpleGlow
                                                        : AppTheme.textSecondary,
                                                    height: 1.38,
                                                    shadows: isCurrent
                                                        ? [
                                                            Shadow(
                                                              color: AppTheme
                                                                  .purplePrimary
                                                                  .withOpacity(0.75),
                                                              blurRadius: 14,
                                                            ),
                                                          ]
                                                        : null,
                                                  ),
                                                  child: Text(
                                                    line.text,
                                                    softWrap: true,
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}