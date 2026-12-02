import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';

class SongArtwork extends StatefulWidget {
  final SongItem song;
  final double size;
  final double borderRadius;
  final double iconSize;

  const SongArtwork({
    super.key,
    required this.song,
    this.size = 50,
    this.borderRadius = 12,
    this.iconSize = 26,
  });

  @override
  State<SongArtwork> createState() => _SongArtworkState();
}

class _SongArtworkState extends State<SongArtwork> {
  // Persistent in-memory cache so local album art never reloads when selecting songs
  static final Map<int, Uint8List?> _localArtworkCache = {};

  Uint8List? _cachedBytes;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _loadLocalArtworkIfNeeded();
  }

  @override
  void didUpdateWidget(covariant SongArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id ||
        oldWidget.song.isOnline != widget.song.isOnline) {
      _resolved = false;
      _cachedBytes = null;
      _loadLocalArtworkIfNeeded();
    }
  }

  Future<void> _loadLocalArtworkIfNeeded() async {
    if (widget.song.isOnline) return;
    final id = widget.song.id;

    if (_localArtworkCache.containsKey(id)) {
      _cachedBytes = _localArtworkCache[id];
      _resolved = true;
      return;
    }

    try {
      final query = context.read<AudioProvider>().audioQuery;
      final bytes = await query.queryArtwork(
        id,
        ArtworkType.AUDIO,
        size: 200,
        quality: 85,
      );
      _localArtworkCache[id] = bytes;
      if (mounted && widget.song.id == id) {
        setState(() {
          _cachedBytes = bytes;
          _resolved = true;
        });
      }
    } catch (_) {
      _localArtworkCache[id] = null;
      if (mounted && widget.song.id == id) {
        setState(() => _resolved = true);
      }
    }
  }

  Widget _fallbackBox() {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      child: Icon(
        Icons.music_note_rounded,
        color: AppTheme.purpleGlow,
        size: widget.iconSize,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;

    if (song.isOnline &&
        song.artworkUrl != null &&
        song.artworkUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Image.network(
          song.artworkUrl!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _fallbackBox(),
        ),
      );
    }

    if (_cachedBytes != null && _cachedBytes!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Image.memory(
          _cachedBytes!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _fallbackBox(),
        ),
      );
    }

    if (_resolved) {
      return _fallbackBox();
    }

    return _fallbackBox();
  }
}