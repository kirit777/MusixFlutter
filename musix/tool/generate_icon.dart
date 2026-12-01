import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

void main() {
  const int size = 1024;
  final Uint8List rgba = Uint8List(size * size * 4);

  const double cx = size / 2.0;
  const double cy = size / 2.0;

  // Equalizer bar definitions (xCenter, halfWidth, halfHeight)
  const bars = [
    [332.0, 26.0, 95.0],
    [422.0, 26.0, 175.0],
    [512.0, 26.0, 235.0],
    [602.0, 26.0, 160.0],
    [692.0, 26.0, 105.0],
  ];

  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      final double dx = x - cx;
      final double dy = y - cy;
      final double dist = sqrt(dx * dx + dy * dy);

      // Base Midnight Navy -> Deep Purple gradient
      final double t = ((x + y) / (2.0 * size)).clamp(0.0, 1.0);
      double r = 11 + (28 - 11) * t;
      double g = 9 + (16 - 9) * t;
      double b = 26 + (68 - 26) * t;

      // Ambient purple radial aura
      final double aura = exp(-(dist * dist) / (2.0 * 310.0 * 310.0));
      r += 110 * aura;
      g += 45 * aura;
      b += 210 * aura;

      // Glowing outer circle badge (radius 370)
      if (dist <= 372) {
        final double edge = (372.0 - dist).clamp(0.0, 2.0) / 2.0;
        final double grad = ((dx + dy + 740) / 1480.0).clamp(0.0, 1.0);
        final double badgeR = 115 + (175 - 115) * grad;
        final double badgeG = 48 + (85 - 48) * grad;
        final double badgeB = 235 + (247 - 235) * grad;

        r = r * (1 - edge) + badgeR * edge;
        g = g * (1 - edge) + badgeG * edge;
        b = b * (1 - edge) + badgeB * edge;
      }

      // Subtle inner ring highlight
      final double ringDist = (dist - 344).abs();
      if (ringDist < 3.0) {
        final double ringAlpha = (1.0 - ringDist / 3.0) * 0.28;
        r = r * (1 - ringAlpha) + 255 * ringAlpha;
        g = g * (1 - ringAlpha) + 255 * ringAlpha;
        b = b * (1 - ringAlpha) + 255 * ringAlpha;
      }

      // Crisp white rounded equalizer waveform bars
      for (final bar in bars) {
        final double bx = bar[0];
        final double hw = bar[1];
        final double hh = bar[2];

        final double qx = (x - bx).abs() - (hw - 24);
        final double qy = (y - cy).abs() - (hh - 24);
        final double outside =
            sqrt(max(qx, 0.0) * max(qx, 0.0) + max(qy, 0.0) * max(qy, 0.0));
        final double sdf = outside + min(max(qx, qy), 0.0) - 24.0;

        if (sdf <= 1.5) {
          final double alpha = ((1.5 - sdf) / 2.0).clamp(0.0, 1.0);
          r = r * (1 - alpha) + 255 * alpha;
          g = g * (1 - alpha) + 255 * alpha;
          b = b * (1 - alpha) + 255 * alpha;
        }
      }

      final int idx = (y * size + x) * 4;
      rgba[idx] = r.clamp(0, 255).toInt();
      rgba[idx + 1] = g.clamp(0, 255).toInt();
      rgba[idx + 2] = b.clamp(0, 255).toInt();
      rgba[idx + 3] = 255;
    }
  }

  final pngBytes = _encodePng(size, size, rgba);
  final file = File('assets/icon/app_icon.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(pngBytes);
  stdout.writeln('Generated ${file.path} (${pngBytes.length} bytes)');
}

Uint8List _encodePng(int width, int height, Uint8List rgba) {
  final raw = BytesBuilder(copy: false);
  for (int y = 0; y < height; y++) {
    raw.addByte(0); // Filter: None
    final int rowStart = y * width * 4;
    raw.add(Uint8List.sublistView(rgba, rowStart, rowStart + width * 4));
  }

  final compressed = zlib.encode(raw.toBytes());
  final out = BytesBuilder(copy: false);

  // PNG Signature
  out.add([137, 80, 78, 71, 13, 10, 26, 10]);

  // IHDR
  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  _writeChunk(out, 'IHDR', ihdr.buffer.asUint8List());

  // IDAT
  _writeChunk(out, 'IDAT', compressed);

  // IEND
  _writeChunk(out, 'IEND', const []);

  return out.toBytes();
}

void _writeChunk(BytesBuilder out, String type, List<int> data) {
  final lenBytes = ByteData(4)..setUint32(0, data.length);
  out.add(lenBytes.buffer.asUint8List());

  final typeBytes = type.codeUnits;
  out.add(typeBytes);
  out.add(data);

  final crcInput = Uint8List(typeBytes.length + data.length);
  crcInput.setAll(0, typeBytes);
  crcInput.setAll(typeBytes.length, data);

  final crc = ByteData(4)..setUint32(0, _crc32(crcInput));
  out.add(crc.buffer.asUint8List());
}

int _crc32(Uint8List bytes) {
  int crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (int i = 0; i < 8; i++) {
      if ((crc & 1) != 0) {
        crc = (crc >>> 1) ^ 0xEDB88320;
      } else {
        crc = crc >>> 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}