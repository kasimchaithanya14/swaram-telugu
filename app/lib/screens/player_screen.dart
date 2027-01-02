import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/audio_player_service.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/audio_waveform.dart';
import '../widgets/raaga_widgets.dart';
import 'lyrics_screen.dart';
import 'youtube_embed_screen.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  Color _dominantColor = RaagaColors.burgundy;
  String? _lastArtUrl;

  Future<void> _updatePalette(String? url) async {
    if (url == null || url.isEmpty || url == _lastArtUrl) return;
    _lastArtUrl = url;
    try {
      final pal = await PaletteGenerator.fromImageProvider(
        NetworkImage(url),
        size: const Size(120, 120),
      );
      if (mounted && pal.dominantColor != null) {
        setState(() => _dominantColor = pal.dominantColor!.color);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ValueListenableBuilder<Song?>(
      valueListenable: state.audio.currentSong,
      builder: (context, song, _) {
        if (song == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Now Playing')),
            body: const Center(child: Text('Select any Telugu track to begin listening.')),
          );
        }
        _updatePalette(song.artworkUrl);

        return Scaffold(
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _dominantColor.withValues(alpha: 0.78),
                  RaagaColors.wineDeep.withValues(alpha: 0.85),
                  RaagaColors.midnight,
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final artSize = (constraints.maxWidth * 0.72)
                      .clamp(190.0, (constraints.maxHeight * 0.38).clamp(190.0, 320.0));
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Column(
                          children: [
                            Text(
                              state.appName.toUpperCase(),
                              style: const TextStyle(fontSize: 10, letterSpacing: 2.0, color: Colors.white70, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            PlaybackBadge(song: song),
                            ValueListenableBuilder<String?>(
                              valueListenable: state.audio.activeQualityLabel,
                              builder: (_, qLabel, __) => qLabel == null
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        qLabel,
                                        style: const TextStyle(fontSize: 9.5, color: Colors.white60, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.queue_music_rounded, color: Colors.white),
                          onPressed: () => _showQueueSheet(context, state),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Cinematic glowing artwork (fits every mobile screen height)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: _dominantColor.withValues(alpha: 0.65),
                            blurRadius: 42,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: RaagaArtwork(
                        url: song.artworkUrl,
                        size: artSize,
                        radius: 28,
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Title + Favorite
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                song.subtitleDisplay,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            state.isFavorite(song.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: state.isFavorite(song.id) ? RaagaColors.saffron : Colors.white,
                            size: 28,
                          ),
                          onPressed: () => state.toggleFavorite(song),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (song.isPreviewOnly)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: RaagaColors.warning.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RaagaColors.warning.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.info_outline_rounded, size: 15, color: RaagaColors.warning),
                            const SizedBox(width: 6),
                            const Flexible(
                              child: Text(
                                '30s iTunes preview only.',
                                style: TextStyle(fontSize: 11, color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 6),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                foregroundColor: RaagaColors.saffron,
                              ),
                              onPressed: () {
                                state.audio.pause();
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => YouTubeEmbedScreen(song: song)),
                                );
                              },
                              child: const Text('Play Full Song', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      ),
                    ValueListenableBuilder<String?>(
                      valueListenable: state.audio.errorNotifier,
                      builder: (_, err, __) => err == null
                          ? const SizedBox.shrink()
                          : Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: RaagaColors.danger.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(err, style: const TextStyle(fontSize: 11, color: Colors.white)),
                            ),
                    ),
                    // Animated waveform + Seek slider
                    ValueListenableBuilder<Duration>(
                      valueListenable: state.audio.positionNotifier,
                      builder: (_, pos, __) {
                        return ValueListenableBuilder<Duration>(
                          valueListenable: state.audio.durationNotifier,
                          builder: (_, dur, __) {
                            final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                            final valMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);
                            return Column(
                              children: [
                                ValueListenableBuilder<bool>(
                                  valueListenable: state.audio.isPlayingNotifier,
                                  builder: (_, playing, __) => RaagaAudioWaveform(
                                    isPlaying: playing,
                                    progress: valMs / maxMs,
                                    accentColor: RaagaColors.saffron,
                                  ),
                                ),
                                Slider(
                                  value: valMs,
                                  min: 0,
                                  max: maxMs,
                                  onChanged: (v) => state.audio.seek(Duration(milliseconds: v.round())),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(formatDuration(pos), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                    Text(formatDuration(dur), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                  ],
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    // Primary playback controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ValueListenableBuilder<bool>(
                          valueListenable: state.audio.shuffleNotifier,
                          builder: (_, shuf, __) => IconButton(
                            icon: Icon(Icons.shuffle_rounded, color: shuf ? RaagaColors.saffron : Colors.white70),
                            onPressed: state.audio.toggleShuffle,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.skip_previous_rounded, size: 36, color: Colors.white),
                          onPressed: state.audio.skipToPrevious,
                        ),
                        ValueListenableBuilder<bool>(
                          valueListenable: state.audio.isPlayingNotifier,
                          builder: (_, playing, __) => GestureDetector(
                            onTap: () => playing ? state.audio.pause() : state.audio.play(),
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RaagaColors.accentGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: RaagaColors.saffron.withValues(alpha: 0.52),
                                    blurRadius: 24,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Icon(
                                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                size: 42,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.skip_next_rounded, size: 36, color: Colors.white),
                          onPressed: state.audio.skipToNext,
                        ),
                        ValueListenableBuilder<RaagaRepeatMode>(
                          valueListenable: state.audio.repeatNotifier,
                          builder: (_, mode, __) => IconButton(
                            icon: Icon(
                              mode == RaagaRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                              color: mode == RaagaRepeatMode.off ? Colors.white70 : RaagaColors.saffron,
                            ),
                            onPressed: state.audio.cycleRepeatMode,
                          ),
                        ),
                      ],
                    ),
                    // Volume control
                    ValueListenableBuilder<double>(
                      valueListenable: state.audio.volumeNotifier,
                      builder: (_, vol, __) => Row(
                        children: [
                          const Icon(Icons.volume_down_rounded, color: Colors.white60, size: 18),
                          Expanded(
                            child: Slider(
                              value: vol,
                              min: 0,
                              max: 1,
                              onChanged: state.audio.setVolume,
                            ),
                          ),
                          const Icon(Icons.volume_up_rounded, color: Colors.white60, size: 18),
                        ],
                      ),
                    ),
                    // Secondary utility strip
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: Colors.white70),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LyricsScreen(song: song))),
                          icon: const Icon(Icons.lyrics_rounded, size: 18),
                          label: const Text('Lyrics'),
                        ),
                        if (song.isDownloadable)
                          TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: RaagaColors.success),
                            onPressed: () async {
                              final err = await state.downloads.downloadSong(
                                song,
                                preferredQuality: state.audio.preferredQuality,
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Saved full track for offline playback')),
                              );
                            },
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: Text(state.downloads.isDownloaded(song.id) ? 'Saved' : 'Download'),
                          ),
                        if (song.officialUrl != null && song.officialUrl!.isNotEmpty)
                          TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: RaagaColors.warning),
                            onPressed: () => launchUrl(Uri.parse(song.officialUrl!), mode: LaunchMode.externalApplication),
                            icon: const Icon(Icons.open_in_new_rounded, size: 18),
                            label: const Text('Official'),
                          ),
                        IconButton(
                          tooltip: 'Sleep Timer',
                          icon: ValueListenableBuilder<Duration?>(
                            valueListenable: state.audio.sleepRemainingNotifier,
                            builder: (_, rem, __) => Icon(
                              Icons.bedtime_rounded,
                              color: rem != null ? RaagaColors.amberGlow : Colors.white70,
                              size: 20,
                            ),
                          ),
                          onPressed: () => _showSleepTimerSheet(context, state),
                        ),
                        IconButton(
                          tooltip: 'Share Song',
                          icon: const Icon(Icons.share_rounded, color: Colors.white70, size: 20),
                          onPressed: () => Share.share('${song.title} — ${song.singersDisplay}'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
          ),
        );
      },
    );
  }

  void _showSleepTimerSheet(BuildContext context, AppState state) {
    const options = [0, 15, 30, 45, 60, 90];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sleep Timer', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 6),
            ValueListenableBuilder<Duration?>(
              valueListenable: state.audio.sleepRemainingNotifier,
              builder: (_, rem, __) => Text(
                rem == null
                    ? 'Automatically pause playback after a set time.'
                    : 'Pausing in ${formatDuration(rem)}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: options.map((m) {
                return ActionChip(
                  label: Text(m == 0 ? 'Turn Off' : '$m min'),
                  onPressed: () {
                    state.audio.setSleepTimerMinutes(m == 0 ? null : m);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(m == 0 ? 'Sleep timer turned off' : 'Sleep timer set for $m minutes')),
                    );
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showQueueSheet(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ValueListenableBuilder<List<Song>>(
        valueListenable: state.audio.queueNotifier,
        builder: (_, queue, __) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: queue.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('Up Next (${queue.length})', style: Theme.of(ctx).textTheme.titleLarge),
              );
            }
            final song = queue[i - 1];
            final active = state.audio.currentSong.value?.id == song.id;
            return ListTile(
              leading: RaagaArtwork(url: song.artworkUrl, size: 46, radius: 10),
              title: Text(song.title, style: TextStyle(color: active ? RaagaColors.saffron : null)),
              subtitle: Text(song.singersDisplay, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => state.audio.removeFromQueue(i - 1),
              ),
              onTap: () => state.playSong(song, queue: queue),
            );
          },
        ),
      ),
    );
  }
}
