import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/youtube_frame.dart';

/// Cinematic in-app Official YouTube Embedded Player for full-length Telugu movie songs.
/// Supports full queue navigation (Prev / Next / Shuffle / Up Next) while remaining 100%
/// compliant with YouTube's official IFrame Embed Terms (zero audio extraction).
class YouTubeEmbedScreen extends StatefulWidget {
  final Song song;
  final String? initialVideoId;
  final List<Song>? queue;

  const YouTubeEmbedScreen({
    super.key,
    required this.song,
    this.initialVideoId,
    this.queue,
  });

  @override
  State<YouTubeEmbedScreen> createState() => _YouTubeEmbedScreenState();
}

class _YouTubeEmbedScreenState extends State<YouTubeEmbedScreen> {
  late List<Song> _queue;
  late int _currentIndex;
  String? _videoId;
  String? _title;
  String? _channel;
  String? _officialUrl;
  String? _error;
  bool _loading = false;

  Song get _activeSong => _queue[_currentIndex];

  @override
  void initState() {
    super.initState();
    _queue = (widget.queue != null && widget.queue!.isNotEmpty)
        ? List<Song>.from(widget.queue!)
        : [widget.song];
    _currentIndex = _queue.indexWhere((s) => s.id == widget.song.id);
    if (_currentIndex < 0) {
      _queue.insert(0, widget.song);
      _currentIndex = 0;
    }
    _loadCurrent(presetId: widget.initialVideoId);
  }

  String? _extractYouTubeId(Song s) {
    if (s.providerId == 'youtube_meta' && s.id.startsWith('yt_')) {
      return s.id.substring(3);
    }
    final url = s.officialUrl;
    if (url != null && url.contains('youtube.com/watch')) {
      return Uri.tryParse(url)?.queryParameters['v'];
    }
    return null;
  }

  void _loadCurrent({String? presetId}) {
    final s = _activeSong;
    _title = s.title;
    _channel = s.singersDisplay;
    _officialUrl = s.officialUrl;
    _error = null;

    final preset = presetId ?? _extractYouTubeId(s);
    if (preset != null && preset.isNotEmpty) {
      setState(() {
        _videoId = preset;
        _officialUrl = 'https://www.youtube.com/watch?v=$preset';
        _loading = false;
      });
    } else {
      setState(() => _videoId = null);
      _resolveFromBackend(s);
    }
  }

  Future<void> _resolveFromBackend(Song s) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AppState>().api;
      final q = [
        s.title,
        if (s.movieName != null && s.movieName!.isNotEmpty) s.movieName!,
        if (s.singers.isNotEmpty) s.singers.first,
      ].join(' ');
      final res = await api.resolveYouTubeEmbed(q);
      if (!mounted) return;
      setState(() {
        _videoId = res['videoId']?.toString();
        _title = res['title']?.toString() ?? s.title;
        _channel = res['channel']?.toString() ?? s.singersDisplay;
        _officialUrl = res['officialUrl']?.toString();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _skip(int delta) {
    if (_queue.length <= 1) return;
    setState(() => _currentIndex = (_currentIndex + delta + _queue.length) % _queue.length);
    _loadCurrent();
  }

  void _shuffleNext() {
    if (_queue.length <= 1) return;
    final next = (_currentIndex + 1 + DateTime.now().millisecond % (_queue.length - 1)) % _queue.length;
    setState(() => _currentIndex = next);
    _loadCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final song = _activeSong;
    return Scaffold(
      appBar: AppBar(
        title: Text('${state.appName} • Full Song'),
        actions: [
          IconButton(
            tooltip: 'Share Track',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => Share.share(
              '${_title ?? song.title} — ${_channel ?? song.singersDisplay}'
              '${_officialUrl != null ? "\n$_officialUrl" : ""}',
            ),
          ),
          if (_officialUrl != null && _officialUrl!.isNotEmpty)
            IconButton(
              tooltip: 'Open on YouTube',
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => launchUrl(Uri.parse(_officialUrl!), mode: LaunchMode.externalApplication),
            ),
        ],
      ),
      body: AmbientGlowBackdrop(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Official player card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: const Color(0xFF141411),
                    border: Border.all(color: RaagaColors.amberGlow.withValues(alpha: 0.35)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: RaagaColors.saffron,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'FULL SONG • OFFICIAL EMBED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: RaagaColors.midnight,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          Text(
                            '${_currentIndex + 1} / ${_queue.length}',
                            style: const TextStyle(fontSize: 11.5, color: RaagaColors.amberGlow, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _loading
                            ? Container(
                                decoration: BoxDecoration(
                                  color: Colors.black,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Center(child: CircularProgressIndicator(color: RaagaColors.amberGlow)),
                              )
                            : _videoId != null
                                ? KeyedSubtree(
                                    key: ValueKey(_videoId),
                                    child: buildOfficialYouTubeFrame(
                                      videoId: _videoId!,
                                      title: _title ?? song.title,
                                      artist: _channel ?? song.singersDisplay,
                                      apiBaseUrl: state.api.baseUrl,
                                    ),
                                  )
                                : Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: RaagaColors.plumSurface,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.music_off_rounded, color: RaagaColors.amberGlow, size: 36),
                                        const SizedBox(height: 10),
                                        Text(
                                          _error ?? 'Could not auto-load this track.',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(color: RaagaColors.ivory, fontSize: 13),
                                        ),
                                        const SizedBox(height: 12),
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: RaagaColors.saffron,
                                            foregroundColor: RaagaColors.midnight,
                                          ),
                                          onPressed: () {
                                            final q = Uri.encodeQueryComponent(
                                              '${song.title} ${song.movieName ?? ""} telugu full song',
                                            );
                                            launchUrl(
                                              Uri.parse('https://www.youtube.com/results?search_query=$q'),
                                              mode: LaunchMode.externalApplication,
                                            );
                                          },
                                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                                          label: const Text('Open on YouTube'),
                                        ),
                                      ],
                                    ),
                                  ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _title ?? song.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: RaagaColors.ivory),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _channel ?? song.singersDisplay,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: RaagaColors.amberGlow, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      // Continuous queue controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: 'Shuffle Next',
                            icon: const Icon(Icons.shuffle_rounded, color: RaagaColors.ivory),
                            onPressed: _queue.length > 1 ? _shuffleNext : null,
                          ),
                          IconButton(
                            tooltip: 'Previous Track',
                            icon: const Icon(Icons.skip_previous_rounded, size: 34, color: RaagaColors.amberGlow),
                            onPressed: _queue.length > 1 ? () => _skip(-1) : null,
                          ),
                          IconButton(
                            tooltip: state.isFavorite(song.id) ? 'Unlike' : 'Like',
                            icon: Icon(
                              state.isFavorite(song.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: 28,
                              color: RaagaColors.saffron,
                            ),
                            onPressed: () => state.toggleFavorite(song),
                          ),
                          IconButton(
                            tooltip: 'Next Track',
                            icon: const Icon(Icons.skip_next_rounded, size: 34, color: RaagaColors.amberGlow),
                            onPressed: _queue.length > 1 ? () => _skip(1) : null,
                          ),
                          IconButton(
                            tooltip: 'Open Official YouTube',
                            icon: const Icon(Icons.open_in_new_rounded, color: RaagaColors.ivory),
                            onPressed: _officialUrl != null
                                ? () => launchUrl(Uri.parse(_officialUrl!), mode: LaunchMode.externalApplication)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_queue.length > 1) ...[
                  const SizedBox(height: 20),
                  Text('Up Next (${_queue.length})', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 10),
                  ...List.generate(_queue.length, (i) {
                    final item = _queue[i];
                    final active = i == _currentIndex;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: active ? const Color(0xFF141411) : Theme.of(context).colorScheme.surface,
                        border: Border.all(
                          color: active ? RaagaColors.saffron : RaagaColors.hairlineLight,
                          width: active ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: RaagaArtwork(url: item.artworkUrl, size: 46, radius: 10),
                        title: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: active ? RaagaColors.amberGlow : RaagaColors.lightText,
                          ),
                        ),
                        subtitle: Text(
                          item.singersDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: active ? RaagaColors.ivory.withValues(alpha: 0.78) : RaagaColors.lightMuted,
                          ),
                        ),
                        trailing: active
                            ? const MiniBarsIndicator(active: true, color: RaagaColors.amberGlow)
                            : const Icon(Icons.play_arrow_rounded, color: RaagaColors.lightText),
                        onTap: () {
                          setState(() => _currentIndex = i);
                          _loadCurrent();
                        },
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 14),
                Text(
                  'Played via YouTube\'s official embedded player. Audio is never extracted or downloaded.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
