import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AlbumGlowColors {
  final Color dominant;
  final Color accent;

  const AlbumGlowColors({
    required this.dominant,
    required this.accent,
  });

  static const AlbumGlowColors defaultPurple = AlbumGlowColors(
    dominant: Color(0xFF3B1E82),
    accent: AppTheme.purpleGlow,
  );
}

class ColorExtractor {
  static Future<AlbumGlowColors> extractFromBytes(Uint8List? bytes) async {
    if (bytes == null || bytes.isEmpty) {
      return AlbumGlowColors.defaultPurple;
    }

    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 32,
        targetHeight: 32,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return AlbumGlowColors.defaultPurple;

      final rgba = data.buffer.asUint8List();
      double bestScore = -1;
      Color bestColor = const Color(0xFF3B1E82);

      for (int i = 0; i < rgba.length; i += 4) {
        final r = rgba[i];
        final g = rgba[i + 1];
        final b = rgba[i + 2];
        final a = rgba[i + 3];
        if (a < 180) continue;

        final c = Color.fromARGB(255, r, g, b);
        final hsl = HSLColor.fromColor(c);

        // Favor rich, saturated mid-tone colors suitable for a dark UI aura
        if (hsl.lightness < 0.14 || hsl.lightness > 0.85) continue;
        final lightnessScore = 1.0 - (hsl.lightness - 0.45).abs() * 1.6;
        final score = hsl.saturation * 2.2 + lightnessScore;

        if (score > bestScore) {
          bestScore = score;
          bestColor = c;
        }
      }

      if (bestScore < 0.35) {
        return AlbumGlowColors.defaultPurple;
      }

      final hslBest = HSLColor.fromColor(bestColor);
      final deepGlow = hslBest
          .withSaturation((hslBest.saturation * 0.95).clamp(0.45, 0.95))
          .withLightness(0.32)
          .toColor();
      final brightAccent = hslBest
          .withSaturation((hslBest.saturation * 1.05).clamp(0.55, 1.0))
          .withLightness(0.68)
          .toColor();

      return AlbumGlowColors(
        dominant: deepGlow,
        accent: brightAccent,
      );
    } catch (_) {
      return AlbumGlowColors.defaultPurple;
    }
  }
}