import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lyric_line.dart';
import '../models/song_item.dart';

class LyricsService {
  static final RegExp _timeTagRegex = RegExp(
    r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );

  /// Resolution order:
  /// 1. Local sidecar `.lrc` file in the same directory
  /// 2. Embedded lyrics inside audio metadata (ID3v2 USLT, FLAC/OGG LYRICS, M4A ©lyr)
  /// 3. Previously fetched lyrics cached in SharedPreferences
  /// 4. Free LRCLIB API (exact match, then search fallback) -> saved to local cache
  Future<LyricsData?> getLyrics(
    SongItem song, {
    bool forceRefreshOnline = false,
  }) async {
    if (!forceRefreshOnline) {
      // 1. Check local .lrc sidecar file
      final lrcFileText = await _readSidecarLrcFile(song.filePath);
      if (lrcFileText != null && lrcFileText.trim().isNotEmpty) {
        return _parseRawLyrics(lrcFileText, source: 'Local .lrc File');
      }

      // 2. Check embedded metadata tags in the audio file
      final embeddedText = await _extractEmbeddedLyrics(song.filePath);
      if (embeddedText != null && embeddedText.trim().isNotEmpty) {
        return _parseRawLyrics(embeddedText, source: 'Embedded Tag');
      }

      // 3. Check local SharedPreferences cache
      final cached = await _readFromCache(song.id);
      if (cached != null) {
        return cached;
      }
    }

    // 4. Fallback to free LRCLIB API
    final onlineLyrics = await _fetchFromLrcLib(song);
    if (onlineLyrics != null && !onlineLyrics.isEmpty) {
      await _saveToCache(song.id, onlineLyrics);
      return onlineLyrics;
    }

    return null;
  }

  Future<String?> _readSidecarLrcFile(String audioPath) async {
    try {
      if (audioPath.isEmpty) return null;
      final dotIndex = audioPath.lastIndexOf('.');
      if (dotIndex <= 0) return null;

      final lrcPath = '${audioPath.substring(0, dotIndex)}.lrc';
      final file = File(lrcPath);
      if (await file.exists()) {
        return await file.readAsString();
      }
    } catch (e) {
      debugPrint('Sidecar LRC read error: $e');
    }
    return null;
  }

  Future<String?> _extractEmbeddedLyrics(String audioPath) async {
    try {
      if (audioPath.isEmpty) return null;
      final file = File(audioPath);
      if (!await file.exists()) return null;

      final lower = audioPath.toLowerCase();
      final raf = await file.open();
      final fileLen = await raf.length();
      // Read up to first 512 KB where metadata headers reside
      final readLen = fileLen > 524288 ? 524288 : fileLen;
      final bytes = await raf.read(readLen);
      await raf.close();

      if (lower.endsWith('.mp3')) {
        return _parseId3v2Lyrics(bytes);
      } else if (lower.endsWith('.flac') || lower.endsWith('.ogg')) {
        return _parseVorbisLyrics(bytes);
      } else if (lower.endsWith('.m4a') || lower.endsWith('.mp4')) {
        return _parseM4aLyrics(bytes);
      }
    } catch (e) {
      debugPrint('Embedded lyrics extraction error: $e');
    }
    return null;
  }

  /// Extracts USLT frame from ID3v2.3 / ID3v2.4 tags in MP3 files
  String? _parseId3v2Lyrics(Uint8List bytes) {
    if (bytes.length < 10) return null;
    if (bytes[0] != 0x49 || bytes[1] != 0x44 || bytes[2] != 0x33) {
      return null; // Not "ID3"
    }

    final version = bytes[3];
    if (version < 3 || version > 4) return null;

    final flags = bytes[5];
    final tagSize = ((bytes[6] & 0x7F) << 21) |
        ((bytes[7] & 0x7F) << 14) |
        ((bytes[8] & 0x7F) << 7) |
        (bytes[9] & 0x7F);

    int offset = 10;
    // Skip extended header if present
    if ((flags & 0x40) != 0 && offset + 4 <= bytes.length) {
      final extSize = version == 4
          ? (((bytes[offset] & 0x7F) << 21) |
              ((bytes[offset + 1] & 0x7F) << 14) |
              ((bytes[offset + 2] & 0x7F) << 7) |
              (bytes[offset + 3] & 0x7F))
          : ((bytes[offset] << 24) |
              (bytes[offset + 1] << 16) |
              (bytes[offset + 2] << 8) |
              bytes[offset + 3]);
      offset += extSize;
    }

    final limit = (10 + tagSize).clamp(0, bytes.length);

    while (offset + 10 <= limit) {
      if (bytes[offset] == 0) break; // Padding reached

      final frameId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final frameSize = version == 4
          ? (((bytes[offset + 4] & 0x7F) << 21) |
              ((bytes[offset + 5] & 0x7F) << 14) |
              ((bytes[offset + 6] & 0x7F) << 7) |
              (bytes[offset + 7] & 0x7F))
          : ((bytes[offset + 4] << 24) |
              (bytes[offset + 5] << 16) |
              (bytes[offset + 6] << 8) |
              bytes[offset + 7]);

      if (frameSize <= 0 || offset + 10 + frameSize > limit) break;

      if (frameId == 'USLT' && frameSize > 4) {
        final data = bytes.sublist(offset + 10, offset + 10 + frameSize);
        final encoding = data[0];
        // Bytes 1..3 are 3-char language code (e.g., "eng")
        int textStart = 4;

        if (encoding == 1 || encoding == 2) {
          // UTF-16 null-terminated content descriptor (0x00 0x00)
          while (textStart + 1 < data.length) {
            if (data[textStart] == 0 && data[textStart + 1] == 0) {
              textStart += 2;
              break;
            }
            textStart += 2;
          }
        } else {
          // ISO-8859-1 or UTF-8 single null byte terminator
          while (textStart < data.length && data[textStart] != 0) {
            textStart++;
          }
          if (textStart < data.length) textStart++;
        }

        if (textStart < data.length) {
          final rawTextBytes = data.sublist(textStart);
          return _decodeId3String(encoding, rawTextBytes);
        }
      }

      offset += 10 + frameSize;
    }

    return null;
  }

  String _decodeId3String(int encoding, Uint8List data) {
    if (data.isEmpty) return '';
    if (encoding == 3) {
      return utf8.decode(data, allowMalformed: true).replaceAll('\x00', '').trim();
    } else if (encoding == 1 || encoding == 2) {
      int start = 0;
      bool littleEndian = false;
      if (data.length >= 2) {
        if (data[0] == 0xFF && data[1] == 0xFE) {
          littleEndian = true;
          start = 2;
        } else if (data[0] == 0xFE && data[1] == 0xFF) {
          littleEndian = false;
          start = 2;
        }
      }
      final codeUnits = <int>[];
      for (int i = start; i + 1 < data.length; i += 2) {
        final unit = littleEndian
            ? (data[i] | (data[i + 1] << 8))
            : ((data[i] << 8) | data[i + 1]);
        if (unit != 0) codeUnits.add(unit);
      }
      return String.fromCharCodes(codeUnits).trim();
    } else {
      return latin1.decode(data, allowInvalid: true).replaceAll('\x00', '').trim();
    }
  }

  /// Extracts LYRICS= or UNSYNCEDLYRICS= Vorbis comments in FLAC / OGG
  String? _parseVorbisLyrics(Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final match = RegExp(
      r'(?:UNSYNCEDLYRICS|LYRICS)=([^\x00-\x08\x0B\x0C\x0E-\x1F]+)',
      caseSensitive: false,
    ).firstMatch(text);
    return match?.group(1)?.trim();
  }

  /// Extracts ©lyr atom text from M4A / MP4 containers
  String? _parseM4aLyrics(Uint8List bytes) {
    // "©lyr" in bytes: [0xA9, 0x6C, 0x79, 0x72]
    for (int i = 0; i + 24 < bytes.length; i++) {
      if (bytes[i] == 0xA9 &&
          bytes[i + 1] == 0x6C &&
          bytes[i + 2] == 0x79 &&
          bytes[i + 3] == 0x72) {
        // Inside ©lyr atom is a 'data' sub-atom: [size(4)][ 'data'(4) ][flags(8)][utf8 text]
        final dataAtomSize = (bytes[i + 4] << 24) |
            (bytes[i + 5] << 16) |
            (bytes[i + 6] << 8) |
            bytes[i + 7];
        final textStart = i + 20;
        final textEnd = (i + 4 + dataAtomSize).clamp(textStart, bytes.length);
        if (textEnd > textStart) {
          return utf8
              .decode(bytes.sublist(textStart, textEnd), allowMalformed: true)
              .trim();
        }
      }
    }
    return null;
  }

  Future<LyricsData?> _fetchFromLrcLib(SongItem song) async {
    try {
      final cleanTitle = _cleanMetadata(song.title);
      final cleanArtist =
          song.artist == 'Unknown Artist' ? '' : _cleanMetadata(song.artist);
      final cleanAlbum =
          song.album == 'Unknown Album' ? '' : _cleanMetadata(song.album);
      final durationSec = (song.durationMs / 1000).round();

      if (cleanTitle.isEmpty) return null;

      // 1. Try exact match endpoint
      if (cleanArtist.isNotEmpty) {
        final uri = Uri.https('lrclib.net', '/api/get', {
          'track_name': cleanTitle,
          'artist_name': cleanArtist,
          if (cleanAlbum.isNotEmpty) 'album_name': cleanAlbum,
          if (durationSec > 0) 'duration': durationSec.toString(),
        });

        final response = await http.get(
          uri,
          headers: {'User-Agent': 'MusixFlutterPlayer/1.0'},
        ).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final jsonMap = jsonDecode(response.body) as Map<String, dynamic>;
          final parsed = _extractFromLrcLibJson(jsonMap);
          if (parsed != null && !parsed.isEmpty) return parsed;
        }
      }

      // 2. Fallback to LRCLIB search endpoint
      final searchQuery =
          cleanArtist.isNotEmpty ? '$cleanTitle $cleanArtist' : cleanTitle;
      final searchUri = Uri.https('lrclib.net', '/api/search', {
        'q': searchQuery,
      });

      final searchResp = await http.get(
        searchUri,
        headers: {'User-Agent': 'MusixFlutterPlayer/1.0'},
      ).timeout(const Duration(seconds: 8));

      if (searchResp.statusCode == 200) {
        final results = jsonDecode(searchResp.body) as List<dynamic>;
        if (results.isNotEmpty) {
          // Prefer results that have syncedLyrics
          Map<String, dynamic>? best;
          for (final item in results) {
            final map = item as Map<String, dynamic>;
            final synced = (map['syncedLyrics'] as String?)?.trim() ?? '';
            if (synced.isNotEmpty) {
              best = map;
              break;
            }
          }
          best ??= results.first as Map<String, dynamic>;
          return _extractFromLrcLibJson(best);
        }
      }
    } catch (e) {
      debugPrint('LRCLIB fetch error: $e');
    }
    return null;
  }

  LyricsData? _extractFromLrcLibJson(Map<String, dynamic> jsonMap) {
    final synced = (jsonMap['syncedLyrics'] as String?)?.trim() ?? '';
    if (synced.isNotEmpty) {
      return _parseRawLyrics(synced, source: 'Online Synced');
    }
    final plain = (jsonMap['plainLyrics'] as String?)?.trim() ?? '';
    if (plain.isNotEmpty) {
      return _parseRawLyrics(plain, source: 'Online Lyrics');
    }
    return null;
  }

  String _cleanMetadata(String input) {
    return input
        .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
        .replaceAll(RegExp(r'\.(mp3|m4a|flac|wav|ogg)$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  LyricsData _parseRawLyrics(String raw, {required String source}) {
    final rawLines = raw.split(RegExp(r'\r?\n'));
    final timedLines = <LyricLine>[];

    for (final line in rawLines) {
      final matches = _timeTagRegex.allMatches(line).toList();
      if (matches.isEmpty) continue;

      final text = line.replaceAll(_timeTagRegex, '').trim();
      if (text.isEmpty) continue;

      for (final m in matches) {
        final minutes = int.tryParse(m.group(1) ?? '0') ?? 0;
        final seconds = int.tryParse(m.group(2) ?? '0') ?? 0;
        final fracStr = m.group(3) ?? '0';
        int millis = 0;
        if (fracStr.length == 1) {
          millis = (int.tryParse(fracStr) ?? 0) * 100;
        } else if (fracStr.length == 2) {
          millis = (int.tryParse(fracStr) ?? 0) * 10;
        } else if (fracStr.length >= 3) {
          millis = int.tryParse(fracStr.substring(0, 3)) ?? 0;
        }

        timedLines.add(
          LyricLine(
            timestamp: Duration(
              minutes: minutes,
              seconds: seconds,
              milliseconds: millis,
            ),
            text: text,
          ),
        );
      }
    }

    if (timedLines.isNotEmpty) {
      timedLines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return LyricsData(
        lines: timedLines,
        isSynced: true,
        source: source,
      );
    }

    // Fallback: Plain unsynced lines
    final plainLines = rawLines
        .map((l) => l.replaceAll(_timeTagRegex, '').trim())
        .where((l) => l.isNotEmpty)
        .map((l) => LyricLine(timestamp: Duration.zero, text: l))
        .toList();

    return LyricsData(
      lines: plainLines,
      isSynced: false,
      source: source,
    );
  }

  Future<LyricsData?> _readFromCache(int songId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('musix_lyrics_raw_$songId');
      if (raw == null || raw.trim().isEmpty) return null;
      return _parseRawLyrics(raw, source: 'Offline Cache');
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveToCache(int songId, LyricsData data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final buffer = StringBuffer();
      for (final line in data.lines) {
        if (data.isSynced) {
          final m = line.timestamp.inMinutes.toString().padLeft(2, '0');
          final s = (line.timestamp.inSeconds % 60).toString().padLeft(2, '0');
          final ms = ((line.timestamp.inMilliseconds % 1000) ~/ 10)
              .toString()
              .padLeft(2, '0');
          buffer.writeln('[$m:$s.$ms]${line.text}');
        } else {
          buffer.writeln(line.text);
        }
      }
      await prefs.setString('musix_lyrics_raw_$songId', buffer.toString());
    } catch (e) {
      debugPrint('Lyrics cache save error: $e');
    }
  }
}