import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../services/india_music_service.dart';
import '../theme/app_theme.dart';
import '../widgets/song_tile.dart';

class IndiaOnlineTab extends StatefulWidget {
  const IndiaOnlineTab({super.key});

  @override
  State<IndiaOnlineTab> createState() => _IndiaOnlineTabState();
}

class _IndiaOnlineTabState extends State<IndiaOnlineTab> {
  final TextEditingController _onlineSearchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AudioProvider>();
      if (provider.indiaSongs.isEmpty && !provider.isLoadingIndiaSongs) {
        provider.fetchIndiaOnlineSongs();
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final threshold = _scrollController.position.maxScrollExtent - 260;
    if (_scrollController.position.pixels >= threshold) {
      context.read<AudioProvider>().loadMoreIndiaSongs();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _onlineSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final songs = provider.indiaSongs;
    final isLoading = provider.isLoadingIndiaSongs;
    final isLoadingMore = provider.isLoadingMoreIndiaSongs;
    final activeCategory = provider.selectedIndiaCategory;

    return Column(
      children: [
        // Online Streaming Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _onlineSearchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) {
                provider.searchIndiaOnlineSongs(value.trim());
              }
            },
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Stream Bollywood, Punjabi, Arijit, Tamil...',
              hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
              prefixIcon: const Icon(
                Icons.podcasts_rounded,
                color: AppTheme.purpleGlow,
                size: 21,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_onlineSearchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: AppTheme.textSecondary,
                      onPressed: () {
                        _onlineSearchController.clear();
                        setState(() {});
                        provider.selectIndiaCategory(
                          IndiaMusicService.indiaCategories.first['label']!,
                          IndiaMusicService.indiaCategories.first['query']!,
                        );
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.search_rounded, color: AppTheme.purpleGlow),
                    onPressed: () {
                      final q = _onlineSearchController.text.trim();
                      if (q.isNotEmpty) {
                        provider.searchIndiaOnlineSongs(q);
                      }
                    },
                  ),
                ],
              ),
              filled: true,
              fillColor: AppTheme.bgCard,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: AppTheme.purplePrimary.withOpacity(0.3),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: AppTheme.purplePrimary.withOpacity(0.25),
                ),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),

        // Category Chips
        SizedBox(
          height: 38,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: IndiaMusicService.indiaCategories.length,
            itemBuilder: (context, index) {
              final cat = IndiaMusicService.indiaCategories[index];
              final label = cat['label']!;
              final query = cat['query']!;
              final selected = activeCategory == label;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  selectedColor: AppTheme.purplePrimary,
                  backgroundColor: AppTheme.bgCard,
                  side: BorderSide(
                    color: selected
                        ? AppTheme.purpleGlow
                        : Colors.white.withOpacity(0.08),
                  ),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppTheme.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  onSelected: (_) {
                    _onlineSearchController.clear();
                    provider.selectIndiaCategory(label, query);
                  },
                ),
              );
            },
          ),
        ),

        // Online Streaming Header + Play All & Shuffle
        if (!isLoading && songs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.purpleGlow,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  'Online Streaming (${songs.length})',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => provider.playSongs(songs, initialIndex: 0),
                  icon: const Icon(
                    Icons.play_arrow_rounded,
                    color: AppTheme.purpleGlow,
                    size: 19,
                  ),
                  label: const Text(
                    'Play All',
                    style: TextStyle(
                      color: AppTheme.purpleGlow,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: () => provider.playSongs(
                    songs,
                    initialIndex: 0,
                    shuffle: true,
                  ),
                  icon: const Icon(
                    Icons.shuffle_rounded,
                    color: AppTheme.textPrimary,
                    size: 17,
                  ),
                  label: const Text(
                    'Shuffle',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Infinite-Scroll Online Songs List
        Expanded(
          child: isLoading
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppTheme.purpleGlow),
                      SizedBox(height: 12),
                      Text(
                        'Connecting to Online Stream...',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                )
              : songs.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.wifi_off_rounded,
                              size: 48,
                              color: AppTheme.purpleGlow.withOpacity(0.6),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Could not load online stream',
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Check your internet connection and tap Retry.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: provider.fetchIndiaOnlineSongs,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.purplePrimary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.only(top: 4, bottom: 95),
                      itemCount: songs.length + (isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == songs.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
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
                          song: songs[index],
                          onTap: () => provider.playSongs(
                            songs,
                            initialIndex: index,
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}