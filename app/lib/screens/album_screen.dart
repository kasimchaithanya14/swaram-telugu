import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';

class AlbumScreen extends StatefulWidget {
  final String albumTitle;
  const AlbumScreen({super.key, required this.albumTitle});

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  bool _loading = true;
  Map<String, dynamic>? _album;
  List<Song> _songs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppState>().api.getAlbum(widget.albumTitle);
      if (!mounted) return;
      setState(() {
        _album = data['album'] as Map<String, dynamic>?;
        _songs = (data['songs'] as List? ?? [])
            .map((e) => Song.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.albumTitle)),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.burgundy,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: RaagaColors.saffron))
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
                children: [
                  Center(
                    child: RaagaArtwork(
                      url: _album?['artworkUrl']?.toString(),
                      size: 200,
                      radius: 26,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _album?['title']?.toString() ?? widget.albumTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (_album?['releaseYear'] != null) _album!['releaseYear'].toString(),
                      if (_album?['musicDirector'] != null) _album!['musicDirector'].toString(),
                      '${_songs.length} tracks',
                    ].join(' • '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RaagaColors.amberGlow, fontSize: 12.5),
                  ),
                  const SizedBox(height: 16),
                  if (_songs.isNotEmpty)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: RaagaColors.saffron, foregroundColor: Colors.white),
                            onPressed: () => state.playSong(_songs.first, queue: _songs),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play All'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final s = List<Song>.from(_songs)..shuffle();
                              state.playSong(s.first, queue: s);
                            },
                            icon: const Icon(Icons.shuffle_rounded),
                            label: const Text('Shuffle'),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 18),
                  ..._songs.map((song) => RaagaTrackTile(
                        song: song,
                        isFavorite: state.isFavorite(song.id),
                        onFavorite: () => state.toggleFavorite(song),
                        onTap: () => playOrEmbedSong(context, state, song, queue: _songs),
                        onMore: () => showSongOptionsSheet(context, song),
                      )),
                ],
              ),
      ),
    );
  }
}
