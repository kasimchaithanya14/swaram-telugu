import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';

class LyricsScreen extends StatefulWidget {
  final Song song;
  const LyricsScreen({super.key, required this.song});

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  LyricsPayload? _payload;
  bool _loading = true;
  bool _showTranslit = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppState>().api.getLyrics(widget.song.id);
      if (mounted) setState(() => _payload = res);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_payload?.lyricsTranslit != null)
            TextButton(
              onPressed: () => setState(() => _showTranslit = !_showTranslit),
              child: Text(_showTranslit ? 'Telugu' : 'Translit'),
            ),
        ],
      ),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.burgundy,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: RaagaColors.saffron))
            : _payload == null || !_payload!.available
                ? Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lyrics_outlined, size: 54, color: RaagaColors.mutedRose),
                          const SizedBox(height: 16),
                          Text('Lyrics Unavailable', style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          Text(
                            _payload?.notice ??
                                'Authorized lyrics are not available for this track. SWARAA never scrapes copyrighted lyrics.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(22),
                    children: [
                      if (_payload!.source != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_outlined, size: 16, color: RaagaColors.success),
                              const SizedBox(width: 6),
                              Text(
                                'Source: ${_payload!.source}'
                                '${_payload!.isSynchronized ? " • Synchronized" : ""}',
                                style: const TextStyle(color: RaagaColors.success, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      if (_payload!.lyricsTelugu != null && !_showTranslit)
                        Text(
                          _payload!.lyricsTelugu!,
                          style: RaagaTheme.telugu(size: 20, weight: FontWeight.w500, height: 1.9),
                        )
                      else if (_payload!.lyricsTelugu != null && _payload!.lyricsTranslit == null)
                        Text(
                          _payload!.lyricsTelugu!,
                          style: RaagaTheme.telugu(size: 20, weight: FontWeight.w500, height: 1.9),
                        )
                      else
                        Text(
                          (_showTranslit ? _payload!.lyricsTranslit : _payload!.lyricsText) ??
                              _payload!.lyricsText ??
                              _payload!.lyricsSyncedLrc ??
                              '',
                          style: const TextStyle(fontSize: 19, height: 1.85, color: RaagaColors.ivory),
                        ),
                    ],
                  ),
      ),
    );
  }
}
