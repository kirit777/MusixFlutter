import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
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
    final provider = context.watch<AudioProvider>();
    final songs = provider.filteredSongs;
    final favorites = provider.favoriteSongs;

    return Scaffold(
      body: SafeArea(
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
                          Icons.graphic_eq_rounded,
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
                      color: AppTheme.textPrimary,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.bgElevated,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${provider.totalSongCount}',
                      style: const TextStyle(
                        color: AppTheme.purpleGlow,
                        fontWeight: FontWeight.w700,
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
                      _isSearching ? Icons.close_rounded : Icons.search_rounded,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  PopupMenuButton<SortOption>(
                    icon: const Icon(Icons.sort_rounded, color: AppTheme.textPrimary),
                    color: AppTheme.bgElevated,
                    onSelected: provider.setSortOption,
                    itemBuilder: (_) => [
                      _sortItem(SortOption.title, 'Title (A - Z)', provider.sortOption),
                      _sortItem(SortOption.recent, 'Recently Added', provider.sortOption),
                      _sortItem(SortOption.duration, 'Duration', provider.sortOption),
                      _sortItem(SortOption.artist, 'Artist', provider.sortOption),
                    ],
                  ),
                  IconButton(
                    onPressed: provider.fetchLibrary,
                    tooltip: 'Rescan Device',
                    icon: const Icon(Icons.refresh_rounded, color: AppTheme.textPrimary),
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
                    prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.purpleGlow),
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

            // Collapsible Tab-Aware DJ / Mix Bar
            if (!_isSearching && (songs.isNotEmpty || provider.indiaSongs.isNotEmpty))
              const DjModeCard(),

            // 5 Streamlined Tabs (Albums removed)
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorColor: AppTheme.purpleGlow,
              indicatorWeight: 3,
              labelColor: AppTheme.textPrimary,
              unselectedLabelColor: AppTheme.textSecondary,
              dividerColor: Colors.white10,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              tabs: const [
                Tab(text: 'Songs'),
                Tab(text: 'Streaming'),
                Tab(text: 'Playlists'),
                Tab(text: 'Favorites'),
                Tab(text: 'Artists'),
              ],
            ),

            // Tab Views
            Expanded(
              child: provider.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppTheme.purpleGlow),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        // 1. Local Songs Tab
                        songs.isEmpty
                            ? _emptyState(
                                Icons.music_off_rounded,
                                'No songs found on your device.',
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.only(top: 8, bottom: 90),
                                itemCount: songs.length,
                                itemBuilder: (context, index) {
                                  return SongTile(
                                    song: songs[index],
                                    onTap: () => provider.playSongs(
                                      songs,
                                      initialIndex: index,
                                    ),
                                  );
                                },
                              ),

                        // 2. Online Streaming Tab (Infinite Pagination)
                        const IndiaOnlineTab(),

                        // 3. Playlists + Smart Auto-Playlists Tab
                        const PlaylistsTab(),

                        // 4. Favorites Tab (Local + Online Streaming)
                        favorites.isEmpty
                            ? _emptyState(
                                Icons.favorite_border_rounded,
                                'Tap the heart on any song to save it here.',
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.only(top: 8, bottom: 90),
                                itemCount: favorites.length,
                                itemBuilder: (context, index) {
                                  return SongTile(
                                    song: favorites[index],
                                    onTap: () => provider.playSongs(
                                      favorites,
                                      initialIndex: index,
                                    ),
                                  );
                                },
                              ),

                        // 5. Online Artists Tab
                        const ArtistsTab(),
                      ],
                    ),
            ),

            // Persistent Bottom Mini-Player
            const MiniPlayer(),
          ],
        ),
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

  Widget _emptyState(IconData icon, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 54, color: AppTheme.purplePrimary.withOpacity(0.5)),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 14.5,
            ),
          ),
        ],
      ),
    );
  }
}