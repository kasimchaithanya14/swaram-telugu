import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/youtube_frame.dart';

/// Cinematic in-app Official YouTube Embedded Player for full-length Telugu movie songs.
/// Uses YouTube's official IFrame embed — zero audio extraction, 100% free (no Premium required).
class YouTubeEmbedScreen extends StatefulWidget {
  final Song song;
  final String? initialVideoId;

  const YouTubeEmbedScreen({
    super.key,
    required this.song,
    this.initialVideoId,
  });

  @override
  State<YouTubeEmbedScreen> createState() => _YouTubeEmbedScreenState();
}

class _YouTubeEmbedScreenState extends State<YouTubeEmbedScreen> {
  String? _videoId;
  String? _title;
  String? _channel;
  String? _officialUrl;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _title = widget.song.title;
    _channel = widget.song.singersDisplay;
    _officialUrl = widget.song.officialUrl;

    final preset = widget.initialVideoId ?? _extractYouTubeId(widget.song);
    if (preset != null && preset.isNotEmpty) {
      _videoId = preset;
      _officialUrl = 'https://www.youtube.com/watch?v=$preset';
    } else {
      _resolveFromBackend();
    }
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

  Future<void> _resolveFromBackend() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AppState>().api;
      final q = [
        widget.song.title,
        if (widget.song.movieName != null && widget.song.movieName!.isNotEmpty) widget.song.movieName!,
        if (widget.song.singers.isNotEmpty) widget.song.singers.first,
      ].join(' ');
      final res = await api.resolveYouTubeEmbed(q);
      if (!mounted) return;
      setState(() {
        _videoId = res['videoId']?.toString();
        _title = res['title']?.toString() ?? widget.song.title;
        _channel = res['channel']?.toString() ?? widget.song.singersDisplay;
        _officialUrl = res['officialUrl']?.toString();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text('${state.appName} • Full Song'),
        actions: [
          if (_officialUrl != null && _officialUrl!.isNotEmpty)
            IconButton(
              tooltip: 'Open on YouTube',
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => launchUrl(Uri.parse(_officialUrl!), mode: LaunchMode.externalApplication),
            ),
        ],
      ),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.burgundy,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: RaagaColors.success.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: RaagaColors.success.withValues(alpha: 0.45)),
                    ),
                    child: const Text(
                      'Official YouTube Embed • Full Song',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RaagaColors.success),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _loading
                    ? Container(
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Center(child: CircularProgressIndicator(color: RaagaColors.saffron)),
                      )
                    : _videoId != null
                        ? buildOfficialYouTubeFrame(
                            videoId: _videoId!,
                            title: _title ?? widget.song.title,
                            artist: _channel ?? widget.song.singersDisplay,
                            apiBaseUrl: state.api.baseUrl,
                          )
                        : Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: RaagaColors.plumSurface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: RaagaColors.hairlineDark),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.key_rounded, color: RaagaColors.warning, size: 38),
                                const SizedBox(height: 10),
                                Text(
                                  _error ?? 'Add YOUTUBE_API_KEY in backend/.env to auto-embed full Telugu movie songs.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF0000),
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () {
                                    final q = Uri.encodeQueryComponent(
                                      '${widget.song.title} ${widget.song.movieName ?? ""} telugu full song',
                                    );
                                    launchUrl(
                                      Uri.parse('https://www.youtube.com/results?search_query=$q'),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('Search Full Song on YouTube'),
                                ),
                              ],
                            ),
                          ),
              ),
              const SizedBox(height: 18),
              Text(_title ?? widget.song.title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(_channel ?? widget.song.singersDisplay, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => state.toggleFavorite(widget.song),
                    icon: Icon(
                      state.isFavorite(widget.song.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: RaagaColors.saffron,
                    ),
                    label: Text(state.isFavorite(widget.song.id) ? 'Liked' : 'Like'),
                  ),
                  if (_officialUrl != null && _officialUrl!.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(_officialUrl!), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Open on YouTube'),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                'Played via YouTube\'s official embedded player. Audio is never extracted or downloaded.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
