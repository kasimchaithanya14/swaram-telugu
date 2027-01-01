import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';
import 'album_screen.dart';

class ArtistScreen extends StatefulWidget {
  final String artistName;
  const ArtistScreen({super.key, required this.artistName});

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  bool _loading = true;
  Map<String, dynamic>? _artist;
  List<Song> _songs = [];
  List<dynamic> _albums = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppState>().api.getArtist(widget.artistName);
      if (!mounted) return;
      setState(() {
        _artist = data['artist'] as Map<String, dynamic>?;
        _songs = (data['songs'] as List? ?? [])
            .map((e) => Song.fromJson(e as Map<String, dynamic>))
            .toList();
        _albums = data['albums'] as List? ?? [];
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.artistName)),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.burgundy,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: RaagaColors.saffron))
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: RaagaColors.heroBackdrop,
                      border: Border.all(color: RaagaColors.hairlineDark),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RaagaColors.accentGradient),
                          child: Center(
                            child: Text(
                              widget.artistName.characters.first.toUpperCase(),
                              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.artistName, style: Theme.of(context).textTheme.headlineMedium),
                              if (_artist?['nameTelugu'] != null)
                                Text(_artist!['nameTelugu'].toString(), style: RaagaTheme.telugu(size: 13, color: RaagaColors.amberGlow)),
                              if (_artist?['biography'] != null) ...[
                                const SizedBox(height: 6),
                                Text(_artist!['biography'].toString(), style: Theme.of(context).textTheme.bodySmall),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_albums.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('Albums & Soundtracks', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 158,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _albums.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, i) {
                          final al = _albums[i] as Map<String, dynamic>;
                          final title = al['title']?.toString() ?? 'Album';
                          return GestureDetector(
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumScreen(albumTitle: title))),
                            child: SizedBox(
                              width: 122,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RaagaArtwork(url: al['artworkUrl']?.toString(), size: 112, radius: 16),
                                  const SizedBox(height: 6),
                                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text('Popular Songs', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  ..._songs.map((song) => RaagaTrackTile(
                        song: song,
                        isFavorite: state.isFavorite(song.id),
                        onFavorite: () => state.toggleFavorite(song),
                        onTap: () => state.playSong(song, queue: _songs),
                        onMore: () => showSongOptionsSheet(context, song),
                      )),
                ],
              ),
      ),
    );
  }
}
