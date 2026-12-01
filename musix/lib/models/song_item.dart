import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';

class SongItem {
  final int id;
  final String title;
  final String artist;
  final String album;
  final int? albumId;
  final int durationMs;
  final String uri;
  final String filePath;
  final int dateAdded;
  final bool isOnline;
  final String? artworkUrl;

  const SongItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.durationMs,
    required this.uri,
    required this.filePath,
    required this.dateAdded,
    this.isOnline = false,
    this.artworkUrl,
  });

  factory SongItem.fromSongModel(SongModel model) {
    final rawArtist = model.artist?.trim() ?? '';
    final rawAlbum = model.album?.trim() ?? '';

    return SongItem(
      id: model.id,
      title: model.title.trim().isEmpty ? 'Unknown Track' : model.title.trim(),
      artist: (rawArtist.isEmpty || rawArtist.toLowerCase() == '<unknown>')
          ? 'Unknown Artist'
          : rawArtist,
      album: (rawAlbum.isEmpty || rawAlbum.toLowerCase() == '<unknown>')
          ? 'Unknown Album'
          : rawAlbum,
      albumId: model.albumId,
      durationMs: model.duration ?? 0,
      uri: model.uri ?? '',
      filePath: model.data,
      dateAdded: model.dateAdded ?? 0,
      isOnline: false,
      artworkUrl: null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'albumId': albumId,
        'durationMs': durationMs,
        'uri': uri,
        'filePath': filePath,
        'dateAdded': dateAdded,
        'isOnline': isOnline,
        'artworkUrl': artworkUrl,
      };

  factory SongItem.fromJson(Map<String, dynamic> json) {
    return SongItem(
      id: json['id'] as int,
      title: (json['title'] as String?) ?? 'Unknown Track',
      artist: (json['artist'] as String?) ?? 'Unknown Artist',
      album: (json['album'] as String?) ?? 'Unknown Album',
      albumId: json['albumId'] as int?,
      durationMs: (json['durationMs'] as int?) ?? 0,
      uri: (json['uri'] as String?) ?? '',
      filePath: (json['filePath'] as String?) ?? '',
      dateAdded: (json['dateAdded'] as int?) ?? 0,
      isOnline: (json['isOnline'] as bool?) ?? false,
      artworkUrl: json['artworkUrl'] as String?,
    );
  }

  MediaItem toMediaItem() {
    final Uri art;
    if (isOnline && artworkUrl != null && artworkUrl!.isNotEmpty) {
      art = Uri.parse(artworkUrl!);
    } else if (albumId != null) {
      art = Uri.parse('content://media/external/audio/albumart/$albumId');
    } else {
      art = Uri.parse('android.resource://com.kirit.musix/drawable/notification_logo');
    }

    return MediaItem(
      id: id.toString(),
      album: album,
      title: title,
      artist: artist,
      duration: Duration(milliseconds: durationMs),
      artUri: art,
    );
  }

  String get formattedDuration {
    final totalSeconds = (durationMs / 1000).floor();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:' '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:' '${seconds.toString().padLeft(2, '0')}';
  }
}