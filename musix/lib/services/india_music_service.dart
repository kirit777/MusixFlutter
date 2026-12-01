import 'dart:convert';
import 'package:dart_des/dart_des.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/online_artist.dart';
import '../models/song_item.dart';

class IndiaMusicService {
  static const String _desKey = '38346591';

  static const indiaCategories = [
    {'label': 'Trending India', 'query': 'Top Hindi Songs 2026'},
    {'label': 'Bollywood Hits', 'query': 'Bollywood Romantic Hits'},
    {'label': 'Punjabi Beats', 'query': 'Top Punjabi Songs'},
    {'label': 'Arijit Singh', 'query': 'Arijit Singh Best Songs'},
    {'label': 'South Hits', 'query': 'Tamil Telugu Hit Songs'},
    {'label': 'Gujarati Hits', 'query': 'Gujarati Garba Folk Hits'},
    {'label': '90s Evergreen', 'query': '90s Bollywood Evergreen Hits'},
    {'label': 'Lo-Fi Hindi', 'query': 'Hindi Lofi Chill Mix'},
  ];

  static const featuredIndianArtistNames = [
    'Arijit Singh',
    'Shreya Ghoshal',
    'Diljit Dosanjh',
    'A.R. Rahman',
    'Pritam',
    'Anirudh Ravichander',
    'Jubin Nautiyal',
    'Atif Aslam',
    'Badshah',
    'Karan Aujla',
    'Neha Kakkar',
    'Darshan Raval',
    'Sonu Nigam',
    'Sunidhi Chauhan',
    'AP Dhillon',
    'Vishal-Shekhar',
  ];

  Future<List<SongItem>> fetchIndiaSongs(
    String query, {
    int page = 1,
    int limit = 25,
  }) async {
    final cleanQuery = query.trim().isEmpty ? 'Top Hindi Songs' : query.trim();

    final saavnSongs = await _fetchFromJioSaavn(
      cleanQuery,
      page: page,
      limit: limit,
    );
    if (saavnSongs.isNotEmpty) {
      return saavnSongs;
    }

    if (page == 1) {
      return await _fetchFromItunesIndia(cleanQuery, limit: limit);
    }
    return [];
  }

  /// Fetches ONLY songs sung/composed by the given artist using their exact JioSaavn artistId
  Future<List<SongItem>> fetchArtistSongs(
    OnlineArtist artist, {
    int page = 1,
    int limit = 25,
  }) async {
    // 1. Primary: Official JioSaavn Artist Discography by artistId
    if (RegExp(r'^\d+$').hasMatch(artist.id)) {
      final byId = await _fetchSaavnArtistSongsById(
        artist.id,
        page: page,
        limit: limit,
      );
      if (byId.isNotEmpty) {
        return byId;
      }
    }

    // 2. Secondary: Official JioSaavn Artist Token endpoint
    if (artist.token != null && artist.token!.isNotEmpty) {
      final byToken = await _fetchSaavnArtistSongsByToken(
        artist.token!,
        page: page,
        limit: limit,
      );
      if (byToken.isNotEmpty) {
        return byToken;
      }
    }

    // 3. Fallback: Search and STRICTLY verify the artist is credited in song.artist (not just song.title)
    final searched = await _fetchFromJioSaavn(
      artist.name,
      page: page,
      limit: 35,
    );
    final verified = searched
        .where((s) => _isArtistCredited(s.artist, artist.name))
        .toList();

    if (verified.isNotEmpty) {
      return verified;
    }

    if (page == 1) {
      final itunes = await _fetchFromItunesIndia(artist.name, limit: 30);
      return itunes
          .where((s) => _isArtistCredited(s.artist, artist.name))
          .toList();
    }

    return [];
  }

  Future<List<SongItem>> _fetchSaavnArtistSongsById(
    String artistId, {
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final uri = Uri.https('www.jiosaavn.com', '/api.php', {
        '__call': 'artist.getArtistMoreSong',
        '_format': 'json',
        '_marker': '0',
        'ctx': 'web6dot0',
        'api_version': '4',
        'artistId': artistId,
        'page': (page - 1).clamp(0, 999).toString(),
        'n_song': limit.toString(),
        'category': '',
        'sort_order': 'desc',
      });

      final response = await http.get(
        uri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      List<dynamic> rawSongs = [];
      if (decoded['topSongs'] is Map<String, dynamic>) {
        rawSongs = (decoded['topSongs']['songs'] as List<dynamic>?) ?? [];
      } else if (decoded['songs'] is List<dynamic>) {
        rawSongs = decoded['songs'] as List<dynamic>;
      }

      return _parseSaavnSongItems(rawSongs, pageTag: 'artist-$artistId-$page');
    } catch (e) {
      debugPrint('Artist discography by ID error: $e');
      return [];
    }
  }

  Future<List<SongItem>> _fetchSaavnArtistSongsByToken(
    String token, {
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final uri = Uri.https('www.jiosaavn.com', '/api.php', {
        '__call': 'webapi.get',
        '_format': 'json',
        '_marker': '0',
        'ctx': 'web6dot0',
        'api_version': '4',
        'token': token,
        'type': 'artist',
        'p': page.toString(),
        'n_song': limit.toString(),
      });

      final response = await http.get(
        uri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final topSongs = decoded['topSongs'] as List<dynamic>? ?? [];
      return _parseSaavnSongItems(topSongs, pageTag: 'token-$token-$page');
    } catch (e) {
      debugPrint('Artist discography by token error: $e');
      return [];
    }
  }

  bool _isArtistCredited(String songArtists, String targetArtist) {
    final normSong = _normalizeName(songArtists);
    final normTarget = _normalizeName(targetArtist);
    if (normTarget.isEmpty) return true;
    if (normSong.contains(normTarget)) return true;

    final tokens = normTarget.split(' ').where((t) => t.length >= 3).toList();
    if (tokens.length >= 2) {
      return tokens.every((t) => normSong.contains(t));
    }
    return false;
  }

  String _normalizeName(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<List<OnlineArtist>> fetchOnlineArtists({String query = ''}) async {
    final cleanQuery = query.trim();

    if (cleanQuery.isNotEmpty) {
      final searched = await _searchJioSaavnArtists(cleanQuery, limit: 20);
      if (searched.isNotEmpty) return searched;
    }

    final results = <OnlineArtist>[];
    final futures = featuredIndianArtistNames.map((name) async {
      final matches = await _searchJioSaavnArtists(name, limit: 1);
      if (matches.isNotEmpty) {
        return matches.first;
      }
      return OnlineArtist(
        id: name.hashCode.toString(),
        name: name,
        subtitle: 'Indian Artist',
        imageUrl: null,
      );
    });

    final resolved = await Future.wait(futures);
    final seen = <String>{};
    for (final artist in resolved) {
      if (seen.add(artist.name.toLowerCase())) {
        results.add(artist);
      }
    }
    return results;
  }

  Future<List<OnlineArtist>> _searchJioSaavnArtists(
    String query, {
    int limit = 15,
  }) async {
    try {
      final uri = Uri.https('www.jiosaavn.com', '/api.php', {
        '__call': 'search.getArtistResults',
        '_format': 'json',
        '_marker': '0',
        'ctx': 'web6dot0',
        'api_version': '4',
        'q': query,
        'n': limit.toString(),
        'p': '1',
      });

      final response = await http.get(
        uri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 9));

      if (response.statusCode != 200) return [];

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawList = decoded['results'] as List<dynamic>? ?? [];
      final artists = <OnlineArtist>[];

      for (final raw in rawList) {
        final item = raw as Map<String, dynamic>;
        final name = _decodeHtmlEntities((item['name'] as String?) ?? '');
        if (name.isEmpty) continue;

        final rawImg = (item['image'] as String?) ?? '';
        final hdImg = rawImg
            .replaceAll('150x150', '500x500')
            .replaceAll('50x50', '500x500')
            .replaceFirst('http://', 'https://');

        final permaUrl = (item['perma_url'] as String?) ?? '';
        String? token;
        if (permaUrl.contains('/artist/')) {
          token = permaUrl.split('/').where((s) => s.isNotEmpty).last;
        }

        final role = _decodeHtmlEntities((item['role'] as String?) ?? '');
        artists.add(
          OnlineArtist(
            id: (item['id']?.toString() ?? name),
            name: name,
            subtitle: role.isEmpty ? 'Top Indian Artist' : role,
            imageUrl: hdImg.isEmpty ? null : hdImg,
            token: token,
          ),
        );
      }
      return artists;
    } catch (e) {
      debugPrint('Artist search error: $e');
      return [];
    }
  }

  Future<List<SongItem>> _fetchFromJioSaavn(
    String query, {
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final uri = Uri.https('www.jiosaavn.com', '/api.php', {
        '__call': 'search.getResults',
        '_format': 'json',
        '_marker': '0',
        'ctx': 'web6dot0',
        'api_version': '4',
        'q': query,
        'n': limit.toString(),
        'p': page.toString(),
      });

      final response = await http.get(
        uri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return [];

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final results = decoded['results'] as List<dynamic>? ?? [];
      return _parseSaavnSongItems(results, pageTag: '$query-$page');
    } catch (e) {
      debugPrint('JioSaavn fetch error: $e');
      return [];
    }
  }

  List<SongItem> _parseSaavnSongItems(
    List<dynamic> results, {
    required String pageTag,
  }) {
    final songs = <SongItem>[];

    for (final raw in results) {
      if (raw is! Map<String, dynamic>) continue;
      final moreInfo = raw['more_info'] as Map<String, dynamic>? ?? {};

      final encryptedUrl = (moreInfo['encrypted_media_url'] as String?) ??
          (raw['encrypted_media_url'] as String?) ??
          '';
      if (encryptedUrl.isEmpty) continue;

      final is320 = (moreInfo['320kbps']?.toString() ?? 'false') == 'true';
      final streamUrl = _decryptStreamUrl(encryptedUrl, prefer320: is320);
      if (streamUrl == null || streamUrl.isEmpty) continue;

      final rawTitle = _decodeHtmlEntities((raw['title'] as String?) ?? '');
      if (rawTitle.isEmpty) continue;

      final artistNames = _extractArtists(raw, moreInfo);
      final albumName = _decodeHtmlEntities(
        (moreInfo['album'] as String?) ??
            (raw['album'] as String?) ??
            'Online Streaming',
      );

      final durationSec =
          int.tryParse(moreInfo['duration']?.toString() ?? '') ??
              int.tryParse(raw['duration']?.toString() ?? '') ??
              180;

      final rawImage = (raw['image'] as String?) ?? '';
      final hdImage = rawImage
          .replaceAll('150x150', '500x500')
          .replaceAll('50x50', '500x500')
          .replaceFirst('http://', 'https://');

      final rawId = (raw['id']?.toString() ?? '$rawTitle-$pageTag').hashCode;
      final uniqueOnlineId = -(rawId.abs() + 100000);

      songs.add(
        SongItem(
          id: uniqueOnlineId,
          title: rawTitle,
          artist: artistNames.isEmpty ? 'Indian Artist' : artistNames,
          album: albumName,
          albumId: null,
          durationMs: durationSec * 1000,
          uri: streamUrl,
          filePath: '',
          dateAdded: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          isOnline: true,
          artworkUrl: hdImage.isEmpty ? null : hdImage,
        ),
      );
    }

    return songs;
  }

  String? _decryptStreamUrl(String encryptedBase64, {bool prefer320 = true}) {
    try {
      final cipher = DES(
        key: _desKey.codeUnits,
        mode: DESMode.ECB,
        paddingType: DESPaddingType.PKCS7,
      );
      final encryptedBytes = base64Decode(encryptedBase64.trim());
      final decryptedBytes = cipher.decrypt(encryptedBytes);
      var url = utf8.decode(decryptedBytes, allowMalformed: true).trim();

      if (url.startsWith('http://')) {
        url = url.replaceFirst('http://', 'https://');
      }

      if (prefer320) {
        url = url
            .replaceAll('_96.mp4', '_320.mp4')
            .replaceAll('_160.mp4', '_320.mp4');
      } else {
        url = url.replaceAll('_96.mp4', '_160.mp4');
      }
      return url;
    } catch (e) {
      debugPrint('Stream URL decrypt error: $e');
      return null;
    }
  }

  String _extractArtists(
    Map<String, dynamic> item,
    Map<String, dynamic> moreInfo,
  ) {
    final artistMap = moreInfo['artistMap'] as Map<String, dynamic>?;
    final primary = artistMap?['primary_artists'] as List<dynamic>?;
    final featured = artistMap?['featured_artists'] as List<dynamic>?;
    final combined = <dynamic>[
      if (primary != null) ...primary,
      if (featured != null) ...featured,
    ];

    if (combined.isNotEmpty) {
      final names = combined
          .map((e) => _decodeHtmlEntities(
              (e as Map<String, dynamic>)['name']?.toString() ?? ''))
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList();
      if (names.isNotEmpty) {
        return names.take(4).join(', ');
      }
    }

    final subtitle = _decodeHtmlEntities((item['subtitle'] as String?) ?? '');
    if (subtitle.contains(' - ')) {
      return subtitle.split(' - ').first.trim();
    }
    return subtitle;
  }

  Future<List<SongItem>> _fetchFromItunesIndia(String query, {int limit = 25}) async {
    try {
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': query,
        'country': 'IN',
        'media': 'music',
        'entity': 'song',
        'limit': limit.toString(),
      });

      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return [];

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final results = data['results'] as List<dynamic>? ?? [];
      final songs = <SongItem>[];

      for (final raw in results) {
        final item = raw as Map<String, dynamic>;
        final previewUrl = (item['previewUrl'] as String?) ?? '';
        if (previewUrl.isEmpty) continue;

        final trackId = (item['trackId'] as int?) ?? previewUrl.hashCode.abs();
        final art100 = (item['artworkUrl100'] as String?) ?? '';
        final art500 = art100.replaceAll('100x100bb', '500x500bb');

        songs.add(
          SongItem(
            id: -(trackId.abs() + 200000),
            title: (item['trackName'] as String?) ?? 'Indian Track',
            artist: (item['artistName'] as String?) ?? 'Indian Artist',
            album: (item['collectionName'] as String?) ?? 'Online Streaming',
            albumId: null,
            durationMs: (item['trackTimeMillis'] as int?) ?? 30000,
            uri: previewUrl,
            filePath: '',
            dateAdded: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            isOnline: true,
            artworkUrl: art500.isEmpty ? null : art500,
          ),
        );
      }

      return songs;
    } catch (e) {
      debugPrint('iTunes India fallback error: $e');
      return [];
    }
  }

  String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }
}