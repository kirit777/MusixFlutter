import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import 'online_artist_songs_screen.dart';

class ArtistsTab extends StatefulWidget {
  const ArtistsTab({super.key});

  @override
  State<ArtistsTab> createState() => _ArtistsTabState();
}

class _ArtistsTabState extends State<ArtistsTab> {
  final TextEditingController _artistSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AudioProvider>();
      if (provider.onlineArtists.isEmpty && !provider.isLoadingOnlineArtists) {
        provider.fetchOnlineArtists();
      }
    });
  }

  @override
  void dispose() {
    _artistSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final artists = provider.onlineArtists;
    final isLoading = provider.isLoadingOnlineArtists;

    return Column(
      children: [
        // Artist Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _artistSearchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (val) => provider.fetchOnlineArtists(query: val.trim()),
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search Indian singers & composers...',
              hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
              prefixIcon: const Icon(
                Icons.person_search_rounded,
                color: AppTheme.purpleGlow,
                size: 21,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_artistSearchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: AppTheme.textSecondary,
                      onPressed: () {
                        _artistSearchController.clear();
                        setState(() {});
                        provider.fetchOnlineArtists();
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.search_rounded, color: AppTheme.purpleGlow),
                    onPressed: () => provider.fetchOnlineArtists(
                      query: _artistSearchController.text.trim(),
                    ),
                  ),
                ],
              ),
              filled: true,
              fillColor: AppTheme.bgCard,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: AppTheme.purplePrimary.withOpacity(0.28),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: AppTheme.purplePrimary.withOpacity(0.24),
                ),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),

        Expanded(
          child: isLoading
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppTheme.purpleGlow),
                      SizedBox(height: 12),
                      Text(
                        'Loading Top Artists...',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                )
              : artists.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person_off_rounded,
                            size: 48,
                            color: AppTheme.purpleGlow.withOpacity(0.55),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'No artists found',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => provider.fetchOnlineArtists(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.purplePrimary,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Reload Artists'),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 95),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.84,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                      ),
                      itemCount: artists.length,
                      itemBuilder: (context, index) {
                        final artist = artists[index];
                        return GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => OnlineArtistSongsScreen(
                                  artist: artist,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.bgCard,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppTheme.purplePrimary.withOpacity(0.24),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppTheme.purpleGlow.withOpacity(0.5),
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppTheme.purpleVibrant.withOpacity(0.3),
                                        blurRadius: 14,
                                      ),
                                    ],
                                  ),
                                  child: ClipOval(
                                    child: artist.imageUrl != null &&
                                            artist.imageUrl!.isNotEmpty
                                        ? Image.network(
                                            artist.imageUrl!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _fallbackAvatar(),
                                          )
                                        : _fallbackAvatar(),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  artist.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  artist.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _fallbackAvatar() {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: const Icon(
        Icons.person_rounded,
        color: Colors.white,
        size: 46,
      ),
    );
  }
}