import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../models/playlist_model.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import 'playlist_detail_screen.dart';
import 'playlists_tab.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _isProcessing = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onBarcodeDetected(BarcodeCapture capture) async {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;

      final parsed = UserPlaylist.parseShareInput(raw);
      if (parsed == null || parsed.songs.isEmpty) continue;

      setState(() => _isProcessing = true);
      await _scannerController.stop();

      if (!mounted) return;
      final provider = context.read<AudioProvider>();
      final imported = await provider.importSharedPlaylist(raw);

      if (!mounted) return;
      if (imported != null) {
        // Clear notifier so HomeScreen doesn't push a second route
        provider.importedPlaylistNotifier.value = null;
        final colors =
            kPlaylistGradients[imported.colorIndex % kPlaylistGradients.length];

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved "${imported.name}" from QR!'),
            backgroundColor: AppTheme.purpleVibrant,
          ),
        );

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PlaylistDetailScreen(
              title: imported.name,
              subtitle: 'Scanned QR Playlist',
              gradientColors: colors,
              userPlaylistId: imported.id,
            ),
          ),
        );
      } else {
        setState(() => _isProcessing = false);
        await _scannerController.start();
      }
      break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('Scan Playlist QR'),
        actions: [
          IconButton(
            onPressed: () async {
              await _scannerController.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _torchOn ? AppTheme.purpleGlow : Colors.white,
            ),
          ),
        ],
      ),
      body: Stack(
        alignment: Alignment.center,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _onBarcodeDetected,
          ),

          // Neon Purple Scan Target Frame
          Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: const Color(0xFFC084FC),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B3DFF).withOpacity(0.45),
                  blurRadius: 28,
                ),
              ],
            ),
          ),

          Positioned(
            bottom: 48,
            left: 24,
            right: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.bgCard.withOpacity(0.9),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppTheme.purplePrimary.withOpacity(0.5),
                ),
              ),
              child: const Text(
                'Point your camera at a friend\'s Musix Playlist QR code to save and stream their songs instantly.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}