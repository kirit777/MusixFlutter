import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song_item.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/dj_mode_card.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';
import 'artists_tab.dart';
import 'india_online_tab.dart';
import 'playlists_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  int _selectedTabIndex = 0;

  static const _tabItems = [
    {'label': 'Songs', 'icon': Icons.music_note_rounded},
    {'label': 'Streaming', 'icon': Icons.smart_display_outlined},
    {'label': 'Playlists', 'icon': Icons.queue_music_rounded},
    {'label': 'Favorites', 'icon': Icons.favorite_border_rounded},
    {'label': 'Artists', 'icon': Icons.person_outline_rounded},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (_selectedTabIndex != _tabController.index) {
        setState(() => _selectedTabIndex = _tabController.index);
      }
      if (!_tabController.indexIsChanging) {
        context.read<AudioProvider>().setActiveHomeTab(_tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AudioProvider>();
    final totalSongCount =
        context.select<AudioProvider, int>((p) => p.totalSongCount);
    final isLoading = context.select<AudioProvider, bool>((p) => p.isLoading);
    final sortOption =
        context.select<AudioProvider, SortOption>((p) => p.sortOption);
    final hasAnySongs = context.select<AudioProvider, bool>(
      (p) => p.allSongs.isNotEmpty || p.indiaSongs.isNotEmpty,
    );

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Stack(
        children: [
          // Top Flowing Neon Purple Silk Wave Backdrop
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 220,
            child: IgnorePointer(
              child: CustomPaint(
                painter: const NeonSilkWavePainter(
                  verticalCenterRatio: 0.36,
                  phase: 0.6,
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top App Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/icon/app_logo.png',
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              gradient: AppTheme.primaryGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.music_note_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Musix',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3E187A).withOpacity(0.85),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFA855F7).withOpacity(0.45),
                          ),
                        ),
                        child: Text(
                          '$totalSongCount',
                          style: const TextStyle(
                            color: Color(0xFFE9D5FF),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _isSearching = !_isSearching;
                            if (!_isSearching) {
                              _searchController.clear();
                              provider.setSearchQuery('');
                            }
                          });
                        },
                        icon: Icon(
                          _isSearching
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                          color: Colors.white,
                        ),
                      ),
                      PopupMenuButton<SortOption>(
                        icon: const Icon(Icons.sort_rounded, color: Colors.white),
                        color: AppTheme.bgElevated,
                        onSelected: provider.setSortOption,
                        itemBuilder: (_) => [
                          _sortItem(
                            SortOption.title,
                            'Title (A - Z)',
                            sortOption,
                          ),
                          _sortItem(
                            SortOption.recent,
                            'Recently Added',
                            sortOption,
                          ),
                          _sortItem(
                            SortOption.duration,
                            'Duration',
                            sortOption,
                          ),
                          _sortItem(
                            SortOption.artist,
                            'Artist',
                            sortOption,
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: provider.fetchLibrary,
                        tooltip: 'Rescan Device',
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                // Local Library Search Input Field
                if (_isSearching)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      onChanged: provider.setSearchQuery,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search local songs, artists, or albums...',
                        hintStyle: const TextStyle(color: AppTheme.textSecondary),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppTheme.purpleGlow,
                        ),
                        filled: true,
                        fillColor: AppTheme.bgCard,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),

                // Collapsible Tab-Aware DJ / Mix Card
                if (!_isSearching && hasAnySongs) const DjModeCard(),

                // Custom Icon-Above-Label Neon Tab Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: List.generate(_tabItems.length, (index) {
                      final selected = _selectedTabIndex == index;
                      final item = _tabItems[index];
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          _tabController.animateTo(index);
                          setState(() => _selectedTabIndex = index);
                          provider.setActiveHomeTab(index);
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 44,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: selected
                                    ? const LinearGradient(
                                        colors: [
                                          Color(0xFF7C3AED),
                                          Color(0xFF4C1D95),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      )
                                    : null,
                                borderRadius: BorderRadius.circular(12),
                                border: selected
                                    ? Border.all(
                                        color: const Color(0xFFC084FC)
                                            .withOpacity(0.75),
                                        width: 1.2,
                                      )
                                    : null,
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: const Color(0xFF9333EA)
                                              .withOpacity(0.45),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                item['icon'] as IconData,
                                size: 20,
                                color: selected
                                    ? Colors.white
                                    : AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item['label'] as String,
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : AppTheme.textSecondary,
                                fontSize: 11.5,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: selected ? 26 : 0,
                              height: 3,
                              decoration: BoxDecoration(
                                color: const Color(0xFFC084FC),
                                borderRadius: BorderRadius.circular(3),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: const Color(0xFFC084FC)
                                              .withOpacity(0.8),
                                          blurRadius: 6,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),

                // Tab Views
                Expanded(
                  child: isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.purpleGlow,
                          ),
                        )
                      : TabBarView(
                          controller: _tabController,
                          children: const [
                            _LocalSongsTab(),
                            IndiaOnlineTab(),
                            PlaylistsTab(),
                            _FavoritesTab(),
                            ArtistsTab(),
                          ],
                        ),
                ),

                // Persistent Floating Neon Mini-Player
                const MiniPlayer(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<SortOption> _sortItem(
    SortOption option,
    String label,
    SortOption current,
  ) {
    final selected = option == current;
    return PopupMenuItem<SortOption>(
      value: option,
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppTheme.purpleGlow : AppTheme.textSecondary,
            size: 18,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: selected ? AppTheme.purpleGlow : AppTheme.textPrimary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalSongsTab extends StatelessWidget {
  const _LocalSongsTab();

  @override
  Widget build(BuildContext context) {
    final songs = context.select<AudioProvider, List<SongItem>>(
      (p) => p.filteredSongs,
    );

    if (songs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.music_off_rounded,
              size: 54,
              color: AppTheme.purplePrimary.withOpacity(0.5),
            ),
            const SizedBox(height: 12),
            const Text(
              'No songs found on your device.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 14.5,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      key: const PageStorageKey('local_songs_list'),
      padding: const EdgeInsets.only(top: 6, bottom: 105),
      itemCount: songs.length,
      itemBuilder: (context, index) {
        final song = songs[index];
        return SongTile(
          key: ValueKey('local_${song.id}'),
          song: song,
          onTap: () => context
              .read<AudioProvider>()
              .playSongs(songs, initialIndex: index),
        );
      },
    );
  }
}

class _FavoritesTab extends StatelessWidget {
  const _FavoritesTab();

  @override
  Widget build(BuildContext context) {
    final favorites = context.select<AudioProvider, List<SongItem>>(
      (p) => p.favoriteSongs,
    );

    if (favorites.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.favorite_border_rounded,
              size: 54,
              color: AppTheme.purplePrimary.withOpacity(0.5),
            ),
            const SizedBox(height: 12),
            const Text(
              'Tap the heart on any song to save it here.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 14.5,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      key: const PageStorageKey('favorites_list'),
      padding: const EdgeInsets.only(top: 6, bottom: 105),
      itemCount: favorites.length,
      itemBuilder: (context, index) {
        final song = favorites[index];
        return SongTile(
          key: ValueKey('fav_${song.id}'),
          song: song,
          onTap: () => context
              .read<AudioProvider>()
              .playSongs(favorites, initialIndex: index),
        );
      },
    );
  }
}