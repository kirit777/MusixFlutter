import 'dart:math';
import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgDark = Color(0xFF090612);
  static const Color bgCard = Color(0xFF140F26);
  static const Color bgElevated = Color(0xFF1E163B);
  static const Color purplePrimary = Color(0xFF8B3DFF);
  static const Color purpleVibrant = Color(0xFF7C3AED);
  static const Color purpleGlow = Color(0xFFC084FC);
  static const Color purpleNeon = Color(0xFFA855F7);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF9E96B8);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF281654), Color(0xFF140F26)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      primaryColor: purplePrimary,
      colorScheme: const ColorScheme.dark(
        primary: purplePrimary,
        secondary: purpleGlow,
        surface: bgCard,
        onPrimary: Colors.white,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: purpleNeon,
        inactiveTrackColor: bgElevated,
        thumbColor: purpleGlow,
        overlayColor: purplePrimary.withOpacity(0.25),
        trackHeight: 4.0,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}

/// Renders the smooth translucent neon purple silk waves seen in the background
class NeonSilkWavePainter extends CustomPainter {
  final double verticalCenterRatio;
  final double phase;

  const NeonSilkWavePainter({
    this.verticalCenterRatio = 0.48,
    this.phase = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseY = size.height * verticalCenterRatio;

    // Back soft ambient purple glow band
    final backWave = Path()..moveTo(0, baseY - 28);
    for (double x = 0; x <= size.width; x += 8) {
      final t = x / size.width;
      final y = baseY -
          24 +
          sin(t * pi * 2.1 + phase) * 32 +
          cos(t * pi * 1.2 - phase * 0.5) * 16;
      backWave.lineTo(x, y);
    }
    backWave
      ..lineTo(size.width, baseY + 130)
      ..lineTo(0, baseY + 130)
      ..close();

    final backPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF9333EA).withOpacity(0.32),
          const Color(0xFF6B21A8).withOpacity(0.12),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, baseY - 60, size.width, 190));
    canvas.drawPath(backWave, backPaint);

    // Front luminous silk ridge
    final frontWave = Path()..moveTo(0, baseY + 10);
    for (double x = 0; x <= size.width; x += 8) {
      final t = x / size.width;
      final y = baseY +
          10 +
          cos(t * pi * 1.8 - phase * 0.8) * 26 +
          sin(t * pi * 2.6 + phase) * 14;
      frontWave.lineTo(x, y);
    }
    frontWave
      ..lineTo(size.width, baseY + 150)
      ..lineTo(0, baseY + 150)
      ..close();

    final frontPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFC084FC).withOpacity(0.24),
          const Color(0xFF7C3AED).withOpacity(0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, baseY - 30, size.width, 180));
    canvas.drawPath(frontWave, frontPaint);
  }

  @override
  bool shouldRepaint(covariant NeonSilkWavePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.verticalCenterRatio != verticalCenterRatio;
}