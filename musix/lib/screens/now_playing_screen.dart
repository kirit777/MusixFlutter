import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../services/beat_detector_service.dart';
import '../theme/app_theme.dart';
import '../widgets/lyrics_view.dart';
import '../widgets/queue_bottom_sheet.dart';
import '../widgets/song_artwork.dart';
import 'equalizer_screen.dart';
import 'playlists_tab.dart';
import 'ringtone_cutter_screen.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _stageController = PageController();
  late final AnimationController _ambientOrbitController;
  int _activeSlide = 0; // 0 = Poster, 1 = Lyrics, 2 = Track Details

  @override
  void initState() {
    super.initState();
    _ambientOrbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _ambientOrbitController.dispose();
    _stageController.dispose();
    super.dispose();
  }

  void _jumpToSlide(int index) {
    if (_activeSlide == index) return;
    setState(() => _activeSlide = index);
    _stageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  Future<void> _handleDownload(
    BuildContext context,
    AudioProvider provider,
    SongItem song,
    Color accentColor,
  ) async {
    if (provider.isDownloadingSong(song.id)) return;

    if (provider.isSongDownloaded(song)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${song.title}" is already saved in Music/Musix'),
          backgroundColor: AppTheme.bgElevated,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Downloading "${song.title}"...'),
        backgroundColor: AppTheme.purpleVibrant,
        duration: const Duration(seconds: 2),
      ),
    );

    final ok = await provider.downloadOnlineSong(song);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Saved "${song.title}" to Music/Musix & Local Songs!'
              : 'Could not download track. Check your connection.',
        ),
        backgroundColor: ok ? AppTheme.purplePrimary : Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final song = provider.currentSong;

    if (song == null) {
      return const Scaffold(
        body: Center(child: Text('No track selected')),
      );
    }

    final isPlaying = provider.player.playing;
    final isFav = provider.isFavorite(song.id);
    final shuffleEnabled = provider.player.shuffleModeEnabled;
    final loopMode = provider.player.loopMode;
    final glowColor = provider.dynamicGlowColor;
    final accentColor = provider.dynamicAccentColor;

    final isDownloading = provider.isDownloadingSong(song.id);
    final downloadPct = provider.getDownloadProgress(song.id);
    final isDownloaded = provider.isSongDownloaded(song);

    final buttonGradient = LinearGradient(
      colors: [
        accentColor,
        Color.lerp(accentColor, glowColor, 0.42)!,
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final playIconColor =
        ThemeData.estimateBrightnessForColor(accentColor) == Brightness.light
            ? AppTheme.bgDark
            : Colors.white;

    const slideLabels = ['Poster', 'Lyrics', 'Details'];

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Stack(
        children: [
          // 1. Unclipped Full-Screen Beat-Reactive Ambient Background
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<BeatFrame>(
                valueListenable: provider.beatNotifier,
                builder: (context, beat, _) {
                  final bass = isPlaying ? beat.bass : 0.14;
                  final mid = isPlaying ? beat.mid : 0.10;

                  return AnimatedBuilder(
                    animation: _ambientOrbitController,
                    builder: (context, _) {
                      final angle = _ambientOrbitController.value * 2 * pi;
                      final orbitX = cos(angle) * (44 + 48 * bass);
                      final orbitY = sin(angle) * (32 + 38 * mid);

                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(0, -0.32),
                                radius: 1.1 + (0.35 * bass),
                                colors: [
                                  Color.lerp(glowColor, accentColor, bass * 0.45)!
                                      .withOpacity(0.58 + 0.38 * bass),
                                  glowColor.withOpacity(0.28 + 0.24 * mid),
                                  AppTheme.bgDark,
                                ],
                                stops: const [0.0, 0.54, 1.0],
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: Offset(orbitX, -110 + orbitY),
                            child: Container(
                              width: 320 + (140 * bass),
                              height: 320 + (140 * bass),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    accentColor.withOpacity(0.25 + 0.45 * bass),
                                    glowColor.withOpacity(0.15 + 0.22 * bass),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.52, 1.0],
                                ),
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: Offset(-orbitX * 0.9, -65 - orbitY * 0.85),
                            child: Container(
                              width: 260 + (110 * mid),
                              height: 260 + (110 * mid),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white.withOpacity(0.05 + 0.16 * mid),
                                    accentColor.withOpacity(0.18 + 0.30 * mid),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.48, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),

          // 2. Foreground Player Layout
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 32,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Column(
                        children: [
                          Text(
                            'NOW PLAYING',
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                            ),
                          ),
                          if (provider.isDjMode)
                            ValueListenableBuilder<int>(
                              valueListenable: provider.djCountdownNotifier,
                              builder: (_, rem, __) {
                                return Text(
                                  'DJ Mashup • Next in ${rem}s',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                );
                              },
                            )
                          else if (provider.sleepRemaining != null)
                            Text(
                              'Sleep in ${_formatDuration(provider.sleepRemaining!)}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      IconButton(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => const QueueBottomSheet(),
                          );
                        },
                        icon: const Icon(
                          Icons.queue_music_rounded,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // 3-Slide Full-Width Stage
                Expanded(
                  child: PageView(
                    controller: _stageController,
                    clipBehavior: Clip.none,
                    onPageChanged: (index) {
                      setState(() => _activeSlide = index);
                    },
                    children: [
                      Center(
                        child: ValueListenableBuilder<BeatFrame>(
                          valueListenable: provider.beatNotifier,
                          builder: (context, beat, posterChild) {
                            final bass = isPlaying ? beat.bass : 0.0;
                            final mid = isPlaying ? beat.mid : 0.0;
                            final beatScale =
                                isPlaying ? (0.99 + 0.035 * bass) : 0.95;

                            return AnimatedBuilder(
                              animation: _ambientOrbitController,
                              builder: (context, _) {
                                return SizedBox(
                                  width: 344,
                                  height: 344,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: _PosterBeatWavePainter(
                                            posterSize: 244,
                                            cornerRadius: 28,
                                            bass: bass,
                                            mid: mid,
                                            phase: _ambientOrbitController.value *
                                                2 *
                                                pi,
                                            isPlaying: isPlaying,
                                            accentColor: accentColor,
                                            glowColor: glowColor,
                                          ),
                                        ),
                                      ),
                                      Transform.scale(
                                        scale: beatScale,
                                        child: Container(
                                          width: 244,
                                          height: 244,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(28),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.42),
                                                blurRadius: 18,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                          ),
                                          child: posterChild,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                          child: SongArtwork(
                            song: song,
                            size: 244,
                            borderRadius: 28,
                            iconSize: 100,
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: LyricsView(),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _TrackDetailsSlide(
                          song: song,
                          accentColor: accentColor,
                          playCount: provider.getPlayCount(song.id),
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom Controls Column
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    children: [
                      // Interactive Slide Indicator Pills
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(slideLabels.length, (i) {
                            final active = _activeSlide == i;
                            return GestureDetector(
                              onTap: () => _jumpToSlide(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                padding: EdgeInsets.symmetric(
                                  horizontal: active ? 10 : 6,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? accentColor.withOpacity(0.24)
                                      : Colors.white.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: active
                                        ? accentColor.withOpacity(0.65)
                                        : Colors.transparent,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: active
                                            ? accentColor
                                            : Colors.white38,
                                      ),
                                    ),
                                    if (active) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        slideLabels[i],
                                        style: TextStyle(
                                          color: accentColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),

                      // News-Headline Marquee Song Title + Download (Streaming) + Playlist + Favorite
                      Row(
                        children: [
                          Expanded(
                            child: _NewsTickerTitle(
                              text: song.title,
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          if (song.isOnline)
                            IconButton(
                              onPressed: () => _handleDownload(
                                context,
                                provider,
                                song,
                                accentColor,
                              ),
                              tooltip: isDownloaded
                                  ? 'Saved to Device'
                                  : 'Download to Device',
                              icon: isDownloading
                                  ? SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        value: downloadPct > 0.05
                                            ? downloadPct
                                            : null,
                                        strokeWidth: 2.4,
                                        color: accentColor,
                                      ),
                                    )
                                  : Icon(
                                      isDownloaded
                                          ? Icons.download_done_rounded
                                          : Icons.download_rounded,
                                      color: isDownloaded
                                          ? accentColor
                                          : AppTheme.textSecondary,
                                      size: 26,
                                    ),
                            ),
                          IconButton(
                            onPressed: () =>
                                showAddToPlaylistSheet(context, song),
                            tooltip: 'Add to Playlist',
                            icon: const Icon(
                              Icons.playlist_add_rounded,
                              color: AppTheme.textSecondary,
                              size: 26,
                            ),
                          ),
                          IconButton(
                            onPressed: () => provider.toggleFavorite(song),
                            icon: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color:
                                  isFav ? accentColor : AppTheme.textSecondary,
                              size: 27,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Real-Time Seekbar & Timestamps
                      StreamBuilder<Duration>(
                        stream: provider.player.positionStream,
                        builder: (context, snapshot) {
                          final position = snapshot.data ?? Duration.zero;
                          final total = provider.player.duration ??
                              Duration(milliseconds: song.durationMs);
                          final maxMs = total.inMilliseconds > 0
                              ? total.inMilliseconds.toDouble()
                              : 1.0;
                          final currentMs = position.inMilliseconds
                              .clamp(0, maxMs.toInt())
                              .toDouble();

                          return Column(
                            children: [
                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: accentColor,
                                  inactiveTrackColor:
                                      Colors.white.withOpacity(0.14),
                                  thumbColor: Color.lerp(
                                    accentColor,
                                    Colors.white,
                                    0.22,
                                  ),
                                  overlayColor: accentColor.withOpacity(0.24),
                                  trackHeight: 4.5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 7.0,
                                  ),
                                ),
                                child: Slider(
                                  value: currentMs,
                                  min: 0,
                                  max: maxMs,
                                  onChanged: (value) {
                                    provider.seek(
                                      Duration(milliseconds: value.toInt()),
                                    );
                                  },
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _formatDuration(position),
                                      style: const TextStyle(
                                        color: AppTheme.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      _formatDuration(total),
                                      style: const TextStyle(
                                        color: AppTheme.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 10),

                      // Main Transport Controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: provider.toggleShuffle,
                            icon: Icon(
                              Icons.shuffle_rounded,
                              color: shuffleEnabled
                                  ? accentColor
                                  : AppTheme.textSecondary,
                              size: 25,
                            ),
                          ),
                          IconButton(
                            onPressed: provider.seekToPrevious,
                            icon: const Icon(
                              Icons.skip_previous_rounded,
                              color: AppTheme.textPrimary,
                              size: 38,
                            ),
                          ),
                          GestureDetector(
                            onTap: provider.togglePlayPause,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 550),
                              curve: Curves.easeOutCubic,
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: buttonGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: accentColor.withOpacity(0.52),
                                    blurRadius: 24,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: playIconColor,
                                size: 40,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: provider.seekToNext,
                            icon: const Icon(
                              Icons.skip_next_rounded,
                              color: AppTheme.textPrimary,
                              size: 38,
                            ),
                          ),
                          IconButton(
                            onPressed: provider.cycleRepeatMode,
                            icon: Icon(
                              loopMode == LoopMode.one
                                  ? Icons.repeat_one_rounded
                                  : Icons.repeat_rounded,
                              color: loopMode == LoopMode.off
                                  ? AppTheme.textSecondary
                                  : accentColor,
                              size: 25,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Bottom Utility Bar (Equalizer + Ringtone Cutter / Download + Speed + Sleep)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.bgCard.withOpacity(0.85),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            TextButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const EqualizerScreen(),
                                  ),
                                );
                              },
                              icon: Icon(
                                Icons.equalizer_rounded,
                                color: provider.eqEnabled
                                    ? accentColor
                                    : AppTheme.textSecondary,
                                size: 17,
                              ),
                              label: Text(
                                provider.eqEnabled ? provider.eqPreset : 'EQ',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 18,
                              color: Colors.white12,
                            ),
                            if (!song.isOnline)
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          RingtoneCutterScreen(song: song),
                                    ),
                                  );
                                },
                                icon: Icon(
                                  Icons.content_cut_rounded,
                                  color: accentColor,
                                  size: 17,
                                ),
                                label: const Text(
                                  'Cut',
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            else
                              TextButton.icon(
                                onPressed: () => _handleDownload(
                                  context,
                                  provider,
                                  song,
                                  accentColor,
                                ),
                                icon: Icon(
                                  isDownloaded
                                      ? Icons.download_done_rounded
                                      : Icons.download_rounded,
                                  color: accentColor,
                                  size: 17,
                                ),
                                label: Text(
                                  isDownloading
                                      ? '${(downloadPct * 100).round()}%'
                                      : (isDownloaded ? 'Saved' : 'Save'),
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            Container(
                              width: 1,
                              height: 18,
                              color: Colors.white12,
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  _showSpeedDialog(context, provider),
                              icon: Icon(
                                Icons.speed_rounded,
                                color: accentColor,
                                size: 17,
                              ),
                              label: Text(
                                '${provider.playbackSpeed}x',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 18,
                              color: Colors.white12,
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  _showSleepSliderSheet(context, provider),
                              icon: Icon(
                                Icons.bedtime_rounded,
                                color: provider.sleepRemaining != null
                                    ? accentColor
                                    : AppTheme.textSecondary,
                                size: 17,
                              ),
                              label: Text(
                                provider.sleepRemaining != null
                                    ? 'On'
                                    : 'Sleep',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSpeedDialog(BuildContext context, AudioProvider provider) {
    const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Playback Speed',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              children: speeds.map((s) {
                final selected = provider.playbackSpeed == s;
                return ChoiceChip(
                  label: Text('${s}x'),
                  selected: selected,
                  selectedColor: AppTheme.purplePrimary,
                  backgroundColor: AppTheme.bgElevated,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppTheme.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) {
                    provider.setSpeed(s);
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showSleepSliderSheet(BuildContext context, AudioProvider provider) {
    final existingMins = provider.sleepRemaining != null
        ? (provider.sleepRemaining!.inSeconds / 60).ceil().clamp(1, 120)
        : 30;
    double selectedMinutes = existingMins.toDouble();

    String formatMinutesLabel(int mins) {
      if (mins < 60) return '$mins min';
      final h = mins ~/ 60;
      final m = mins % 60;
      if (m == 0) return '$h hr';
      return '$h hr $m min';
    }

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final minsInt = selectedMinutes.round();
            return Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sleep Timer',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Slide to choose when music stops automatically',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.bgElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppTheme.purplePrimary.withOpacity(0.45),
                      ),
                    ),
                    child: Text(
                      formatMinutesLabel(minsInt),
                      style: const TextStyle(
                        color: AppTheme.purpleGlow,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 6,
                      activeTrackColor: AppTheme.purpleGlow,
                      inactiveTrackColor: AppTheme.bgElevated,
                      thumbColor: Colors.white,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 10,
                      ),
                    ),
                    child: Slider(
                      value: selectedMinutes,
                      min: 1,
                      max: 120,
                      divisions: 119,
                      onChanged: (val) {
                        setModalState(() => selectedMinutes = val);
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '1 min',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                        Text(
                          '60 min',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                        Text(
                          '120 min',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      if (provider.sleepRemaining != null) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              provider.setSleepTimer(null);
                              Navigator.pop(ctx);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Turn Off',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            provider.setSleepTimer(Duration(minutes: minsInt));
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.purplePrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            'Set ${formatMinutesLabel(minsInt)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _PosterBeatWavePainter extends CustomPainter {
  final double posterSize;
  final double cornerRadius;
  final double bass;
  final double mid;
  final double phase;
  final bool isPlaying;
  final Color accentColor;
  final Color glowColor;

  _PosterBeatWavePainter({
    required this.posterSize,
    required this.cornerRadius,
    required this.bass,
    required this.mid,
    required this.phase,
    required this.isPlaying,
    required this.accentColor,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final bloomRadius = (size.width / 2) * (0.86 + 0.14 * bass);
    final bloomPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accentColor.withOpacity(isPlaying ? (0.30 + 0.28 * bass) : 0.14),
          glowColor.withOpacity(isPlaying ? (0.14 + 0.15 * mid) : 0.06),
          Colors.transparent,
        ],
        stops: const [0.46, 0.78, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: bloomRadius));
    canvas.drawCircle(center, bloomRadius, bloomPaint);

    final trackSize = posterSize + 14.0 + (3.0 * bass);
    final trackRect = Rect.fromCenter(
      center: center,
      width: trackSize,
      height: trackSize,
    );
    final baseRRect = RRect.fromRectAndRadius(
      trackRect,
      Radius.circular(cornerRadius + 7),
    );
    final basePath = ui.Path()..addRRect(baseRRect);
    final metrics = basePath.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final totalLength = metric.length;

    const int barCount = 92;

    final glowPaint = Paint()
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.0);

    final corePaint = Paint()
      ..strokeWidth = 3.1
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < barCount; i++) {
      final t = i / barCount;
      final dist = t * totalLength;
      final tangent = metric.getTangentForOffset(dist);
      if (tangent == null) continue;

      final pos = tangent.position;

      var nx = tangent.vector.dy;
      var ny = -tangent.vector.dx;
      final nLen = sqrt(nx * nx + ny * ny);
      if (nLen > 0.0001) {
        nx /= nLen;
        ny /= nLen;
      }
      final toOutsideX = pos.dx - center.dx;
      final toOutsideY = pos.dy - center.dy;
      if (nx * toOutsideX + ny * toOutsideY < 0) {
        nx = -nx;
        ny = -ny;
      }

      final theta = atan2(toOutsideY, toOutsideX);
      final sideCenterEnvelope = pow(0.5 + 0.5 * cos(4 * theta), 1.45).toDouble();

      final subWave = 0.5 + 0.5 * cos(8 * theta - phase * 6);
      final microWave = 0.5 + 0.5 * sin(16 * theta + phase * 8);

      final beatDrive = isPlaying
          ? (0.28 + 0.72 * (bass * 0.75 + mid * 0.25))
          : 0.12;

      final peakReach = sideCenterEnvelope *
          (26.0 * beatDrive + 7.0 * mid * subWave + 3.0 * bass * microWave);
      final cornerBase = 4.2 + (isPlaying ? 2.2 * bass * subWave : 0.0);
      final barLength = (cornerBase + peakReach).clamp(4.0, 34.0);

      final barStart = Offset(pos.dx + nx * 1.5, pos.dy + ny * 1.5);
      final barEnd = Offset(
        pos.dx + nx * (1.5 + barLength),
        pos.dy + ny * (1.5 + barLength),
      );

      final intensity = ((barLength - 4.0) / 28.0).clamp(0.0, 1.0);

      glowPaint.color = accentColor.withOpacity(
        isPlaying ? (0.36 + 0.42 * intensity) : 0.18,
      );
      canvas.drawLine(barStart, barEnd, glowPaint);

      corePaint.color = Color.lerp(
        accentColor.withOpacity(0.85),
        Colors.white,
        0.52 + 0.42 * intensity,
      )!;
      canvas.drawLine(barStart, barEnd, corePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PosterBeatWavePainter oldDelegate) => true;
}

class _NewsTickerTitle extends StatefulWidget {
  final String text;
  final TextStyle style;

  const _NewsTickerTitle({
    required this.text,
    required this.style,
  });

  @override
  State<_NewsTickerTitle> createState() => _NewsTickerTitleState();
}

class _NewsTickerTitleState extends State<_NewsTickerTitle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant _NewsTickerTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _controller.reset();
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          maxLines: 1,
          textDirection: TextDirection.ltr,
        )..layout();

        final textWidth = painter.width;
        final boxWidth = constraints.maxWidth;

        if (textWidth <= boxWidth) {
          return Text(
            widget.text,
            maxLines: 1,
            style: widget.style,
          );
        }

        const gap = 48.0;
        final totalCycle = textWidth + gap;

        return ClipRect(
          child: ShaderMask(
            shaderCallback: (rect) {
              return const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.04, 0.94, 1.0],
              ).createShader(rect);
            },
            blendMode: BlendMode.dstIn,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, __) {
                final raw = _controller.value;
                final progress = raw < 0.15 ? 0.0 : (raw - 0.15) / 0.85;
                final offset = progress * totalCycle;

                return Transform.translate(
                  offset: Offset(-offset, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(widget.text, maxLines: 1, style: widget.style),
                      const SizedBox(width: gap),
                      Text(widget.text, maxLines: 1, style: widget.style),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TrackDetailsSlide extends StatelessWidget {
  final SongItem song;
  final Color accentColor;
  final int playCount;

  const _TrackDetailsSlide({
    required this.song,
    required this.accentColor,
    required this.playCount,
  });

  String _extractFormat() {
    if (song.isOnline) return '320 kbps AAC Stream';
    final dot = song.filePath.lastIndexOf('.');
    if (dot != -1 && dot + 1 < song.filePath.length) {
      return song.filePath.substring(dot + 1).toUpperCase();
    }
    return 'Audio';
  }

  Future<String> _resolveFileSize() async {
    if (song.isOnline || song.filePath.isEmpty) return 'Online Stream';
    try {
      final file = File(song.filePath);
      if (await file.exists()) {
        final bytes = await file.length();
        final mb = bytes / (1024 * 1024);
        return '${mb.toStringAsFixed(2)} MB';
      }
    } catch (_) {}
    return 'Local File';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: AppTheme.bgCard.withOpacity(0.78),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: accentColor.withOpacity(0.32),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, color: accentColor, size: 19),
              const SizedBox(width: 8),
              Text(
                'TRACK DETAILS',
                style: TextStyle(
                  color: accentColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white10, height: 18),
          Expanded(
            child: FutureBuilder<String>(
              future: _resolveFileSize(),
              builder: (context, snapshot) {
                final sizeLabel = snapshot.data ?? '...';
                return ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _detailRow(Icons.music_note_rounded, 'Title', song.title),
                    _detailRow(Icons.person_rounded, 'Artist', song.artist),
                    _detailRow(Icons.album_rounded, 'Album', song.album),
                    _detailRow(
                      Icons.timer_outlined,
                      'Duration',
                      song.formattedDuration,
                    ),
                    _detailRow(
                      Icons.graphic_eq_rounded,
                      'Format',
                      _extractFormat(),
                    ),
                    _detailRow(Icons.storage_rounded, 'Size', sizeLabel),
                    _detailRow(
                      Icons.repeat_rounded,
                      'Times Played',
                      song.isOnline ? 'Online Track' : '$playCount plays',
                    ),
                    if (!song.isOnline && song.filePath.isNotEmpty)
                      _detailRow(
                        Icons.folder_outlined,
                        'Location',
                        song.filePath,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}