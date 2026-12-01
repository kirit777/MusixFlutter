import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../services/ringtone_service.dart';
import '../theme/app_theme.dart';

enum _DragHandle { none, start, end, window }

class RingtoneCutterScreen extends StatefulWidget {
  final SongItem song;
  const RingtoneCutterScreen({super.key, required this.song});

  @override
  State<RingtoneCutterScreen> createState() => _RingtoneCutterScreenState();
}

class _RingtoneCutterScreenState extends State<RingtoneCutterScreen> {
  final RingtoneService _ringtoneService = RingtoneService();
  late final TextEditingController _nameController;
  late final AudioProvider _audioProvider;

  late int _totalMs;
  int _startMs = 0;
  int _endMs = 15000;
  int _currentPosMs = 0;
  bool _isExporting = false;
  late List<double> _waveformHeights;

  _DragHandle _activeDrag = _DragHandle.none;
  int _dragOriginStartMs = 0;
  int _dragOriginEndMs = 0;
  double _dragOriginDx = 0;

  StreamSubscription<Duration>? _posSub;

  @override
  void initState() {
    super.initState();
    _audioProvider = context.read<AudioProvider>();
    _totalMs = widget.song.durationMs > 1000 ? widget.song.durationMs : 30000;
    _startMs = (_totalMs * 0.15).round().clamp(0, _totalMs - 2000);
    _endMs = (_startMs + 25000).clamp(_startMs + 1000, _totalMs);
    _currentPosMs = _startMs;

    _nameController = TextEditingController(text: '${widget.song.title} Ringtone');

    final rng = Random(widget.song.id);
    _waveformHeights = List.generate(72, (i) {
      final envelope = sin((i / 71) * pi).clamp(0.25, 1.0);
      final wave = 0.25 + (sin(i * 0.52).abs() * 0.42) + (rng.nextDouble() * 0.33);
      return (wave * (0.55 + 0.45 * envelope)).clamp(0.18, 1.0);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _audioProvider.stopRingtonePreview();
    });

    _posSub = _audioProvider.player.positionStream.listen((pos) {
      if (!mounted) return;
      if (_audioProvider.isRingtonePreviewPlaying) {
        setState(() => _currentPosMs = pos.inMilliseconds);
      }
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _audioProvider.stopRingtonePreview();
    _nameController.dispose();
    super.dispose();
  }

  String _formatMs(int ms) {
    final totalSec = ms ~/ 1000;
    final min = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    final tenths = ((ms % 1000) ~/ 100).toString();
    return '$min:$sec.$tenths';
  }

  String _formatShort(int ms) {
    final totalSec = ms ~/ 1000;
    final min = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  Future<void> _togglePreview() async {
    if (_audioProvider.isRingtonePreviewPlaying) {
      await _audioProvider.stopRingtonePreview();
    } else {
      setState(() => _currentPosMs = _startMs);
      await _audioProvider.playRingtonePreview(
        widget.song,
        startMs: _startMs,
        endMs: _endMs,
      );
    }
  }

  void _nudgeStart(int deltaMs) {
    setState(() {
      _startMs = (_startMs + deltaMs).clamp(0, _endMs - 1000);
    });
    _audioProvider.updateRingtonePreviewBounds(startMs: _startMs, endMs: _endMs);
    if (_audioProvider.isRingtonePreviewPlaying) {
      _audioProvider.seekRingtonePreview(_startMs);
    }
  }

  void _nudgeEnd(int deltaMs) {
    setState(() {
      _endMs = (_endMs + deltaMs).clamp(_startMs + 1000, _totalMs);
    });
    _audioProvider.updateRingtonePreviewBounds(startMs: _startMs, endMs: _endMs);
  }

  void _onWaveDragStart(DragStartDetails details, double width) {
    final localX = details.localPosition.dx.clamp(0.0, width);
    final startX = (_startMs / _totalMs) * width;
    final endX = (_endMs / _totalMs) * width;

    const handleHitRadius = 28.0;
    final distStart = (localX - startX).abs();
    final distEnd = (localX - endX).abs();

    if (distStart <= handleHitRadius && distStart <= distEnd) {
      _activeDrag = _DragHandle.start;
    } else if (distEnd <= handleHitRadius) {
      _activeDrag = _DragHandle.end;
    } else if (localX > startX && localX < endX) {
      _activeDrag = _DragHandle.window;
    } else {
      final tappedMs = ((localX / width) * _totalMs).round();
      setState(() {
        if (tappedMs < _startMs) {
          _startMs = tappedMs.clamp(0, _endMs - 1000);
          _activeDrag = _DragHandle.start;
        } else {
          _endMs = tappedMs.clamp(_startMs + 1000, _totalMs);
          _activeDrag = _DragHandle.end;
        }
      });
      _audioProvider.updateRingtonePreviewBounds(startMs: _startMs, endMs: _endMs);
    }

    _dragOriginStartMs = _startMs;
    _dragOriginEndMs = _endMs;
    _dragOriginDx = localX;
  }

  void _onWaveDragUpdate(DragUpdateDetails details, double width) {
    if (_activeDrag == _DragHandle.none || width <= 0) return;

    final localX = details.localPosition.dx.clamp(0.0, width);
    final deltaDx = localX - _dragOriginDx;
    final deltaMs = ((deltaDx / width) * _totalMs).round();

    setState(() {
      if (_activeDrag == _DragHandle.start) {
        _startMs = (_dragOriginStartMs + deltaMs).clamp(0, _endMs - 1000);
      } else if (_activeDrag == _DragHandle.end) {
        _endMs = (_dragOriginEndMs + deltaMs).clamp(_startMs + 1000, _totalMs);
      } else if (_activeDrag == _DragHandle.window) {
        final span = _dragOriginEndMs - _dragOriginStartMs;
        final newStart = (_dragOriginStartMs + deltaMs).clamp(0, _totalMs - span);
        _startMs = newStart;
        _endMs = newStart + span;
      }
    });
    _audioProvider.updateRingtonePreviewBounds(startMs: _startMs, endMs: _endMs);
  }

  void _onWaveDragEnd(DragEndDetails _) {
    if (_activeDrag == _DragHandle.start || _activeDrag == _DragHandle.window) {
      if (_audioProvider.isRingtonePreviewPlaying) {
        _audioProvider.seekRingtonePreview(_startMs);
      }
    }
    _activeDrag = _DragHandle.none;
  }

  Future<void> _exportClip(RingtoneSaveMode mode) async {
    if (_isExporting) return;

    if (mode != RingtoneSaveMode.saveOnly) {
      final canWrite = await _ringtoneService.canWriteSettings();
      if (!canWrite) {
        if (!mounted) return;
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppTheme.bgCard,
            title: const Text(
              'Permission Required',
              style: TextStyle(color: AppTheme.textPrimary),
            ),
            content: const Text(
              'Allow "Modify system settings" on the next screen so Musix can set your phone ringtone directly.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.purplePrimary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Allow'),
              ),
            ],
          ),
        );
        if (go == true) {
          await _ringtoneService.openWriteSettings();
        }
        return;
      }
    }

    await _audioProvider.stopRingtonePreview();
    setState(() => _isExporting = true);

    try {
      final savedUri = await _ringtoneService.trimAndSave(
        sourcePath: widget.song.filePath,
        title: _nameController.text.trim(),
        startMs: _startMs,
        endMs: _endMs,
        mode: mode,
      );

      if (!mounted) return;
      final label = switch (mode) {
        RingtoneSaveMode.saveOnly => 'Saved to Ringtones folder!',
        RingtoneSaveMode.ringtone => 'Set as Phone Ringtone!',
        RingtoneSaveMode.notification => 'Set as Notification Sound!',
        RingtoneSaveMode.alarm => 'Set as Alarm Tone!',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(savedUri != null ? label : 'Could not save audio clip'),
          backgroundColor: AppTheme.purpleVibrant,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Trim failed: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPreviewPlaying = context.watch<AudioProvider>().isRingtonePreviewPlaying;
    final clipSec = ((_endMs - _startMs) / 1000).toStringAsFixed(1);
    final startRatio = (_startMs / _totalMs).clamp(0.0, 1.0);
    final endRatio = (_endMs / _totalMs).clamp(0.0, 1.0);
    final playRatio = (_currentPosMs / _totalMs).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ringtone Cutter'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Selected Song Info Card
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                gradient: AppTheme.cardGradient,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.purplePrimary.withOpacity(0.35),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.content_cut_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${widget.song.artist} • Full Length ${widget.song.formattedDuration}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Full-Song Waveform + Center Start/End Times + Smooth Slider Card
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppTheme.purplePrimary.withOpacity(0.32),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'FULL SONG WAVEFORM',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.bgElevated,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Cut Length: ${clipSec}s',
                          style: const TextStyle(
                            color: AppTheme.purpleGlow,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 1. Full Song Start-to-End Interactive Waveform Area
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final waveWidth = constraints.maxWidth;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: (d) => _onWaveDragStart(d, waveWidth),
                        onHorizontalDragUpdate: (d) => _onWaveDragUpdate(d, waveWidth),
                        onHorizontalDragEnd: _onWaveDragEnd,
                        child: Container(
                          height: 126,
                          width: waveWidth,
                          decoration: BoxDecoration(
                            color: AppTheme.bgDark.withOpacity(0.55),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.06),
                            ),
                          ),
                          child: CustomPaint(
                            painter: _FullSongWaveformPainter(
                              heights: _waveformHeights,
                              startRatio: startRatio,
                              endRatio: endRatio,
                              playRatio: playRatio,
                              isPlaying: isPreviewPlaying,
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // 2. Starting Time & Ending Time IN BETWEEN Wave Area & Slider
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppTheme.bgElevated.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.purplePrimary.withOpacity(0.28),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.first_page_rounded,
                              color: AppTheme.purpleGlow,
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'START TIME',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                Text(
                                  _formatMs(_startMs),
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.bgDark.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '00:00  •  ${_formatShort(_totalMs)}',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'END TIME',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                Text(
                                  _formatMs(_endMs),
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.last_page_rounded,
                              color: AppTheme.purpleGlow,
                              size: 18,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 6),

                  // 3. Smooth Dual-Thumb Trimmer Slider
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 6,
                      activeTrackColor: AppTheme.purpleGlow,
                      inactiveTrackColor: AppTheme.bgElevated,
                      rangeThumbShape: const RoundRangeSliderThumbShape(
                        enabledThumbRadius: 9.5,
                      ),
                      overlayColor: AppTheme.purplePrimary.withOpacity(0.24),
                    ),
                    child: RangeSlider(
                      values: RangeValues(
                        _startMs.toDouble(),
                        _endMs.toDouble(),
                      ),
                      min: 0,
                      max: _totalMs.toDouble(),
                      onChanged: (values) {
                        final newStart = values.start.round();
                        final newEnd = values.end.round();
                        if (newEnd - newStart >= 1000) {
                          setState(() {
                            _startMs = newStart;
                            _endMs = newEnd;
                          });
                          _audioProvider.updateRingtonePreviewBounds(
                            startMs: _startMs,
                            endMs: _endMs,
                          );
                        }
                      },
                      onChangeEnd: (_) {
                        if (isPreviewPlaying) {
                          _audioProvider.seekRingtonePreview(_startMs);
                        }
                      },
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Fine-Tune +/- 0.5s Controls
                  Row(
                    children: [
                      Expanded(
                        child: _nudgeBox(
                          label: 'ADJUST START',
                          onMinus: () => _nudgeStart(-500),
                          onPlus: () => _nudgeStart(500),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _nudgeBox(
                          label: 'ADJUST END',
                          onMinus: () => _nudgeEnd(-500),
                          onPlus: () => _nudgeEnd(500),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Loop Preview Play/Pause Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _togglePreview,
                      icon: Icon(
                        isPreviewPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                        size: 24,
                      ),
                      label: Text(
                        isPreviewPlaying
                            ? 'Stop Slice Preview'
                            : 'Preview Selected Slice (${clipSec}s)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isPreviewPlaying
                            ? AppTheme.purplePrimary
                            : AppTheme.bgElevated,
                        foregroundColor: Colors.white,
                        side: const BorderSide(
                          color: AppTheme.purplePrimary,
                          width: 1.4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Output Ringtone Name Input
            const Text(
              'RINGTONE TITLE',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: AppTheme.textPrimary),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppTheme.bgCard,
                prefixIcon: const Icon(
                  Icons.edit_rounded,
                  color: AppTheme.purpleGlow,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 22),

            // Export & Set Actions
            if (_isExporting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: AppTheme.purpleGlow),
                ),
              )
            else ...[
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: () => _exportClip(RingtoneSaveMode.ringtone),
                  icon: const Icon(Icons.ring_volume_rounded),
                  label: const Text(
                    'Set as Phone Ringtone',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.purplePrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _exportClip(RingtoneSaveMode.saveOnly),
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('Save Audio'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.bgElevated,
                        foregroundColor: AppTheme.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _exportClip(RingtoneSaveMode.alarm),
                      icon: const Icon(Icons.alarm_rounded, size: 18),
                      label: const Text('Set Alarm'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.bgElevated,
                        foregroundColor: AppTheme.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nudgeBox({
    required String label,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.bgElevated,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            onTap: onMinus,
            borderRadius: BorderRadius.circular(20),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(
                Icons.remove_circle_outline_rounded,
                color: AppTheme.purpleGlow,
                size: 22,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          InkWell(
            onTap: onPlus,
            borderRadius: BorderRadius.circular(20),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(
                Icons.add_circle_outline_rounded,
                color: AppTheme.purpleGlow,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FullSongWaveformPainter extends CustomPainter {
  final List<double> heights;
  final double startRatio;
  final double endRatio;
  final double playRatio;
  final bool isPlaying;

  _FullSongWaveformPainter({
    required this.heights,
    required this.startRatio,
    required this.endRatio,
    required this.playRatio,
    required this.isPlaying,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final startX = startRatio * size.width;
    final endX = endRatio * size.width;

    final windowRect = Rect.fromLTRB(startX, 0, endX, size.height);
    final windowPaint = Paint()
      ..color = AppTheme.purplePrimary.withOpacity(0.20);
    canvas.drawRect(windowRect, windowPaint);

    final count = heights.length;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.58).clamp(2.0, 5.0);
    final centerY = size.height / 2;

    for (int i = 0; i < count; i++) {
      final ratio = (i + 0.5) / count;
      final x = ratio * size.width;
      final inWindow = ratio >= startRatio && ratio <= endRatio;
      final barH = heights[i] * (size.height - 26);

      final paint = Paint()
        ..color = inWindow
            ? AppTheme.purpleGlow
            : AppTheme.textSecondary.withOpacity(0.24)
        ..strokeWidth = barWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(x, centerY - barH / 2),
        Offset(x, centerY + barH / 2),
        paint,
      );
    }

    final boundaryPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2;
    canvas.drawLine(Offset(startX, 0), Offset(startX, size.height), boundaryPaint);
    canvas.drawLine(Offset(endX, 0), Offset(endX, size.height), boundaryPaint);

    final handlePaint = Paint()..color = AppTheme.purpleGlow;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(startX, centerY), width: 10, height: 34),
        const Radius.circular(5),
      ),
      handlePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(endX, centerY), width: 10, height: 34),
        const Radius.circular(5),
      ),
      handlePaint,
    );

    if (isPlaying) {
      final playX = (playRatio * size.width).clamp(startX, endX);
      final playPaint = Paint()
        ..color = Colors.amberAccent
        ..strokeWidth = 2.2;
      canvas.drawLine(Offset(playX, 4), Offset(playX, size.height - 4), playPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FullSongWaveformPainter oldDelegate) => true;
}