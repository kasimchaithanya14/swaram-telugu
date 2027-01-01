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
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 16, 0, compact ? 10 : 16, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: compact ? 62 : 68,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: isDark ? RaagaColors.dockGradient : null,
              color: isDark ? null : Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: isDark ? RaagaColors.hairlineDark : RaagaColors.hairlineLight,
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isDark ? Colors.black : RaagaColors.burgundy).withValues(alpha: isDark ? 0.55 : 0.14),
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
                        borderRadius: BorderRadius.circular(22),
                        gradient: selected ? RaagaColors.accentGradient : null,
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: RaagaColors.saffron.withValues(alpha: 0.42),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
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
                            color: selected
                                ? Colors.white
                                : (isDark ? RaagaColors.mutedRose : RaagaColors.lightMuted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 9.8,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : (isDark ? RaagaColors.mutedRose : RaagaColors.lightMuted),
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
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isFav = state.isFavorite(song.id);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: GestureDetector(
            onTap: onExpand,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [Color(0xEB3B1024), Color(0xEB1B1028)],
                          )
                        : null,
                    color: isDark ? null : Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: RaagaColors.saffron.withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: RaagaColors.burgundy.withValues(alpha: 0.35),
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
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13.5),
                                  ),
                                  Text(
                                    song.subtitleDisplay,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: isFav ? RaagaColors.saffron : null,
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
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.skip_next_rounded, size: 22),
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
        );
      },
    );
  }
}
