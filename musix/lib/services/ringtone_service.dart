import 'package:flutter/services.dart';

enum RingtoneSaveMode {
  saveOnly(0),
  ringtone(1),
  notification(2),
  alarm(4);

  final int typeCode;
  const RingtoneSaveMode(this.typeCode);
}

class RingtoneService {
  static const MethodChannel _channel = MethodChannel('com.kirit.musix/ringtone');

  Future<bool> canWriteSettings() async {
    final res = await _channel.invokeMethod<bool>('canWriteSettings');
    return res ?? false;
  }

  Future<void> openWriteSettings() async {
    await _channel.invokeMethod('openWriteSettings');
  }

  Future<String?> trimAndSave({
    required String sourcePath,
    required String title,
    required int startMs,
    required int endMs,
    required RingtoneSaveMode mode,
  }) async {
    return await _channel.invokeMethod<String>('trimAndSaveRingtone', {
      'sourcePath': sourcePath,
      'title': title,
      'startMs': startMs,
      'endMs': endMs,
      'ringtoneType': mode.typeCode,
    });
  }
}