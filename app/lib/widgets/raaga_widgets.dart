import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/raaga_theme.dart';

/// Custom geometric RAAGA brand emblem — stylized vinyl crescent & saffron wave.
class RaagaLogoMark extends StatelessWidget {
  final double size;
  const RaagaLogoMark({super.key, this.size = 34});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RaagaColors.accentGradient,
        boxShadow: [
          BoxShadow(
            color: RaagaColors.saffron.withValues(alpha: 0.42),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Icon(Icons.graphic_eq_rounded, size: size * 0.56, color: RaagaColors.midnight),
      ),
    );
  }
}

/// Cached rounded artwork card with graceful cinematic placeholder gradient.
class RaagaArtwork extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;
  final Color accent;
  final IconData fallbackIcon;

  const RaagaArtwork({
    super.key,
    required this.url,
    this.size = 56,
    this.radius = 16,
    this.accent = RaagaColors.burgundy,
    this.fallbackIcon = Icons.music_note_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final child = (url != null && url!.isNotEmpty)
        ? CachedNetworkImage(
            imageUrl: url!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, __) => _placeholder(),
            errorWidget: (_, __, ___) => _placeholder(),
          )
        : _placeholder();

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: size, height: size, child: child),
    );
  }

  Widget _placeholder() => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [accent, RaagaColors.plumElevated],
          ),
        ),
        child: Center(
          child: Icon(fallbackIcon, color: RaagaColors.ivory.withValues(alpha: 0.65), size: size * 0.36),
        ),
      );
}

/// Compact pill badge clearly showing playback rights (Full Audio, 30s Preview, Open Official, Offline).
class PlaybackBadge extends StatelessWidget {
  final Song song;
  const PlaybackBadge({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    Color color;
    if (song.localFilePath != null && song.localFilePath!.isNotEmpty) {
      color = RaagaColors.success;
    } else {
      switch (song.playbackMode) {
        case PlaybackMode.localFile:
        case PlaybackMode.fullStream:
          color = RaagaColors.success;
        case PlaybackMode.preview30s:
          color = RaagaColors.previewBadge;
        case PlaybackMode.externalOnly:
          color = RaagaColors.warning;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Text(
        song.playbackBadge,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.2),
      ),
    );
  }
}

/// Horizontal song card designed for RAAGA's cinematic carousels.
class RaagaSongCard extends StatelessWidget {
  final Song song;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final double width;

  const RaagaSongCard({
    super.key,
    required this.song,
    required this.onTap,
    required this.onMore,
    this.width = 158,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: isDark
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    RaagaColors.plumElevated.withValues(alpha: 0.92),
                    RaagaColors.plumSurface.withValues(alpha: 0.85),
                  ],
                )
              : null,
          color: isDark ? null : RaagaColors.lightSurface,
          border: Border.all(color: isDark ? RaagaColors.hairlineDark : RaagaColors.hairlineLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.06),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                RaagaArtwork(url: song.artworkUrl, size: width - 20, radius: 16),
                Positioned(
                  top: 8,
                  left: 8,
                  child: PlaybackBadge(song: song),
                ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RaagaColors.accentGradient,
                      boxShadow: [
                        BoxShadow(
                          color: RaagaColors.saffron.withValues(alpha: 0.5),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Icon(
                      song.canPlayInApp ? Icons.play_arrow_rounded : Icons.open_in_new_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13.5),
                  ),
                ),
                GestureDetector(
                  onTap: onMore,
                  child: Icon(
                    Icons.more_horiz_rounded,
                    size: 18,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
            if (song.titleTelugu != null && song.titleTelugu!.isNotEmpty)
              Text(
                song.titleTelugu!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaagaTheme.telugu(
                  size: 11.5,
                  color: RaagaColors.amberGlow,
                ),
              ),
            const SizedBox(height: 2),
            Text(
              song.subtitleDisplay,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Versatile list tile used across search, playlists, albums, library, and radio.
class RaagaTrackTile extends StatelessWidget {
  final Song song;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final VoidCallback? onFavorite;
  final bool isFavorite;
  final bool isPlaying;
  final Widget? trailingExtra;

  const RaagaTrackTile({
    super.key,
    required this.song,
    required this.onTap,
    required this.onMore,
    this.onFavorite,
    this.isFavorite = false,
    this.isPlaying = false,
    this.trailingExtra,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: isPlaying
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: RaagaColors.saffron.withValues(alpha: 0.12),
                  border: Border.all(color: RaagaColors.saffron.withValues(alpha: 0.35)),
                )
              : null,
          child: Row(
            children: [
              RaagaArtwork(url: song.artworkUrl, size: 54, radius: 13),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: isPlaying ? RaagaColors.saffron : null,
                                ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        PlaybackBadge(song: song),
                      ],
                    ),
                    if (song.titleTelugu != null && song.titleTelugu!.isNotEmpty)
                      Text(
                        song.titleTelugu!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaagaTheme.telugu(
                          size: 11.5,
                          color: isDark ? RaagaColors.amberGlow : RaagaColors.lightAccent,
                        ),
                      ),
                    Text(
                      song.subtitleDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (trailingExtra != null) trailingExtra!,
              if (onFavorite != null)
                IconButton(
                  icon: Icon(
                    isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: isFavorite ? RaagaColors.saffron : Theme.of(context).textTheme.bodyMedium?.color,
                    size: 20,
                  ),
                  onPressed: onFavorite,
                ),
              IconButton(
                icon: const Icon(Icons.more_vert_rounded, size: 20),
                onPressed: onMore,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section header with dual English + Telugu subtitle & optional "See all" action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? titleTelugu;
  final VoidCallback? onSeeAll;

  const SectionHeader({super.key, required this.title, this.titleTelugu, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 4,
            height: titleTelugu != null ? 36 : 22,
            margin: const EdgeInsets.only(right: 10, bottom: 2),
            decoration: BoxDecoration(
              gradient: RaagaColors.accentGradient,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18)),
                if (titleTelugu != null && titleTelugu!.isNotEmpty)
                  Text(
                    titleTelugu!,
                    style: RaagaTheme.telugu(
                      size: 12,
                      color: Theme.of(context).textTheme.bodyMedium?.color,
                    ),
                  ),
              ],
            ),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(foregroundColor: RaagaColors.saffron),
              child: const Text('Explore'),
            ),
        ],
      ),
    );
  }
}

/// Utility to parse hex accent colors cleanly.
Color parseHexColor(String? hex, {Color fallback = RaagaColors.saffron}) {
  if (hex == null || hex.isEmpty) return fallback;
  final clean = hex.replaceAll('#', '');
  final full = clean.length == 6 ? 'FF$clean' : clean;
  final val = int.tryParse(full, radix: 16);
  return val == null ? fallback : Color(val);
}

String formatDuration(Duration d) {
  final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$mins:$secs' : '$mins:$secs';
}

/// Subtle radial ambient glow painted behind cinematic headers.
class AmbientGlowBackdrop extends StatelessWidget {
  final Color topAccent;
  final Widget child;
  const AmbientGlowBackdrop({super.key, this.topAccent = RaagaColors.burgundy, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!isDark) return child;
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.75, -0.9),
          radius: 1.45,
          colors: [
            topAccent.withValues(alpha: 0.58),
            RaagaColors.obsidian,
            RaagaColors.midnight,
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: child,
    );
  }
}

/// Subtle animated waveform indicator for mini-player and cards.
class MiniBarsIndicator extends StatefulWidget {
  final bool active;
  final Color color;
  const MiniBarsIndicator({super.key, required this.active, this.color = RaagaColors.saffron});

  @override
  State<MiniBarsIndicator> createState() => _MiniBarsIndicatorState();
}

class _MiniBarsIndicatorState extends State<MiniBarsIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          final h = widget.active
              ? 6 + 10 * ((math.sin((_ctrl.value * 2 * math.pi) + i * 1.4) + 1) / 2)
              : 4.0;
          return Container(
            width: 3,
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 1.2),
            decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(3)),
          );
        }),
      ),
    );
  }
}
