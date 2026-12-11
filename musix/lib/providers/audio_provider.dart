import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lyric_line.dart';
import '../models/online_artist.dart';
import '../models/playlist_model.dart';
import '../models/song_item.dart';
import '../services/beat_detector_service.dart';
import '../services/color_extractor.dart';
import '../services/india_music_service.dart';
import '../services/lyrics_service.dart';

enum SortOption { title, recent, duration, artist }

class AudioProvider extends ChangeNotifier {
  static const MethodChannel _homeWidgetChannel =
      MethodChannel('com.kirit.musix/widget');

  final AndroidEqualizer _equalizer = AndroidEqualizer();
  final AndroidLoudnessEnhancer _loudnessEnhancer = AndroidLoudnessEnhancer();
  final LyricsService _lyricsService = LyricsService();
  final IndiaMusicService _indiaMusicService = IndiaMusicService();
  final BeatDetectorService _beatDetector = BeatDetectorService();
  final Random _random = Random();

  late final AudioPlayer _player = AudioPlayer(
    audioPipeline: AudioPipeline(
      androidAudioEffects: [
        _loudnessEnhancer,
        _equalizer,
      ],
    ),
  );

  final OnAudioQuery _audioQuery = OnAudioQuery();

  bool _isInitialized = false;
  Future<void>? _initFuture;

  List<SongItem> _allSongs = [];
  List<SongItem> _queue = [];
  List<SongItem> _lastSavedQueue = [];
  int _lastSavedQueueIndex = 0;
  int _activeQueueIndex = 0;
  Set<int> _favoriteIds = {};
  Map<int, int> _playCounts = {};
  List<UserPlaylist> _playlists = [];

  final Map<int, SongItem> _savedOnlineSongs = {};

  // Streaming Song Download State
  final Set<int> _downloadingSongIds = {};
  final Map<int, double> _downloadProgress = {};
  final Set<String> _downloadedTrackKeys = {};

  int _activeHomeTabIndex = 0;

  // Online Streaming State
  List<SongItem> _indiaSongs = [];
  bool _isLoadingIndiaSongs = false;
  bool _isLoadingMoreIndiaSongs = false;
  bool _hasMoreIndiaSongs = true;
  int _indiaPage = 1;
  String _selectedIndiaCategory = IndiaMusicService.indiaCategories.first['label']!;
  String _currentIndiaQuery = IndiaMusicService.indiaCategories.first['query']!;

  // Online Artists State
  List<OnlineArtist> _onlineArtists = [];
  bool _isLoadingOnlineArtists = false;

  bool _isLoading = true;
  bool _hasPermission = false;
  String _searchQuery = '';
  SortOption _sortOption = SortOption.title;
  double _playbackSpeed = 1.0;

  Timer? _sleepTimer;
  Duration? _sleepRemaining;

  // Equalizer State
  bool _eqEnabled = false;
  String _eqPreset = 'Normal';
  List<double> _bandGains = [0.0, 0.0, 0.0, 0.0, 0.0];
  double _bassBoostDb = 0.0;
  AndroidEqualizerParameters? _eqParameters;

  // Lyrics State
  LyricsData? _currentLyrics;
  bool _isLoadingLyrics = false;
  int? _loadedLyricsSongId;

  // Dynamic Album Color Glow & Home Widget State
  AlbumGlowColors _glowColors = AlbumGlowColors.defaultPurple;
  int? _glowSongId;
  int? _lastWidgetSongId;
  int _lastWidgetSyncSec = -1;
  Uint8List? _lastWidgetArtwork;
  bool _lastScreenAwakeState = false;

  // Incoming Shared Playlist Notifier
  final ValueNotifier<UserPlaylist?> importedPlaylistNotifier =
      ValueNotifier<UserPlaylist?>(null);

  // Gapless DJ / Party Mashup Mode State
  bool _isDjMode = false;
  bool _isAppendingDj = false;
  int _djSnippetSeconds = 0;
  String _djActiveSourceLabel = 'Local Songs';
  ConcatenatingAudioSource? _djPlaylist;
  List<int> _djClipDurations = [];
  int? _lastDjSongId;
  final ValueNotifier<int> djCountdownNotifier = ValueNotifier<int>(0);

  // Ringtone Cutter Preview State
  bool _isRingtonePreviewActive = false;
  int _ringtoneStartMs = 0;
  int _ringtoneEndMs = 15000;
  bool _isLoopingBackPreview = false;

  static const Map<String, List<double>> eqPresets = {
    'Normal': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost': [9.0, 6.0, 0.0, 1.5, 3.0],
    'Pop': [-1.5, 3.5, 6.0, 3.0, -1.0],
    'Rock': [6.5, 3.5, -1.5, 4.0, 7.0],
    'Jazz': [4.5, 2.5, -2.0, 3.0, 5.0],
    'Classical': [5.5, 3.5, -1.0, 4.0, 6.0],
    'Electronic': [7.5, 4.5, 0.5, 3.5, 7.5],
    'Hip-Hop': [8.0, 5.0, 0.0, 2.0, 4.5],
    'Vocal': [-2.0, 1.5, 6.5, 5.0, 1.5],
  };

  AudioPlayer get player => _player;
  OnAudioQuery get audioQuery => _audioQuery;
  ValueNotifier<BeatFrame> get beatNotifier => _beatDetector.beatNotifier;
  List<SongItem> get allSongs => _allSongs;
  List<SongItem> get queue => _queue;
  List<UserPlaylist> get playlists => List.unmodifiable(_playlists);
  bool get isLoading => _isLoading;
  bool get hasPermission => _hasPermission;
  String get searchQuery => _searchQuery;
  SortOption get sortOption => _sortOption;
  double get playbackSpeed => _playbackSpeed;
  Duration? get sleepRemaining => _sleepRemaining;
  int get totalSongCount => _allSongs.length;
  int get activeHomeTabIndex => _activeHomeTabIndex;

  List<SongItem> get indiaSongs => _indiaSongs;
  bool get isLoadingIndiaSongs => _isLoadingIndiaSongs;
  bool get isLoadingMoreIndiaSongs => _isLoadingMoreIndiaSongs;
  bool get hasMoreIndiaSongs => _hasMoreIndiaSongs;
  String get selectedIndiaCategory => _selectedIndiaCategory;

  List<OnlineArtist> get onlineArtists => _onlineArtists;
  bool get isLoadingOnlineArtists => _isLoadingOnlineArtists;

  bool get eqEnabled => _eqEnabled;
  String get eqPreset => _eqPreset;
  List<double> get bandGains => List.unmodifiable(_bandGains);
  double get bassBoostDb => _bassBoostDb;
  AndroidEqualizerParameters? get eqParameters => _eqParameters;

  LyricsData? get currentLyrics => _currentLyrics;
  bool get isLoadingLyrics => _isLoadingLyrics;

  Color get dynamicGlowColor => _glowColors.dominant;
  Color get dynamicAccentColor => _glowColors.accent;

  bool get isDjMode => _isDjMode;
  int get djSnippetSeconds => _djSnippetSeconds;
  int get djRemainingSeconds => djCountdownNotifier.value;
  String get djActiveSourceLabel => _djActiveSourceLabel;

  bool get isRingtonePreviewPlaying =>
      _isRingtonePreviewActive && _player.playing;

  double get eqMinDb => _eqParameters?.minDecibels ?? -15.0;
  double get eqMaxDb => _eqParameters?.maxDecibels ?? 15.0;

  // Download State Helpers
  bool isDownloadingSong(int songId) => _downloadingSongIds.contains(songId);
  double getDownloadProgress(int songId) => _downloadProgress[songId] ?? 0.0;

  String _trackKey(SongItem song) =>
      '${song.title.trim().toLowerCase()}|${song.artist.trim().toLowerCase()}';

  bool isSongDownloaded(SongItem song) {
    if (!song.isOnline) return true;
    final key = _trackKey(song);
    if (_downloadedTrackKeys.contains(key)) return true;
    final normTitle = song.title.trim().toLowerCase();
    return _allSongs.any((local) => local.title.trim().toLowerCase() == normTitle);
  }

  List<String> get bandLabels {
    final bands = _eqParameters?.bands;
    if (bands != null && bands.isNotEmpty) {
      return bands.map((b) {
        final hz = b.centerFrequency;
        if (hz >= 1000) {
          return '${(hz / 1000).toStringAsFixed(1)}kHz';
        }
        return '${hz.round()}Hz';
      }).toList();
    }
    return const ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
  }

  SongItem? get currentSong {
    if (_queue.isEmpty) return null;
    if (_isRingtonePreviewActive) {
      return _queue.first;
    }
    final idx = _player.currentIndex ?? _activeQueueIndex;
    if (idx < 0 || idx >= _queue.length) return null;
    return _queue[idx];
  }

  List<SongItem> get filteredSongs {
    List<SongItem> list = List.from(_allSongs);

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((s) {
        return s.title.toLowerCase().contains(q) ||
            s.artist.toLowerCase().contains(q) ||
            s.album.toLowerCase().contains(q);
      }).toList();
    }

    switch (_sortOption) {
      case SortOption.title:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case SortOption.recent:
        list.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
        break;
      case SortOption.duration:
        list.sort((a, b) => b.durationMs.compareTo(a.durationMs));
        break;
      case SortOption.artist:
        list.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
    }

    return list;
  }

  Map<int, SongItem> get _combinedSongLookup {
    final map = <int, SongItem>{};
    for (final s in _savedOnlineSongs.values) {
      map[s.id] = s;
    }
    for (final s in _indiaSongs) {
      map[s.id] = s;
    }
    for (final s in _allSongs) {
      map[s.id] = s;
    }
    return map;
  }

  List<SongItem> get favoriteSongs {
    final lookup = _combinedSongLookup;
    return _favoriteIds.map((id) => lookup[id]).whereType<SongItem>().toList();
  }

  List<SongItem> get mostPlayedSongs {
    final played = _allSongs.where((s) => (_playCounts[s.id] ?? 0) > 0).toList();
    played.sort((a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0));
    return played.take(30).toList();
  }

  List<SongItem> get recentlyAddedSongs {
    final sorted = List<SongItem>.from(_allSongs);
    sorted.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    return sorted.take(30).toList();
  }

  List<SongItem> get forgottenGemsSongs =>
      _allSongs.where((s) => (_playCounts[s.id] ?? 0) == 0).toList();

  List<SongItem> get longMixesSongs =>
      _allSongs.where((s) => s.durationMs >= 5 * 60 * 1000).toList();

  int getPlayCount(int songId) => _playCounts[songId] ?? 0;

  void setActiveHomeTab(int index) {
    if (_activeHomeTabIndex == index) return;
    _activeHomeTabIndex = index;
    notifyListeners();
  }

  String get currentTabContextName {
    switch (_activeHomeTabIndex) {
      case 1:
        return _selectedIndiaCategory;
      case 2:
        return 'Playlists';
      case 3:
        return 'Favorites';
      case 4:
        return 'Online Streaming';
      default:
        return 'Local Songs';
    }
  }

  List<SongItem> _resolveActiveTabPool() {
    switch (_activeHomeTabIndex) {
      case 1:
        if (_indiaSongs.isNotEmpty) return _indiaSongs;
        break;
      case 2:
        final playlistTracks = <SongItem>[];
        for (final p in _playlists) {
          playlistTracks.addAll(getSongsForPlaylist(p));
        }
        if (playlistTracks.isNotEmpty) return playlistTracks;
        break;
      case 3:
        if (favoriteSongs.isNotEmpty) return favoriteSongs;
        break;
      case 4:
        if (_indiaSongs.isNotEmpty) return _indiaSongs;
        break;
      default:
        if (filteredSongs.isNotEmpty) return filteredSongs;
        break;
    }
    return _allSongs.isNotEmpty ? _allSongs : _indiaSongs;
  }

  /// Idempotent initialization so reopening the Activity while audio runs in the
  /// background never re-runs permission dialogs or stalls on SplashScreen.
  Future<void> init() {
    if (_isInitialized) {
      _isLoading = false;
      return Future.value();
    }
    _initFuture ??= _runInit();
    return _initFuture!;
  }

  Future<void> _runInit() async {
    try {
      await _loadSavedOnlineSongs();
      await _loadDownloadedKeys();
      await _loadFavorites();
      await _loadEqSettings();
      await _loadPlaylists();
      await _loadPlayCounts();
      await _loadLastSavedQueue();

      _beatDetector.bindToPlayer(_player);

      if (Platform.isAndroid) {
        _homeWidgetChannel.setMethodCallHandler((call) async {
          switch (call.method) {
            case 'widgetToggle':
              await _executeWidgetCommand('widgetToggle', coldStart: false);
              break;
            case 'widgetNext':
              await _executeWidgetCommand('widgetNext', coldStart: false);
              break;
            case 'widgetPrev':
              await _executeWidgetCommand('widgetPrev', coldStart: false);
              break;
            case 'widgetFav':
              await _executeWidgetCommand('widgetFav', coldStart: false);
              break;
            case 'widgetDjToggle':
              await _executeWidgetCommand('widgetDjToggle', coldStart: false);
              break;
            case 'widgetShuffle':
              await _executeWidgetCommand('widgetShuffle', coldStart: false);
              break;
            case 'onWidgetCommand':
              final args = call.arguments as Map?;
              final act = args?['action'] as String?;
              final cold = (args?['coldStart'] as bool?) ?? false;
              if (act != null) {
                await _executeWidgetCommand(act, coldStart: cold);
              }
              break;
            case 'onDeepLink':
              final link = call.arguments as String?;
              if (link != null && link.isNotEmpty) {
                await importSharedPlaylist(link);
              }
              break;
          }
        });

        _player.androidAudioSessionIdStream.listen((sessionId) async {
          if (sessionId != null) {
            await _syncHardwareEqualizer();
          }
        });

        try {
          final initialLink =
              await _homeWidgetChannel.invokeMethod<String>('getInitialDeepLink');
          if (initialLink != null && initialLink.isNotEmpty) {
            await importSharedPlaylist(initialLink);
          }
        } catch (_) {}
      }

      _player.currentIndexStream.listen((idx) {
        if (!_isRingtonePreviewActive && idx != null) {
          _activeQueueIndex = idx;
          _saveCurrentQueueIndex(idx);
          if (_isDjMode && idx < _djClipDurations.length) {
            djCountdownNotifier.value = _djClipDurations[idx];
            if (idx >= _queue.length - 6) {
              _appendMoreDjClips();
            }
          }
          _onTrackChanged();
          notifyListeners();
        }
      });

      _player.positionStream.listen((pos) {
        final posMs = pos.inMilliseconds;

        if (_isRingtonePreviewActive &&
            _player.playing &&
            !_isLoopingBackPreview) {
          if (posMs >= _ringtoneEndMs) {
            _isLoopingBackPreview = true;
            _player
                .seek(Duration(milliseconds: _ringtoneStartMs))
                .whenComplete(() {
              _isLoopingBackPreview = false;
            });
          }
        }

        if (_isDjMode && _player.playing) {
          final idx = _player.currentIndex ?? _activeQueueIndex;
          final targetSec = (idx >= 0 && idx < _djClipDurations.length)
              ? _djClipDurations[idx]
              : 15;
          final totalMs = _player.duration?.inMilliseconds ?? (targetSec * 1000);
          final remSec = ((totalMs - posMs) / 1000).ceil().clamp(0, targetSec);
          if (djCountdownNotifier.value != remSec) {
            djCountdownNotifier.value = remSec;
          }
        }

        final currentSec = posMs ~/ 1000;
        if (_player.playing && currentSec != _lastWidgetSyncSec) {
          _lastWidgetSyncSec = currentSec;
          _syncHomeScreenWidget();
        }
      });

      _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          if (_isRingtonePreviewActive) {
            _player.seek(Duration(milliseconds: _ringtoneStartMs));
          } else if (!_isDjMode) {
            _player.seek(Duration.zero, index: 0);
            _player.pause();
          }
        }
        _syncKeepScreenOn();
        _syncHomeScreenWidget();
        notifyListeners();
      });

      await checkAndRequestPermissions();
      _isInitialized = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Called by SplashScreen immediately after HomeScreen mounts so cold-start
  /// widget actions start playback and minimize cleanly without trapping SplashScreen.
  Future<void> processPendingColdStartWidgetAction() async {
    if (!Platform.isAndroid) return;
    try {
      final pending = await _homeWidgetChannel
          .invokeMapMethod<String, dynamic>('getPendingWidgetAction');
      final act = pending?['action'] as String?;
      final cold = (pending?['coldStart'] as bool?) ?? false;
      if (act != null && act.isNotEmpty) {
        await _executeWidgetCommand(act, coldStart: cold);
      }
    } catch (_) {}
  }

  Future<void> _executeWidgetCommand(
    String command, {
    required bool coldStart,
  }) async {
    Future<void> ensureQueueReady({bool shuffleIfFresh = false}) async {
      if (_queue.isNotEmpty) return;

      if (_lastSavedQueue.isNotEmpty) {
        final validSaved = _lastSavedQueue
            .where((s) => s.isOnline || File(s.filePath).existsSync())
            .toList();
        if (validSaved.isNotEmpty) {
          final safeIdx =
              _lastSavedQueueIndex.clamp(0, validSaved.length - 1);
          await playSongs(
            validSaved,
            initialIndex: safeIdx,
            shuffle: shuffleIfFresh,
          );
          return;
        }
      }

      if (filteredSongs.isNotEmpty) {
        await playSongs(
          filteredSongs,
          initialIndex: 0,
          shuffle: shuffleIfFresh,
        );
        return;
      }

      if (_indiaSongs.isEmpty) {
        await fetchIndiaOnlineSongs(reset: true);
      }
      if (_indiaSongs.isNotEmpty) {
        await playSongs(
          _indiaSongs,
          initialIndex: 0,
          shuffle: shuffleIfFresh,
        );
      }
    }

    switch (command) {
      case 'widgetToggle':
        if (_queue.isEmpty) {
          await ensureQueueReady();
        } else {
          await togglePlayPause();
        }
        break;
      case 'widgetNext':
        if (_queue.isEmpty) {
          await ensureQueueReady();
        }
        await seekToNext();
        break;
      case 'widgetPrev':
        if (_queue.isEmpty) {
          await ensureQueueReady();
        }
        await seekToPrevious();
        break;
      case 'widgetShuffle':
        if (_queue.isEmpty) {
          await ensureQueueReady(shuffleIfFresh: true);
        } else {
          await toggleShuffle();
          if (!_player.playing) {
            await _player.play();
          }
        }
        break;
      case 'widgetDjToggle':
        if (_isDjMode) {
          await stopDjMode();
        } else {
          if (_allSongs.isEmpty && _indiaSongs.isEmpty) {
            await fetchIndiaOnlineSongs(reset: true);
          }
          await startDjMode();
        }
        break;
      case 'widgetFav':
        final song = currentSong;
        if (song != null) {
          await toggleFavorite(song);
        }
        break;
    }

    if (coldStart && _player.playing && Platform.isAndroid) {
      await Future.delayed(const Duration(milliseconds: 350));
      try {
        await _homeWidgetChannel.invokeMethod('minimizeToBackground');
      } catch (_) {}
    }
  }

  // --- DOWNLOAD STREAMING SONG TO DEVICE MUSIC LIBRARY ---
  Future<bool> downloadOnlineSong(SongItem song) async {
    if (!song.isOnline || song.uri.isEmpty) return false;
    if (_downloadingSongIds.contains(song.id)) return false;

    _downloadingSongIds.add(song.id);
    _downloadProgress[song.id] = 0.02;
    notifyListeners();

    http.Client? client;
    File? tempFile;

    try {
      final tempDir = await getTemporaryDirectory();
      tempFile = File(
        '${tempDir.path}/musix_dl_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );

      client = http.Client();
      final request = http.Request('GET', Uri.parse(song.uri));
      request.headers['User-Agent'] =
          'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36';

      final streamedResponse =
          await client.send(request).timeout(const Duration(seconds: 25));

      if (streamedResponse.statusCode != 200 &&
          streamedResponse.statusCode != 206) {
        throw Exception('HTTP ${streamedResponse.statusCode}');
      }

      final totalBytes = streamedResponse.contentLength ?? 0;
      int receivedBytes = 0;
      final sink = tempFile.openWrite();

      await for (final chunk in streamedResponse.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          final pct = (receivedBytes / totalBytes).clamp(0.05, 0.96);
          if ((pct - (_downloadProgress[song.id] ?? 0)).abs() >= 0.04) {
            _downloadProgress[song.id] = pct;
            notifyListeners();
          }
        }
      }

      await sink.flush();
      await sink.close();

      if (Platform.isAndroid) {
        final savedUri = await _homeWidgetChannel.invokeMethod<String>(
          'saveDownloadedAudio',
          {
            'tempPath': tempFile.path,
            'title': song.title,
            'artist': song.artist,
            'album': song.album,
          },
        );
        if (savedUri == null || savedUri.isEmpty) {
          throw Exception('Could not save to Music folder');
        }
      }

      _downloadedTrackKeys.add(_trackKey(song));
      await _saveDownloadedKeys();
      await fetchLibrary();
      return true;
    } catch (e) {
      debugPrint('Streaming download error: $e');
      if (tempFile != null && await tempFile.exists()) {
        await tempFile.delete().catchError((_) => tempFile!);
      }
      return false;
    } finally {
      client?.close();
      _downloadingSongIds.remove(song.id);
      _downloadProgress.remove(song.id);
      notifyListeners();
    }
  }

  Future<void> _loadDownloadedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('musix_downloaded_keys') ?? [];
    _downloadedTrackKeys
      ..clear()
      ..addAll(saved);
  }

  Future<void> _saveDownloadedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'musix_downloaded_keys',
      _downloadedTrackKeys.toList(),
    );
  }

  Future<void> _saveLastQueue(List<SongItem> songs, int index) async {
    _lastSavedQueue = List.from(songs.take(40));
    _lastSavedQueueIndex = index;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _lastSavedQueue.map((s) => s.toJson()).toList(),
      );
      await prefs.setString('musix_last_queue', encoded);
      await prefs.setInt('musix_last_queue_index', index);
    } catch (_) {}
  }

  Future<void> _saveCurrentQueueIndex(int index) async {
    _lastSavedQueueIndex = index;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('musix_last_queue_index', index);
    } catch (_) {}
  }

  Future<void> _loadLastSavedQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('musix_last_queue');
      _lastSavedQueueIndex = prefs.getInt('musix_last_queue_index') ?? 0;
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List<dynamic>;
      _lastSavedQueue = list
          .map((item) => SongItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {}
  }

  Future<void> _syncKeepScreenOn() async {
    if (!Platform.isAndroid) return;
    final shouldKeepOn = _player.playing;
    if (shouldKeepOn == _lastScreenAwakeState) return;
    _lastScreenAwakeState = shouldKeepOn;
    try {
      await _homeWidgetChannel.invokeMethod('setKeepScreenOn', {
        'keepOn': shouldKeepOn,
      });
    } catch (_) {}
  }

  Future<void> _syncHomeScreenWidget({Uint8List? newArtwork}) async {
    if (!Platform.isAndroid) return;
    final song = currentSong;
    final playing = _player.playing;
    final isFav = song != null ? isFavorite(song.id) : false;
    final posMs = _player.position.inMilliseconds;
    final durMs = _player.duration?.inMilliseconds ?? (song?.durationMs ?? 0);

    if (newArtwork != null) {
      _lastWidgetArtwork = newArtwork;
    } else if (song?.id != _lastWidgetSongId) {
      _lastWidgetArtwork = null;
    }

    _lastWidgetSongId = song?.id;

    try {
      await _homeWidgetChannel.invokeMethod('updateWidget', {
        'title': song?.title ?? 'Musix Studio',
        'artist': song?.artist ?? 'Tap Play to start music',
        'album': song?.album ?? 'Music • Audio • Beyond',
        'isPlaying': playing,
        'isFavorite': isFav,
        'isDjMode': _isDjMode,
        'positionMs': posMs,
        'durationMs': durMs,
        'artwork': _lastWidgetArtwork,
      });
    } catch (_) {}
  }

  // --- SHARE & IMPORT PLAYLISTS ---
  Future<void> sharePlaylist(UserPlaylist playlist) async {
    final tracks = getSongsForPlaylist(playlist);
    final onlineTracks = tracks.where((t) => t.isOnline).toList();
    final shareLink = UserPlaylist.buildShareDeepLink(playlist, onlineTracks);

    final message = 'Listen to my "${playlist.name}" playlist on Musix '
        '(${onlineTracks.length} streaming tracks):\n$shareLink';

    if (Platform.isAndroid) {
      try {
        await _homeWidgetChannel.invokeMethod('shareText', {
          'text': message,
          'subject': '${playlist.name} • Musix Playlist',
        });
      } catch (_) {}
    }
  }

  Future<UserPlaylist?> importSharedPlaylist(String rawLinkOrCode) async {
    final bundle = UserPlaylist.parseShareInput(rawLinkOrCode);
    if (bundle == null || bundle.songs.isEmpty) return null;

    for (final s in bundle.songs) {
      await _persistOnlineSong(s);
    }

    final created = await createPlaylist(
      bundle.name,
      colorIndex: bundle.colorIndex,
    );
    await addSongsToPlaylist(
      created.id,
      bundle.songs.map((s) => s.id).toList(),
      onlineSongs: bundle.songs,
    );

    final updated = _playlists.firstWhere(
      (p) => p.id == created.id,
      orElse: () => created,
    );
    importedPlaylistNotifier.value = updated;
    notifyListeners();
    return updated;
  }

  // --- ONLINE STREAMING METHODS ---
  Future<void> fetchIndiaOnlineSongs({bool reset = true}) async {
    if (reset) {
      _indiaPage = 1;
      _hasMoreIndiaSongs = true;
      _isLoadingIndiaSongs = true;
      notifyListeners();
    }

    final fetched = await _indiaMusicService.fetchIndiaSongs(
      _currentIndiaQuery,
      page: _indiaPage,
      limit: 25,
    );

    if (reset) {
      _indiaSongs = fetched;
      _isLoadingIndiaSongs = false;
    } else {
      final existingIds = _indiaSongs.map((s) => s.id).toSet();
      final uniqueNew = fetched.where((s) => !existingIds.contains(s.id)).toList();
      _indiaSongs = [..._indiaSongs, ...uniqueNew];
      _isLoadingMoreIndiaSongs = false;
    }

    if (fetched.length < 15) {
      _hasMoreIndiaSongs = false;
    }
    notifyListeners();
  }

  Future<void> loadMoreIndiaSongs() async {
    if (_isLoadingIndiaSongs || _isLoadingMoreIndiaSongs || !_hasMoreIndiaSongs) {
      return;
    }
    _isLoadingMoreIndiaSongs = true;
    _indiaPage += 1;
    notifyListeners();
    await fetchIndiaOnlineSongs(reset: false);
  }

  Future<void> selectIndiaCategory(String label, String query) async {
    _selectedIndiaCategory = label;
    _currentIndiaQuery = query;
    await fetchIndiaOnlineSongs(reset: true);
  }

  Future<void> searchIndiaOnlineSongs(String query) async {
    _selectedIndiaCategory = 'Search';
    _currentIndiaQuery = query;
    await fetchIndiaOnlineSongs(reset: true);
  }

  // --- ONLINE ARTISTS METHODS ---
  Future<void> fetchOnlineArtists({String query = ''}) async {
    _isLoadingOnlineArtists = true;
    notifyListeners();

    _onlineArtists = await _indiaMusicService.fetchOnlineArtists(query: query);
    _isLoadingOnlineArtists = false;
    notifyListeners();
  }

  Future<List<SongItem>> fetchSongsForOnlineArtist(
    OnlineArtist artist, {
    int page = 1,
  }) async {
    return await _indiaMusicService.fetchArtistSongs(
      artist,
      page: page,
      limit: 25,
    );
  }

  Future<void> _loadSavedOnlineSongs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('musix_saved_online_songs');
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List<dynamic>;
      for (final item in list) {
        final song = SongItem.fromJson(item as Map<String, dynamic>);
        _savedOnlineSongs[song.id] = song;
      }
    } catch (e) {
      debugPrint('Error loading saved online songs: $e');
    }
  }

  Future<void> _persistOnlineSong(SongItem song) async {
    if (!song.isOnline) return;
    _savedOnlineSongs[song.id] = song;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _savedOnlineSongs.values.map((s) => s.toJson()).toList(),
      );
      await prefs.setString('musix_saved_online_songs', encoded);
    } catch (e) {
      debugPrint('Error saving online song metadata: $e');
    }
  }

  void _onTrackChanged() {
    final song = currentSong;
    if (song != null) {
      if (!song.isOnline) {
        _incrementPlayCount(song.id);
      }
      _updateDynamicGlow(song);
      _syncHomeScreenWidget();
    }
    _loadLyricsForCurrentSong();
  }

  Future<void> _updateDynamicGlow(SongItem song) async {
    if (_glowSongId == song.id) return;
    _glowSongId = song.id;

    try {
      if (song.isOnline && song.artworkUrl != null && song.artworkUrl!.isNotEmpty) {
        final resp = await http
            .get(Uri.parse(song.artworkUrl!))
            .timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200) {
          final extracted = await ColorExtractor.extractFromBytes(resp.bodyBytes);
          if (currentSong?.id == song.id) {
            _glowColors = extracted;
            _syncHomeScreenWidget(newArtwork: resp.bodyBytes);
            notifyListeners();
          }
          return;
        }
      }

      final bytes = await _audioQuery.queryArtwork(
        song.id,
        ArtworkType.AUDIO,
        size: 160,
      );
      final extracted = await ColorExtractor.extractFromBytes(bytes);
      if (currentSong?.id == song.id) {
        _glowColors = extracted;
        if (bytes != null && bytes.isNotEmpty) {
          _syncHomeScreenWidget(newArtwork: bytes);
        }
        notifyListeners();
      }
    } catch (_) {
      _glowColors = AlbumGlowColors.defaultPurple;
      notifyListeners();
    }
  }

  Future<void> _loadPlayCounts() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = prefs.getStringList('musix_play_counts') ?? [];
    final map = <int, int>{};
    for (final entry in entries) {
      final parts = entry.split(':');
      if (parts.length == 2) {
        final id = int.tryParse(parts[0]);
        final count = int.tryParse(parts[1]);
        if (id != null && count != null) map[id] = count;
      }
    }
    _playCounts = map;
  }

  Future<void> _incrementPlayCount(int songId) async {
    _playCounts[songId] = (_playCounts[songId] ?? 0) + 1;
    final prefs = await SharedPreferences.getInstance();
    final encoded = _playCounts.entries.map((e) => '${e.key}:${e.value}').toList();
    await prefs.setStringList('musix_play_counts', encoded);
  }

  // --- CUSTOM PLAYLISTS CRUD ---
  Future<void> _loadPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('musix_user_playlists');
    if (raw != null && raw.isNotEmpty) {
      _playlists = UserPlaylist.decodeList(raw);
    }
  }

  Future<void> _savePlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'musix_user_playlists',
      UserPlaylist.encodeList(_playlists),
    );
  }

  Future<UserPlaylist> createPlaylist(String name, {int colorIndex = 0}) async {
    final playlist = UserPlaylist(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.trim(),
      songIds: const [],
      colorIndex: colorIndex,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _playlists.insert(0, playlist);
    notifyListeners();
    await _savePlaylists();
    return playlist;
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> renamePlaylist(String playlistId, String newName) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0 || newName.trim().isEmpty) return;
    _playlists[idx] = _playlists[idx].copyWith(name: newName.trim());
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> addSongsToPlaylist(
    String playlistId,
    List<int> newSongIds, {
    List<SongItem> onlineSongs = const [],
  }) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;

    for (final s in onlineSongs) {
      await _persistOnlineSong(s);
    }

    final updated = List<int>.from(_playlists[idx].songIds);
    for (final id in newSongIds) {
      if (!updated.contains(id)) {
        updated.add(id);
      }
    }
    _playlists[idx] = _playlists[idx].copyWith(songIds: updated);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> removeSongFromPlaylist(String playlistId, int songId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final updated = List<int>.from(_playlists[idx].songIds)..remove(songId);
    _playlists[idx] = _playlists[idx].copyWith(songIds: updated);
    notifyListeners();
    await _savePlaylists();
  }

  List<SongItem> getSongsForPlaylist(UserPlaylist playlist) {
    final songMap = _combinedSongLookup;
    return playlist.songIds
        .map((id) => songMap[id])
        .whereType<SongItem>()
        .toList();
  }

  // --- GAPLESS TAB-AWARE DJ / PARTY MASHUP MODE ---
  Future<void> setDjSnippetSeconds(int modeValue) async {
    _djSnippetSeconds = modeValue;
    notifyListeners();
    if (_isDjMode) {
      await startDjMode(snippetSeconds: modeValue);
    }
  }

  int _resolveSnippetDuration() {
    if (_djSnippetSeconds == -1) {
      return 16;
    }
    return 5 + _random.nextInt(36);
  }

  ClippingAudioSource _buildDjClip(SongItem song, int snippetSec) {
    final maxAllowedMs = (song.durationMs - 1500).clamp(3000, song.durationMs);
    final effectiveClipMs = (snippetSec * 1000).clamp(3000, maxAllowedMs);
    int startMs = 0;
    int endMs = effectiveClipMs;

    if (song.durationMs > effectiveClipMs + 2500) {
      if (_djSnippetSeconds == -1) {
        const hookAnchors = [0.28, 0.54, 0.74];
        final chosenAnchor = hookAnchors[_random.nextInt(hookAnchors.length)];
        final maxStart = (song.durationMs - effectiveClipMs - 1000)
            .clamp(0, song.durationMs);
        startMs = (song.durationMs * chosenAnchor).round().clamp(0, maxStart);
        endMs = startMs + effectiveClipMs;
      } else {
        final minStart = (song.durationMs * 0.08).round();
        final maxStart = (song.durationMs - effectiveClipMs - 1000)
            .clamp(minStart, (song.durationMs * 0.80).round());
        startMs = maxStart > minStart
            ? minStart + _random.nextInt(maxStart - minStart + 1)
            : minStart;
        endMs = startMs + effectiveClipMs;
      }
    } else if (song.durationMs > 3000) {
      startMs = 0;
      endMs = song.durationMs - 500;
    }

    return ClippingAudioSource(
      child: AudioSource.uri(Uri.parse(song.uri)),
      start: Duration(milliseconds: startMs),
      end: Duration(milliseconds: endMs),
      tag: song.toMediaItem(),
    );
  }

  List<SongItem> _pickRandomDjBatch(int count) {
    final pool = _resolveActiveTabPool();
    final batch = <SongItem>[];
    for (int i = 0; i < count; i++) {
      SongItem candidate;
      if (pool.length == 1) {
        candidate = pool.first;
      } else {
        do {
          candidate = pool[_random.nextInt(pool.length)];
        } while (candidate.id == _lastDjSongId);
      }
      _lastDjSongId = candidate.id;
      batch.add(candidate);
    }
    return batch;
  }

  Future<void> startDjMode({int? snippetSeconds}) async {
    final pool = _resolveActiveTabPool();
    if (pool.isEmpty) return;
    if (snippetSeconds != null) {
      _djSnippetSeconds = snippetSeconds;
    }

    _djActiveSourceLabel = currentTabContextName;
    _isRingtonePreviewActive = false;
    _isDjMode = true;

    final batch = _pickRandomDjBatch(20);
    final durations = List<int>.generate(batch.length, (_) => _resolveSnippetDuration());
    final clips = List<AudioSource>.generate(
      batch.length,
      (i) => _buildDjClip(batch[i], durations[i]),
    );

    _queue = batch;
    _djClipDurations = durations;
    _activeQueueIndex = 0;
    djCountdownNotifier.value = durations.first;
    _saveLastQueue(batch, 0);

    _djPlaylist = ConcatenatingAudioSource(
      useLazyPreparation: false,
      children: clips,
    );

    await _player.setShuffleModeEnabled(false);
    await _player.setLoopMode(LoopMode.off);
    await _player.setVolume(1.0);
    await _player.setAudioSource(
      _djPlaylist!,
      initialIndex: 0,
      initialPosition: Duration.zero,
    );
    await _syncHardwareEqualizer();
    await _player.play();

    _onTrackChanged();
    _syncHomeScreenWidget();
    notifyListeners();
  }

  Future<void> _appendMoreDjClips() async {
    if (!_isDjMode || _isAppendingDj || _djPlaylist == null) {
      return;
    }
    _isAppendingDj = true;
    try {
      final batch = _pickRandomDjBatch(20);
      final durations = List<int>.generate(batch.length, (_) => _resolveSnippetDuration());
      final clips = List<AudioSource>.generate(
        batch.length,
        (i) => _buildDjClip(batch[i], durations[i]),
      );

      _queue.addAll(batch);
      _djClipDurations.addAll(durations);
      await _djPlaylist!.addAll(clips);
    } catch (e) {
      debugPrint('Error appending DJ clips: $e');
    } finally {
      _isAppendingDj = false;
    }
  }

  Future<void> stopDjMode({bool restoreFullQueue = true}) async {
    final wasDj = _isDjMode;
    final activeTrack = currentSong;
    final wasPlaying = _player.playing;

    _isDjMode = false;
    _djPlaylist = null;
    _djClipDurations = [];
    djCountdownNotifier.value = 0;
    await _player.setVolume(1.0);

    if (wasDj && restoreFullQueue) {
      final basePool = (activeTrack != null && activeTrack.isOnline)
          ? (_indiaSongs.isNotEmpty ? _indiaSongs : [activeTrack])
          : (filteredSongs.isNotEmpty
              ? filteredSongs
              : (activeTrack != null ? [activeTrack] : <SongItem>[]));

      if (basePool.isNotEmpty) {
        int startIdx = activeTrack != null
            ? basePool.indexWhere((s) => s.id == activeTrack.id)
            : 0;
        final rebuiltQueue = List<SongItem>.from(basePool);
        if (startIdx < 0 && activeTrack != null) {
          rebuiltQueue.insert(0, activeTrack);
          startIdx = 0;
        } else if (startIdx < 0) {
          startIdx = 0;
        }

        _queue = rebuiltQueue;
        _activeQueueIndex = startIdx;
        _saveLastQueue(rebuiltQueue, startIdx);

        final fullSources = _queue.map((song) {
          return AudioSource.uri(
            Uri.parse(song.uri),
            tag: song.toMediaItem(),
          );
        }).toList();

        final normalPlaylist = ConcatenatingAudioSource(
          useLazyPreparation: true,
          children: fullSources,
        );

        await _player.setAudioSource(
          normalPlaylist,
          initialIndex: startIdx,
          initialPosition: Duration.zero,
        );
        if (wasPlaying) {
          await _player.play();
        }
      }
    }

    _syncHomeScreenWidget();
    notifyListeners();
  }

  // --- RINGTONE CUTTER PREVIEW ---
  Future<void> playRingtonePreview(
    SongItem song, {
    required int startMs,
    required int endMs,
  }) async {
    if (_isDjMode) {
      await stopDjMode(restoreFullQueue: false);
    }

    _ringtoneStartMs = startMs;
    _ringtoneEndMs = endMs;
    _isRingtonePreviewActive = true;
    _isLoopingBackPreview = false;

    final alreadyLoaded =
        _queue.length == 1 && _queue.first.id == song.id && _player.audioSource != null;

    if (!alreadyLoaded) {
      _queue = [song];
      _activeQueueIndex = 0;
      final source = AudioSource.uri(
        Uri.parse(song.uri),
        tag: song.toMediaItem(),
      );
      await _player.setLoopMode(LoopMode.off);
      await _player.setAudioSource(
        source,
        initialPosition: Duration(milliseconds: startMs),
      );
    }

    await _player.setVolume(1.0);
    await _player.seek(Duration(milliseconds: startMs));
    await _player.play();
    notifyListeners();
  }

  void updateRingtonePreviewBounds({required int startMs, required int endMs}) {
    _ringtoneStartMs = startMs;
    _ringtoneEndMs = endMs;
  }

  Future<void> seekRingtonePreview(int targetMs) async {
    if (_isRingtonePreviewActive) {
      await _player.seek(Duration(milliseconds: targetMs));
    }
  }

  Future<void> stopRingtonePreview() async {
    _isRingtonePreviewActive = false;
    _isLoopingBackPreview = false;
    if (_player.playing) {
      await _player.pause();
    }
    notifyListeners();
  }

  // --- LYRICS ---
  Future<void> _loadLyricsForCurrentSong({bool forceRefresh = false}) async {
    final song = currentSong;
    if (song == null) {
      _currentLyrics = null;
      _loadedLyricsSongId = null;
      _isLoadingLyrics = false;
      notifyListeners();
      return;
    }

    if (!forceRefresh && _loadedLyricsSongId == song.id) return;

    _loadedLyricsSongId = song.id;
    _isLoadingLyrics = true;
    _currentLyrics = null;
    notifyListeners();

    final result = await _lyricsService.getLyrics(
      song,
      forceRefreshOnline: forceRefresh,
    );

    if (currentSong?.id == song.id) {
      _currentLyrics = result;
      _isLoadingLyrics = false;
      notifyListeners();
    }
  }

  Future<void> refreshLyrics() async {
    await _loadLyricsForCurrentSong(forceRefresh: true);
  }

  // --- FAVORITES & EQUALIZER ---
  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('musix_favorites') ?? [];
    _favoriteIds =
        saved.map((e) => int.tryParse(e) ?? -1).where((id) => id != -1).toSet();
  }

  Future<void> _saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'musix_favorites',
      _favoriteIds.map((e) => e.toString()).toList(),
    );
  }

  Future<void> _loadEqSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _eqEnabled = prefs.getBool('musix_eq_enabled') ?? false;
    _eqPreset = prefs.getString('musix_eq_preset') ?? 'Normal';
    _bassBoostDb = prefs.getDouble('musix_bass_boost') ?? 0.0;
    final rawBands = prefs.getStringList('musix_eq_bands');
    if (rawBands != null && rawBands.isNotEmpty) {
      _bandGains = rawBands.map((e) => double.tryParse(e) ?? 0.0).toList();
    }
  }

  Future<void> _saveEqSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('musix_eq_enabled', _eqEnabled);
    await prefs.setString('musix_eq_preset', _eqPreset);
    await prefs.setDouble('musix_bass_boost', _bassBoostDb);
    await prefs.setStringList(
      'musix_eq_bands',
      _bandGains.map((e) => e.toString()).toList(),
    );
  }

  Future<void> _syncHardwareEqualizer() async {
    if (!Platform.isAndroid) return;
    try {
      await _equalizer.setEnabled(_eqEnabled);
      await _loudnessEnhancer.setEnabled(_eqEnabled && _bassBoostDb > 0.1);
      if (_eqEnabled && _bassBoostDb > 0.1) {
        await _loudnessEnhancer.setTargetGain(_bassBoostDb);
      }

      final params = await _equalizer.parameters;
      _eqParameters = params;

      if (_bandGains.length != params.bands.length) {
        final adjusted = List<double>.filled(params.bands.length, 0.0);
        for (int i = 0; i < adjusted.length && i < _bandGains.length; i++) {
          adjusted[i] = _bandGains[i].clamp(params.minDecibels, params.maxDecibels);
        }
        _bandGains = adjusted;
      }

      for (int i = 0; i < params.bands.length; i++) {
        final target = _bandGains[i].clamp(params.minDecibels, params.maxDecibels);
        await params.bands[i].setGain(target);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Equalizer sync error: $e');
    }
  }

  Future<void> setEqEnabled(bool enabled) async {
    _eqEnabled = enabled;
    notifyListeners();
    await _saveEqSettings();
    await _syncHardwareEqualizer();
  }

  Future<void> setBandGain(int index, double gain) async {
    if (index < 0 || index >= _bandGains.length) return;
    final clamped = gain.clamp(eqMinDb, eqMaxDb);
    _bandGains[index] = clamped;
    _eqPreset = 'Custom';
    notifyListeners();

    if (Platform.isAndroid &&
        _eqParameters != null &&
        index < _eqParameters!.bands.length) {
      try {
        await _eqParameters!.bands[index].setGain(clamped);
      } catch (e) {
        debugPrint('Band gain update error: $e');
      }
    }
    await _saveEqSettings();
  }

  Future<void> applyEqPreset(String presetName) async {
    final values = eqPresets[presetName];
    if (values == null) return;

    _eqPreset = presetName;
    final count = _bandGains.length;
    final updated = List<double>.filled(count, 0.0);

    for (int i = 0; i < count; i++) {
      final sourceIdx =
          ((i / count) * values.length).floor().clamp(0, values.length - 1);
      updated[i] = values[sourceIdx].clamp(eqMinDb, eqMaxDb);
    }
    _bandGains = updated;

    if (!_eqEnabled && presetName != 'Normal') {
      _eqEnabled = true;
    }

    notifyListeners();
    await _saveEqSettings();
    await _syncHardwareEqualizer();
  }

  Future<void> setBassBoost(double db) async {
    _bassBoostDb = db.clamp(0.0, 12.0);
    if (_bassBoostDb > 0.1 && !_eqEnabled) {
      _eqEnabled = true;
    }
    notifyListeners();
    await _saveEqSettings();
    await _syncHardwareEqualizer();
  }

  Future<void> resetEqualizer() async {
    _eqPreset = 'Normal';
    _bassBoostDb = 0.0;
    _bandGains = List<double>.filled(_bandGains.length, 0.0);
    notifyListeners();
    await _saveEqSettings();
    await _syncHardwareEqualizer();
  }

  Future<bool> checkAndRequestPermissions() async {
    _isLoading = true;
    notifyListeners();

    bool granted = false;

    if (Platform.isAndroid) {
      // Check existing grants first so background widget wakes never hang on Activity permission dialogs
      granted = await Permission.audio.isGranted ||
          await Permission.storage.isGranted;

      if (!granted) {
        final audioStatus = await Permission.audio
            .request()
            .timeout(const Duration(seconds: 3), onTimeout: () => PermissionStatus.denied);
        if (audioStatus.isGranted) {
          granted = true;
        } else {
          final storageStatus = await Permission.storage
              .request()
              .timeout(const Duration(seconds: 3), onTimeout: () => PermissionStatus.denied);
          granted = storageStatus.isGranted;
        }
      }

      if (!await Permission.notification.isGranted) {
        await Permission.notification
            .request()
            .timeout(const Duration(seconds: 2), onTimeout: () => PermissionStatus.denied);
      }

      if (await Permission.microphone.isGranted) {
        await _beatDetector.retryAttach(_player);
      } else {
        final micStatus = await Permission.microphone
            .request()
            .timeout(const Duration(seconds: 2), onTimeout: () => PermissionStatus.denied);
        if (micStatus.isGranted) {
          await _beatDetector.retryAttach(_player);
        }
      }
    } else {
      granted = await _audioQuery.permissionsStatus();
      if (!granted) {
        granted = await _audioQuery.permissionsRequest();
      }
    }

    if (!granted) {
      granted = await _audioQuery.permissionsStatus();
    }

    _hasPermission = granted;

    if (_hasPermission) {
      await fetchLibrary();
    } else {
      _isLoading = false;
      notifyListeners();
    }

    return _hasPermission;
  }

  Future<void> fetchLibrary() async {
    _isLoading = true;
    notifyListeners();

    try {
      final rawSongs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      _allSongs = rawSongs
          .where((s) => (s.duration ?? 0) >= 5000 && (s.uri ?? '').isNotEmpty)
          .map((s) => SongItem.fromSongModel(s))
          .toList();
    } catch (e) {
      debugPrint('Error querying device audio: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> playSongs(
    List<SongItem> songs, {
    int initialIndex = 0,
    bool shuffle = false,
  }) async {
    if (songs.isEmpty) return;

    if (_isDjMode) {
      await stopDjMode(restoreFullQueue: false);
    }
    _isRingtonePreviewActive = false;

    _queue = List.from(songs);
    _activeQueueIndex = initialIndex;
    _saveLastQueue(songs, initialIndex);

    final sources = _queue.map((song) {
      return AudioSource.uri(
        Uri.parse(song.uri),
        tag: song.toMediaItem(),
      );
    }).toList();

    final playlist = ConcatenatingAudioSource(
      useLazyPreparation: true,
      children: sources,
    );

    await _player.setShuffleModeEnabled(shuffle);
    if (shuffle) {
      await _player.shuffle();
    }

    await _player.setAudioSource(
      playlist,
      initialIndex: initialIndex,
      initialPosition: Duration.zero,
    );
    await _syncHardwareEqualizer();
    await _player.play();
    _onTrackChanged();
    notifyListeners();
  }

Future<void> sharePlaylistQrImage(
    Uint8List pngBytes,
    String playlistName,
  ) async {
    if (!Platform.isAndroid) return;
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/musix_qr_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(pngBytes, flush: true);

      await _homeWidgetChannel.invokeMethod('shareImage', {
        'tempPath': file.path,
        'subject': '$playlistName • Musix Playlist QR',
        'text': 'Scan this QR code in Musix to add & play "$playlistName"!',
      });
    } catch (e) {
      debugPrint('Error sharing QR image: $e');
    }
  }
  
  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
    _syncKeepScreenOn();
    _syncHomeScreenWidget();
    notifyListeners();
  }

  Future<void> seekToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (_queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
    }
    if (!_player.playing) {
      await _player.play();
    }
  }

  Future<void> seekToPrevious() async {
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
    } else if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else {
      await _player.seek(Duration.zero);
    }
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _activeQueueIndex = index;
    await _player.seek(Duration.zero, index: index);
    if (!_player.playing) {
      await _player.play();
    }
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    final enabled = !_player.shuffleModeEnabled;
    if (enabled) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(enabled);
    notifyListeners();
  }

  Future<void> cycleRepeatMode() async {
    final current = _player.loopMode;
    LoopMode next;
    if (current == LoopMode.off) {
      next = LoopMode.all;
    } else if (current == LoopMode.all) {
      next = LoopMode.one;
    } else {
      next = LoopMode.off;
    }
    await _player.setLoopMode(next);
    notifyListeners();
  }

  Future<void> setSpeed(double speed) async {
    _playbackSpeed = speed;
    await _player.setSpeed(speed);
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSortOption(SortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  bool isFavorite(int songId) => _favoriteIds.contains(songId);

  Future<void> toggleFavorite(SongItem song) async {
    if (_favoriteIds.contains(song.id)) {
      _favoriteIds.remove(song.id);
    } else {
      _favoriteIds.add(song.id);
      if (song.isOnline) {
        await _persistOnlineSong(song);
      }
    }
    _syncHomeScreenWidget();
    notifyListeners();
    await _saveFavorites();
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration == null) {
      _sleepRemaining = null;
      notifyListeners();
      return;
    }

    _sleepRemaining = duration;
    notifyListeners();

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepRemaining == null) {
        timer.cancel();
        return;
      }
      final updated = _sleepRemaining! - const Duration(seconds: 1);
      if (updated.inSeconds <= 0) {
        timer.cancel();
        _sleepRemaining = null;
        _player.pause();
      } else {
        _sleepRemaining = updated;
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    importedPlaylistNotifier.dispose();
    _beatDetector.dispose();
    djCountdownNotifier.dispose();
    _sleepTimer?.cancel();
    _player.dispose();
    super.dispose();
  }
}