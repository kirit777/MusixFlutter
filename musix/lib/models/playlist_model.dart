import 'dart:convert';
import 'dart:io';
import 'song_item.dart';

class SharedPlaylistBundle {
  final String name;
  final int colorIndex;
  final List<SongItem> songs;

  const SharedPlaylistBundle({
    required this.name,
    required this.colorIndex,
    required this.songs,
  });
}

class UserPlaylist {
  final String id;
  final String name;
  final List<int> songIds;
  final int colorIndex;
  final int createdAt;

  const UserPlaylist({
    required this.id,
    required this.name,
    required this.songIds,
    this.colorIndex = 0,
    required this.createdAt,
  });

  UserPlaylist copyWith({
    String? id,
    String? name,
    List<int>? songIds,
    int? colorIndex,
    int? createdAt,
  }) {
    return UserPlaylist(
      id: id ?? this.id,
      name: name ?? this.name,
      songIds: songIds ?? this.songIds,
      colorIndex: colorIndex ?? this.colorIndex,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'songIds': songIds,
        'colorIndex': colorIndex,
        'createdAt': createdAt,
      };

  factory UserPlaylist.fromJson(Map<String, dynamic> json) {
    return UserPlaylist(
      id: json['id'] as String,
      name: json['name'] as String,
      songIds: (json['songIds'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }

  static String encodeList(List<UserPlaylist> playlists) {
    return jsonEncode(playlists.map((p) => p.toJson()).toList());
  }

  static List<UserPlaylist> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => UserPlaylist.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Builds a compressed shareable deep-link (`musix://playlist?d=...`) carrying
  /// full streaming metadata so another Musix user can import & play immediately.
  static String buildShareDeepLink(
    UserPlaylist playlist,
    List<SongItem> tracks,
  ) {
    final compactTracks = tracks.map((s) {
      return {
        'i': s.id,
        't': s.title,
        'a': s.artist,
        'b': s.album,
        'd': s.durationMs,
        'u': s.uri,
        'w': s.artworkUrl ?? '',
        'o': s.isOnline ? 1 : 0,
      };
    }).toList();

    final payload = {
      'v': 1,
      'n': playlist.name,
      'c': playlist.colorIndex,
      's': compactTracks,
    };

    final rawBytes = utf8.encode(jsonEncode(payload));
    final compressed = zlib.encode(rawBytes);
    final encoded = base64UrlEncode(compressed);
    return 'musix://playlist?d=$encoded';
  }

  /// Parses either a `musix://playlist?d=...` URL, a pasted share message, or raw base64 code.
  static SharedPlaylistBundle? parseShareInput(String input) {
    try {
      var token = input.trim();
      if (token.isEmpty) return null;

      final linkMatch = RegExp(r'musix://playlist\?d=([A-Za-z0-9\-_=]+)')
          .firstMatch(token);
      if (linkMatch != null) {
        token = linkMatch.group(1)!;
      } else if (token.contains('?d=')) {
        token = token.split('?d=').last.split(RegExp(r'\s')).first.trim();
      }

      final padNeeded = (4 - token.length % 4) % 4;
      if (padNeeded > 0) {
        token = token + ('=' * padNeeded);
      }

      final compressed = base64Url.decode(token);
      final decompressed = zlib.decode(compressed);
      final map = jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;

      final name = (map['n'] as String?)?.trim().isNotEmpty == true
          ? (map['n'] as String).trim()
          : 'Shared Playlist';
      final colorIndex = (map['c'] as num?)?.toInt() ?? 0;
      final rawSongs = map['s'] as List<dynamic>? ?? [];

      final songs = <SongItem>[];
      for (final raw in rawSongs) {
        final m = raw as Map<String, dynamic>;
        final uri = (m['u'] as String?) ?? '';
        final title = (m['t'] as String?) ?? 'Unknown Track';
        final isOnline = ((m['o'] as num?)?.toInt() ?? 1) == 1 ||
            uri.startsWith('http://') ||
            uri.startsWith('https://');

        if (!isOnline || uri.isEmpty) continue;

        final rawId = (m['i'] as num?)?.toInt() ??
            -(title.hashCode.abs() + 300000);
        final safeOnlineId = rawId < 0 ? rawId : -(rawId.abs() + 300000);
        final art = (m['w'] as String?) ?? '';

        songs.add(
          SongItem(
            id: safeOnlineId,
            title: title,
            artist: (m['a'] as String?) ?? 'Artist',
            album: (m['b'] as String?) ?? name,
            albumId: null,
            durationMs: (m['d'] as num?)?.toInt() ?? 180000,
            uri: uri,
            filePath: '',
            dateAdded: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            isOnline: true,
            artworkUrl: art.isEmpty ? null : art,
          ),
        );
      }

      return SharedPlaylistBundle(
        name: name,
        colorIndex: colorIndex,
        songs: songs,
      );
    } catch (_) {
      return null;
    }
  }
}