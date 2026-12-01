import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';

class EqualizerScreen extends StatelessWidget {
  const EqualizerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final enabled = provider.eqEnabled;
    final gains = provider.bandGains;
    final labels = provider.bandLabels;
    final minDb = provider.eqMinDb;
    final maxDb = provider.eqMaxDb;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Equalizer & Effects'),
        actions: [
          TextButton(
            onPressed: provider.resetEqualizer,
            child: const Text(
              'Reset',
              style: TextStyle(
                color: AppTheme.purpleGlow,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Master Equalizer Enable Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                gradient: enabled ? AppTheme.primaryGradient : AppTheme.cardGradient,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: enabled
                      ? AppTheme.purpleGlow.withOpacity(0.6)
                      : Colors.white.withOpacity(0.08),
                ),
                boxShadow: enabled
                    ? [
                        BoxShadow(
                          color: AppTheme.purpleVibrant.withOpacity(0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : [],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.equalizer_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Studio Equalizer',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          enabled
                              ? 'Active • ${provider.eqPreset} Profile'
                              : 'Turn on to customize sound frequencies',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.82),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: enabled,
                    activeColor: Colors.white,
                    activeTrackColor: AppTheme.bgDark,
                    onChanged: provider.setEqEnabled,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Preset Selector Chips
            const Text(
              'SOUND PRESETS',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: AudioProvider.eqPresets.keys.map((preset) {
                  final isSelected = provider.eqPreset == preset;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(preset),
                      selected: isSelected,
                      selectedColor: AppTheme.purplePrimary,
                      backgroundColor: AppTheme.bgCard,
                      side: BorderSide(
                        color: isSelected
                            ? AppTheme.purpleGlow
                            : Colors.white.withOpacity(0.08),
                      ),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppTheme.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      onSelected: (_) => provider.applyEqPreset(preset),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 22),

            // Live Frequency Response Curve Visualizer + Vertical Band Sliders
            Container(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppTheme.purplePrimary.withOpacity(0.28),
                ),
              ),
              child: Column(
                children: [
                  // Smooth Frequency Curve Preview
                  SizedBox(
                    height: 85,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _EqCurvePainter(
                        gains: gains,
                        minDb: minDb,
                        maxDb: maxDb,
                        enabled: enabled,
                      ),
                    ),
                  ),
                  const Divider(color: Colors.white10, height: 22),

                  // Vertical Band Sliders
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(gains.length, (i) {
                      final gain = gains[i];
                      final label = i < labels.length ? labels[i] : 'Band ${i + 1}';
                      return Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(1)}dB',
                              style: TextStyle(
                                color: enabled
                                    ? AppTheme.purpleGlow
                                    : AppTheme.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 190,
                              child: RotatedBox(
                                quarterTurns: 3,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 5,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 8,
                                    ),
                                    activeTrackColor: enabled
                                        ? AppTheme.purplePrimary
                                        : AppTheme.textSecondary.withOpacity(0.4),
                                    inactiveTrackColor: AppTheme.bgElevated,
                                    thumbColor: enabled
                                        ? Colors.white
                                        : AppTheme.textSecondary,
                                  ),
                                  child: Slider(
                                    value: gain.clamp(minDb, maxDb),
                                    min: minDb,
                                    max: maxDb,
                                    onChanged: (val) => provider.setBandGain(i, val),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Bass & Loudness Enhancer Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withOpacity(0.07),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.speaker_rounded,
                        color: AppTheme.purpleGlow,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Bass & Loudness Boost',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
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
                          '+${provider.bassBoostDb.toStringAsFixed(1)} dB',
                          style: const TextStyle(
                            color: AppTheme.purpleGlow,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Slider(
                    value: provider.bassBoostDb,
                    min: 0.0,
                    max: 12.0,
                    onChanged: provider.setBassBoost,
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Off (0 dB)',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      Text(
                        'Max Punch (+12 dB)',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11.5,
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

class _EqCurvePainter extends CustomPainter {
  final List<double> gains;
  final double minDb;
  final double maxDb;
  final bool enabled;

  _EqCurvePainter({
    required this.gains,
    required this.minDb,
    required this.maxDb,
    required this.enabled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;

    // Center 0dB reference line
    final zeroPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), zeroPaint);

    if (gains.isEmpty) return;

    final points = <Offset>[];
    final stepX = size.width / (gains.length + 1);
    final range = (maxDb - minDb) == 0 ? 30.0 : (maxDb - minDb);

    for (int i = 0; i < gains.length; i++) {
      final norm = ((gains[i] - minDb) / range).clamp(0.0, 1.0);
      final y = size.height - (norm * (size.height - 16) + 8);
      points.add(Offset(stepX * (i + 1), y));
    }

    final path = Path()..moveTo(0, points.first.dy);
    for (int i = 0; i < points.length; i++) {
      if (i == 0) {
        path.lineTo(points[0].dx, points[0].dy);
      } else {
        final prev = points[i - 1];
        final curr = points[i];
        final midX = (prev.dx + curr.dx) / 2;
        path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
    }
    path.lineTo(size.width, points.last.dy);

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          (enabled ? AppTheme.purplePrimary : AppTheme.textSecondary)
              .withOpacity(0.35),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = enabled ? AppTheme.purpleGlow : AppTheme.textSecondary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, strokePaint);

    final dotPaint = Paint()
      ..color = enabled ? Colors.white : AppTheme.textSecondary;
    for (final pt in points) {
      canvas.drawCircle(pt, 4.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter oldDelegate) => true;
}