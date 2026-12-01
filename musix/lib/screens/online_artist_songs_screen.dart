import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/online_artist.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

class OnlineArtistSongsScreen extends StatefulWidget {
  final OnlineArtist artist;
  const OnlineArtistSongsScreen({super.key, required this.artist});

  @override
  State<OnlineArtistSongsScreen> createState() => _OnlineArtistSongsScreenState();
}

class _OnlineArtistSongsScreenState extends State<OnlineArtistSongsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<SongItem> _songs = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadSongs(reset: true);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      if (!_isLoading && !_isLoadingMore && _hasMore) {
        _loadSongs(reset: false);
      }
    }
  }

  Future<void> _loadSongs({required bool reset}) async {
    final provider = context.read<AudioProvider>();
    if (reset) {
      setState(() {
        _page = 1;
        _hasMore = true;
        _isLoading = true;
      });
    } else {
      setState(() {
        _page += 1;
        _isLoadingMore = true;
      });
    }

    final fetched = await provider.fetchSongsForOnlineArtist(
      widget.artist,
      page: _page,
    );

    if (!mounted) return;
    setState(() {
      if (reset) {
        _songs = fetched;
        _isLoading = false;
      } else {
        final existing = _songs.map((s) => s.id).toSet();
        _songs.addAll(fetched.where((s) => !existing.contains(s.id)));
        _isLoadingMore = false;
      }
      if (fetched.length < 10) {
        _hasMore = false;
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AudioProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.artist.name),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: AppTheme.cardGradient,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppTheme.purplePrimary.withOpacity(0.38),
              ),
            ),
            child: Row(
              children: [
                ClipOval(
                  child: widget.artist.imageUrl != null &&
                          widget.artist.imageUrl!.isNotEmpty
                      ? Image.network(
                          widget.artist.imageUrl!,
                          width: 74,
                          height: 74,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _fallbackIcon(),
                        )
                      : _fallbackIcon(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${widget.artist.subtitle} • ${_songs.length} songs',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _songs.isEmpty
                                ? null
                                : () => provider.playSongs(_songs, initialIndex: 0),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text('Play All'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.purplePrimary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: _songs.isEmpty
                                ? null
                                : () => provider.playSongs(
                                      _songs,
                                      initialIndex: 0,
                                      shuffle: true,
                                    ),
                            icon: const Icon(Icons.shuffle_rounded, size: 16),
                            label: const Text('Shuffle'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.purpleGlow,
                              side: const BorderSide(color: AppTheme.purplePrimary),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.purpleGlow),
                  )
                : _songs.isEmpty
                    ? const Center(
                        child: Text(
                          'No songs found for this artist.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.only(bottom: 90),
                        itemCount: _songs.length + (_isLoadingMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _songs.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: AppTheme.purpleGlow,
                                  ),
                                ),
                              ),
                            );
                          }
                          return SongTile(
                            song: _songs[index],
                            onTap: () => provider.playSongs(
                              _songs,
                              initialIndex: index,
                            ),
                          );
                        },
                      ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }

  Widget _fallbackIcon() {
    return Container(
      width: 74,
      height: 74,
      decoration: const BoxDecoration(gradient: AppTheme.primaryGradient),
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 36),
    );
  }
}