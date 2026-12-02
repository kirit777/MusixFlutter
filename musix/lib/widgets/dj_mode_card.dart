import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';

class DjModeCard extends StatefulWidget {
  const DjModeCard({super.key});

  @override
  State<DjModeCard> createState() => _DjModeCardState();
}

class _DjModeCardState extends State<DjModeCard>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  bool _showDjView = false;
  late final AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final isDjPlaying = provider.isDjMode;
    final isAudioPlaying = provider.player.playing;
    final songs = provider.filteredSongs;
    final selectedMode = provider.djSnippetSeconds; // 0 = Random Time, -1 = Famous
    final contextName = provider.currentTabContextName;

    const options = [
      {'label': 'Random Time', 'value': 0},
      {'label': 'Famous', 'value': -1},
    ];

    final activeDj = isDjPlaying || _showDjView;
    final activeSource =
        isDjPlaying ? provider.djActiveSourceLabel : contextName;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3E187A), Color(0xFF230E4A), Color(0xFF150B2E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFA855F7).withOpacity(0.75),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B3DFF).withOpacity(0.32),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: [
            // Glossy Purple Vinyl Disc Peeking From Bottom-Right Corner
            if (_isExpanded)
              Positioned(
                right: -34,
                bottom: -16,
                child: IgnorePointer(
                  child: SizedBox(
                    width: 108,
                    height: 108,
                    child: CustomPaint(
                      painter: _GlossyPurpleVinylPainter(),
                    ),
                  ),
                ),
              ),

            // Foreground Card Content
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: _isExpanded ? 14 : 10,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Top Header Row (Never clips or truncates awkwardly)
                  InkWell(
                    onTap: () => setState(() => _isExpanded = !_isExpanded),
                    borderRadius: BorderRadius.circular(14),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF5826A8).withOpacity(0.75),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFC084FC).withOpacity(0.45),
                            ),
                          ),
                          child: Icon(
                            activeDj
                                ? Icons.album_rounded
                                : Icons.shuffle_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeDj
                                    ? 'DJ Mashup Mode'
                                    : 'Offline Mix & DJ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (isDjPlaying)
                                ValueListenableBuilder<int>(
                                  valueListenable: provider.djCountdownNotifier,
                                  builder: (_, remaining, __) {
                                    final modeTag = selectedMode == -1
                                        ? 'Famous'
                                        : 'Random Time';
                                    return Text(
                                      '$modeTag • Next in ${remaining}s ($activeSource)',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFD8B4FE),
                                        fontSize: 11.5,
                                        height: 1.2,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    );
                                  },
                                )
                              else
                                Text(
                                  'Source: $activeSource',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.78),
                                    fontSize: 11.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Action Pill Button
                        SizedBox(
                          height: 34,
                          child: ElevatedButton.icon(
                            onPressed:
                                (songs.isEmpty && provider.indiaSongs.isEmpty)
                                    ? null
                                    : () {
                                        if (isDjPlaying) {
                                          provider.stopDjMode();
                                        } else if (_showDjView) {
                                          provider.startDjMode();
                                        } else if (songs.isNotEmpty) {
                                          provider.playSongs(
                                            songs,
                                            initialIndex: 0,
                                            shuffle: true,
                                          );
                                        }
                                      },
                            icon: Icon(
                              isDjPlaying
                                  ? Icons.stop_rounded
                                  : (_showDjView
                                      ? Icons.bolt_rounded
                                      : Icons.shuffle_rounded),
                              size: 16,
                            ),
                            label: Text(
                              isDjPlaying
                                  ? 'Stop'
                                  : (_showDjView ? 'Start DJ' : 'Shuffle'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDjPlaying
                                  ? Colors.redAccent
                                  : const Color(0xFF9333EA),
                              foregroundColor: Colors.white,
                              elevation: 4,
                              shadowColor:
                                  const Color(0xFFA855F7).withOpacity(0.6),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _isExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Collapsible Expanded Controls
                  AnimatedCrossFade(
                    firstChild:
                        const SizedBox(width: double.infinity, height: 0),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Dedicated Symmetrical Neon Audio Wave Strip (Zero Text Overlap)
                          SizedBox(
                            width: double.infinity,
                            height: 32,
                            child: AnimatedBuilder(
                              animation: _waveController,
                              builder: (_, __) {
                                return CustomPaint(
                                  painter: _CardSpectrumPainter(
                                    phase: _waveController.value * 2 * pi,
                                    isActive: isDjPlaying || isAudioPlaying,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Mode Selector Row (Responsive on all screen widths)
                          Row(
                            children: [
                              const Text(
                                'Mode:',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0E081D)
                                        .withOpacity(0.85),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFFA855F7)
                                          .withOpacity(0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: _modeSwitchButton(
                                          label: 'Normal Mix',
                                          icon: Icons.music_note_rounded,
                                          active: !_showDjView,
                                          onTap: () => setState(
                                              () => _showDjView = false),
                                        ),
                                      ),
                                      Flexible(
                                        child: _modeSwitchButton(
                                          label: 'DJ Mashup',
                                          icon: Icons.bolt_rounded,
                                          active: _showDjView,
                                          onTap: () => setState(
                                              () => _showDjView = true),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Bottom Controls Padded Clear of the Right-Edge Vinyl Disc
                          Padding(
                            padding: const EdgeInsets.only(right: 68),
                            child: _showDjView
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      const Text(
                                        'Cut:',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: options.map((opt) {
                                            final val = opt['value'] as int;
                                            final active = selectedMode == val;
                                            return GestureDetector(
                                              onTap: () => provider
                                                  .setDjSnippetSeconds(val),
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                    milliseconds: 180),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  gradient: active
                                                      ? AppTheme.primaryGradient
                                                      : null,
                                                  color: active
                                                      ? null
                                                      : const Color(0xFF0E081D)
                                                          .withOpacity(0.85),
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: active
                                                        ? const Color(
                                                            0xFFE9D5FF)
                                                        : const Color(
                                                                0xFFA855F7)
                                                            .withOpacity(0.35),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      val == -1
                                                          ? Icons
                                                              .local_fire_department_rounded
                                                          : Icons
                                                              .shuffle_rounded,
                                                      size: 14,
                                                      color: Colors.white,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      opt['label'] as String,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    ],
                                  )
                                : Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 22,
                                        height: 22,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Color(0xFF9333EA),
                                        ),
                                        child: const Icon(
                                          Icons.music_note_rounded,
                                          color: Colors.white,
                                          size: 13,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${songs.length} local tracks ready • Tap Shuffle to play randomly',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.9),
                                            fontSize: 12,
                                            height: 1.25,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                    crossFadeState: _isExpanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 240),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeSwitchButton({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.primaryGradient : null,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: active ? Colors.white : AppTheme.textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? Colors.white : AppTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders a clean, centered, symmetric neon wave & equalizer bar strip
class _CardSpectrumPainter extends CustomPainter {
  final double phase;
  final bool isActive;

  const _CardSpectrumPainter({
    required this.phase,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const int bars = 54;
    final step = size.width / bars;
    final centerY = size.height / 2;

    // Subtle baseline glow line across the center
    final linePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          const Color(0xFFC084FC).withOpacity(0.45),
          const Color(0xFFE9D5FF).withOpacity(0.75),
          const Color(0xFFC084FC).withOpacity(0.45),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(0, centerY), Offset(size.width, centerY), linePaint);

    final barPaint = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < bars; i++) {
      final t = i / (bars - 1);
      // Smooth bell-curve taper at left & right edges
      final edgeEnvelope = pow(sin(t * pi), 1.35).toDouble();
      final symDist = (t - 0.5).abs() * 2.0;

      final w1 = 0.5 + 0.5 * cos(symDist * pi * 3.5 - phase * 2);
      final w2 = 0.5 + 0.5 * sin(symDist * pi * 7.0 + phase * 3);
      final dynamicFactor = isActive ? (0.32 + 0.68 * (0.6 * w1 + 0.4 * w2)) : 0.38;

      final halfHeight =
          ((size.height * 0.46) * edgeEnvelope * dynamicFactor).clamp(1.5, size.height * 0.48);
      final x = i * step + step / 2;

      barPaint.color = Color.lerp(
        const Color(0xFF9333EA),
        const Color(0xFFF3E8FF),
        edgeEnvelope * dynamicFactor,
      )!
          .withOpacity(0.25 + 0.65 * edgeEnvelope);

      canvas.drawLine(
        Offset(x, centerY - halfHeight),
        Offset(x, centerY + halfHeight),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CardSpectrumPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.isActive != isActive;
}

class _GlossyPurpleVinylPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final discPaint = Paint()
      ..shader = SweepGradient(
        colors: const [
          Color(0xFF1F0C3D),
          Color(0xFF9333EA),
          Color(0xFF230E4A),
          Color(0xFFC084FC),
          Color(0xFF1F0C3D),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, discPaint);

    final groovePaint = Paint()
      ..color = Colors.white.withOpacity(0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (double r = radius * 0.42; r < radius * 0.94; r += 4.2) {
      canvas.drawCircle(center, r, groovePaint);
    }

    canvas.drawCircle(
      center,
      radius * 0.34,
      Paint()..color = const Color(0xFFA855F7),
    );
    canvas.drawCircle(
      center,
      radius * 0.11,
      Paint()..color = const Color(0xFF150B2E),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}