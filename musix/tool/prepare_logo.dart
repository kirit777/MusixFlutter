import 'dart:io';
import 'dart:ui' as ui;

Future<void> main() async {
  final source = File('assets/icon/app_logo.png');
  if (!await source.exists()) {
    stderr.writeln('ERROR: Place your custom logo image at assets/icon/app_logo.png first.');
    exit(1);
  }

  final resDrawableDir = Directory('android/app/src/main/res/drawable');
  await resDrawableDir.create(recursive: true);

  // 1. Copy full-color logo for notification large icon fallback
  await source.copy('${resDrawableDir.path}/notification_logo.png');
  stdout.writeln('Copied full-color logo to android/app/src/main/res/drawable/notification_logo.png');

  // 2. Build 96x96 white-alpha notification bar small icon
  final bytes = await source.readAsBytes();
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: 96,
    targetHeight: 96,
  );
  final frame = await codec.getNextFrame();
  final byteData = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);

  if (byteData != null) {
    final rgba = byteData.buffer.asUint8List();
    // Detect corner background color in case image has a solid background
    final bgR = rgba[0];
    final bgG = rgba[1];
    final bgB = rgba[2];
    final bgA = rgba[3];
    final hasSolidBg = bgA > 200;

    for (int i = 0; i < rgba.length; i += 4) {
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      final a = rgba[i + 3];

      int outAlpha = a;
      if (hasSolidBg) {
        final diff = (r - bgR).abs() + (g - bgG).abs() + (b - bgB).abs();
        if (diff < 55) {
          outAlpha = 0;
        }
      }

      // Android status bar icons require pure white RGB with alpha mask
      rgba[i] = 255;
      rgba[i + 1] = 255;
      rgba[i + 2] = 255;
      rgba[i + 3] = outAlpha;
    }

    final completer = ui.ImmutableBuffer.fromUint8List(rgba);
    final buffer = await completer;
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: 96,
      height: 96,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final maskCodec = await descriptor.instantiateCodec();
    final maskFrame = await maskCodec.getNextFrame();
    final pngData = await maskFrame.image.toByteData(format: ui.ImageByteFormat.png);
    if (pngData != null) {
      final statFile = File('${resDrawableDir.path}/ic_stat_musix.png');
      await statFile.writeAsBytes(pngData.buffer.asUint8List());
      stdout.writeln('Generated notification bar icon at ${statFile.path}');
    }
  }
}