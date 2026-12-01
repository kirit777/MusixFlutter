import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

class BeatFrame {
  final double bass;
  final double mid;
  final bool isKick;

  const BeatFrame({
    required this.bass,
    required this.mid,
    required this.isKick,
  });

  static const BeatFrame idle = BeatFrame(bass: 0.0, mid: 0.0, isKick: false);
}

class BeatDetectorService {
  static const MethodChannel _methodChannel =
      MethodChannel('com.kirit.musix/visualizer');
  static const EventChannel _eventChannel =
      EventChannel('com.kirit.musix/beat_stream');

  final ValueNotifier<BeatFrame> beatNotifier =
      ValueNotifier<BeatFrame>(BeatFrame.idle);

  StreamSubscription<dynamic>? _nativeSub;
  Timer? _fallbackTimer;
  bool _nativeAttached = false;
  int? _currentSessionId;
  double _smoothBass = 0.0;
  double _smoothMid = 0.0;
  double _fallbackPhase = 0.0;

  void bindToPlayer(AudioPlayer player) {
    _nativeSub?.cancel();
    _nativeSub = _eventChannel.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        final rawBass = (event['bass'] as num?)?.toDouble() ?? 0.0;
        final rawMid = (event['mid'] as num?)?.toDouble() ?? 0.0;
        final isKick = (event['isKick'] as bool?) ?? false;

        // Fast attack, smooth decay for fluid light animation
        _smoothBass = rawBass > _smoothBass
            ? _smoothBass * 0.25 + rawBass * 0.75
            : _smoothBass * 0.82 + rawBass * 0.18;
        _smoothMid = rawMid > _smoothMid
            ? _smoothMid * 0.3 + rawMid * 0.7
            : _smoothMid * 0.84 + rawMid * 0.16;

        beatNotifier.value = BeatFrame(
          bass: _smoothBass.clamp(0.0, 1.0),
          mid: _smoothMid.clamp(0.0, 1.0),
          isKick: isKick,
        );
      }
    }, onError: (_) {
      _nativeAttached = false;
    });

    if (Platform.isAndroid) {
      player.androidAudioSessionIdStream.listen((sessionId) async {
        if (sessionId != null && sessionId > 0) {
          _currentSessionId = sessionId;
          await retryAttach(player);
        }
      });
    }

    player.playingStream.listen((playing) async {
      if (playing) {
        if (!_nativeAttached && _currentSessionId != null) {
          await retryAttach(player);
        }
        _startFallbackLoopIfNeeded(player);
      } else {
        _fallbackTimer?.cancel();
        _smoothBass = 0.0;
        _smoothMid = 0.0;
        beatNotifier.value = BeatFrame.idle;
      }
    });
  }

  Future<void> retryAttach(AudioPlayer player) async {
    if (!Platform.isAndroid) return;
    final sid = _currentSessionId ?? player.androidAudioSessionId;
    if (sid == null || sid <= 0) return;

    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'attachSession',
        {'sessionId': sid},
      );
      _nativeAttached = ok ?? false;
      if (_nativeAttached) {
        _fallbackTimer?.cancel();
      } else if (player.playing) {
        _startFallbackLoopIfNeeded(player);
      }
    } catch (_) {
      _nativeAttached = false;
    }
  }

  /// Rhythmic harmonic fallback if RECORD_AUDIO permission is denied by user
  void _startFallbackLoopIfNeeded(AudioPlayer player) {
    if (_nativeAttached) return;
    _fallbackTimer?.cancel();
    _fallbackTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (_nativeAttached || !player.playing) return;
      _fallbackPhase += 0.14;
      final kickWave = pow(max(0.0, sin(_fallbackPhase)), 4).toDouble();
      final subWave = 0.35 + 0.35 * sin(_fallbackPhase * 0.5);
      final bass = (0.2 + 0.65 * kickWave + 0.15 * subWave).clamp(0.0, 1.0);
      final mid = (0.25 + 0.55 * sin(_fallbackPhase * 1.5 + 0.8).abs()).clamp(0.0, 1.0);

      beatNotifier.value = BeatFrame(
        bass: bass,
        mid: mid,
        isKick: kickWave > 0.86,
      );
    });
  }

  void dispose() {
    _fallbackTimer?.cancel();
    _nativeSub?.cancel();
    if (Platform.isAndroid) {
      _methodChannel.invokeMethod('release').catchError((_) {});
    }
    beatNotifier.dispose();
  }
}