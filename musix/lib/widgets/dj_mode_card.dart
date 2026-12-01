import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';

class DjModeCard extends StatefulWidget {
  const DjModeCard({super.key});

  @override
  State<DjModeCard> createState() => _DjModeCardState();
}

class _DjModeCardState extends State<DjModeCard> {
  bool _isExpanded = false;
  bool _showDjView = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AudioProvider>();
    final isDjPlaying = provider.isDjMode;
    final songs = provider.filteredSongs;
    final selectedSec = provider.djSnippetSeconds;
    final contextName = provider.currentTabContextName;

    const options = [
      {'label': '5s', 'value': 5},
      {'label': '10s', 'value': 10},
      {'label': 'Random', 'value': 0},
      {'label': 'Famous', 'value': -1},
    ];

    final activeDj = isDjPlaying || _showDjView;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: _isExpanded ? 14 : 9,
      ),
      decoration: BoxDecoration(
        gradient: activeDj
            ? const LinearGradient(
                colors: [Color(0xFF5B21B6), Color(0xFF7E22CE), Color(0xFF2E1065)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: activeDj
              ? AppTheme.purpleGlow.withOpacity(0.7)
              : Colors.white.withOpacity(0.16),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.purpleVibrant.withOpacity(0.3),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Compact Always-Visible Header Row
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(14),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    activeDj ? Icons.album_rounded : Icons.shuffle_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeDj
                            ? 'DJ Mashup • ${isDjPlaying ? provider.djActiveSourceLabel : contextName}'
                            : 'Offline Mix & DJ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (isDjPlaying)
                        ValueListenableBuilder<int>(
                          valueListenable: provider.djCountdownNotifier,
                          builder: (_, remaining, __) {
                            final modeTag = selectedSec == -1
                                ? 'Famous Hook'
                                : (selectedSec == 0 ? 'Random' : '${selectedSec}s');
                            return Text(
                              '$modeTag • Next cut in ${remaining}s',
                              style: const TextStyle(
                                color: AppTheme.purpleGlow,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            );
                          },
                        )
                      else
                        Text(
                          _isExpanded
                              ? 'DJ uses active tab ($contextName)'
                              : 'Tap to expand DJ & Shuffle options',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.82),
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),

                // Quick Action Button
                SizedBox(
                  height: 32,
                  child: ElevatedButton.icon(
                    onPressed: (songs.isEmpty && provider.indiaSongs.isEmpty)
                        ? null
                        : () {
                            if (isDjPlaying) {
                              provider.stopDjMode();
                            } else if (_showDjView) {
                              provider.startDjMode();
                            } else if (songs.isNotEmpty) {
                              provider.playSongs(
                                songs,
                                initialIndex: 0,
                                shuffle: true,
                              );
                            }
                          },
                    icon: Icon(
                      isDjPlaying
                          ? Icons.stop_rounded
                          : (_showDjView
                              ? Icons.bolt_rounded
                              : Icons.shuffle_rounded),
                      size: 15,
                    ),
                    label: Text(
                      isDjPlaying
                          ? 'Stop'
                          : (_showDjView ? 'Start DJ' : 'Shuffle'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isDjPlaying ? Colors.redAccent : AppTheme.bgDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: _isExpanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),

          // Collapsible Expanded Controls
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(
                    color: Colors.white.withOpacity(0.14),
                    height: 1,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Mode:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppTheme.bgDark.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.14),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _modeSwitchButton(
                              label: 'Normal Mix',
                              icon: Icons.music_note_rounded,
                              active: !_showDjView,
                              onTap: () => setState(() => _showDjView = false),
                            ),
                            _modeSwitchButton(
                              label: 'DJ Mashup',
                              icon: Icons.bolt_rounded,
                              active: _showDjView,
                              onTap: () => setState(() => _showDjView = true),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_showDjView) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          'Cut:',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: options.map((opt) {
                              final val = opt['value'] as int;
                              final active = selectedSec == val;
                              return GestureDetector(
                                onTap: () => provider.setDjSnippetSeconds(val),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? Colors.white
                                        : Colors.black.withOpacity(0.28),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (val == -1) ...[
                                        Icon(
                                          Icons.local_fire_department_rounded,
                                          size: 13,
                                          color: active
                                              ? AppTheme.purpleVibrant
                                              : AppTheme.purpleGlow,
                                        ),
                                        const SizedBox(width: 3),
                                      ],
                                      Text(
                                        opt['label'] as String,
                                        style: TextStyle(
                                          color: active
                                              ? AppTheme.bgDark
                                              : Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    Text(
                      '${songs.length} local tracks ready • Tap Shuffle to play all randomly',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.82),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            crossFadeState: _isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 240),
          ),
        ],
      ),
    );
  }

  Widget _modeSwitchButton({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          gradient: active ? AppTheme.primaryGradient : null,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: active ? Colors.white : AppTheme.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : AppTheme.textSecondary,
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}