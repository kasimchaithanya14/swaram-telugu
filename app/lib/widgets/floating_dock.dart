import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import 'raaga_widgets.dart';

/// Original floating glass capsule navigation bar for RAAGA (5 sections):
/// Discover, Explore, Radio, My Music, Profile.
class RaagaFloatingDock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const RaagaFloatingDock({super.key, required this.currentIndex, required this.onTap});

  static const _items = [
    (icon: Icons.auto_awesome_rounded, label: 'Discover'),
    (icon: Icons.explore_rounded, label: 'Explore'),
    (icon: Icons.graphic_eq_rounded, label: 'Radio'),
    (icon: Icons.library_music_rounded, label: 'My Music'),
    (icon: Icons.person_rounded, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final compact = MediaQuery.of(context).size.width < 370;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(
          padding: EdgeInsets.fromLTRB(compact ? 10 : 16, 0, compact ? 10 : 16, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: compact ? 62 : 68,
                padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: RaagaColors.dockGradient,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: RaagaColors.amberGlow.withValues(alpha: 0.28),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.24),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(_items.length, (idx) {
                final item = _items[idx];
                final selected = idx == currentIndex;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: selected ? RaagaColors.accentGradient : null,
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: RaagaColors.amberGlow.withValues(alpha: 0.45),
                                  blurRadius: 16,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            item.icon,
                            size: selected ? 21 : 20,
                            color: selected ? RaagaColors.midnight : RaagaColors.ivory.withValues(alpha: 0.72),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 9.8,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                              color: selected ? RaagaColors.midnight : RaagaColors.ivory.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    ),
    ),
    );
  }
}

/// Sleek floating mini-player anchored directly above the capsule dock.
class RaagaMiniPlayer extends StatelessWidget {
  final VoidCallback onExpand;
  const RaagaMiniPlayer({super.key, required this.onExpand});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ValueListenableBuilder(
      valueListenable: state.audio.currentSong,
      builder: (context, song, _) {
        if (song == null) return const SizedBox.shrink();
        final isFav = state.isFavorite(song.id);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: GestureDetector(
            onTap: onExpand,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xF5191812), Color(0xF510100D)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: RaagaColors.amberGlow.withValues(alpha: 0.42),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            RaagaArtwork(url: song.artworkUrl, size: 44, radius: 12),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13.5, color: RaagaColors.ivory),
                                  ),
                                  Text(
                                    song.subtitleDisplay,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: RaagaColors.mutedRose),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: isFav ? RaagaColors.amberGlow : RaagaColors.ivory,
                                size: 20,
                              ),
                              onPressed: () => state.toggleFavorite(song),
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: state.audio.isPlayingNotifier,
                              builder: (_, playing, __) => InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => playing ? state.audio.pause() : state.audio.play(),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RaagaColors.accentGradient,
                                  ),
                                  child: Icon(
                                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: RaagaColors.midnight,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.skip_next_rounded, size: 22, color: RaagaColors.ivory),
                              onPressed: () => state.audio.skipToNext(),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder<Duration>(
                        valueListenable: state.audio.positionNotifier,
                        builder: (_, pos, __) {
                          final total = state.audio.durationNotifier.value.inMilliseconds;
                          final ratio = total > 0 ? (pos.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
                          return LinearProgressIndicator(
                            value: ratio,
                            minHeight: 2.5,
                            backgroundColor: Colors.white.withValues(alpha: 0.1),
                            valueColor: const AlwaysStoppedAnimation(RaagaColors.saffron),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        ),
        );
      },
    );
  }
}
