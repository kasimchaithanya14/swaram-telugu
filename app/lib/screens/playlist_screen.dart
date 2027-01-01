import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';

class PlaylistScreen extends StatefulWidget {
  final String playlistId;
  final String title;
  final bool isAuto;

  const PlaylistScreen({super.key, required this.playlistId, required this.title, this.isAuto = false});

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  late String _title = widget.title;
  String? _description;
  List<Song> _songs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await context.read<AppState>().api.getPlaylistDetail(widget.playlistId);
      if (!mounted) return;
      setState(() {
        _title = data['name']?.toString() ?? widget.title;
        _description = data['description']?.toString();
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
      appBar: AppBar(
        title: Text(_title),
        actions: [
          if (!widget.isAuto)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'rename') _rename();
                if (v == 'delete') {
                  final nav = Navigator.of(context);
                  await state.api.deletePlaylist(widget.playlistId);
                  await state.loadLibrary();
                  if (mounted) nav.pop();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename Playlist')),
                PopupMenuItem(value: 'delete', child: Text('Delete Playlist')),
              ],
            ),
        ],
      ),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.violetSoft,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: RaagaColors.saffron))
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: RaagaColors.heroBackdrop,
                            border: Border.all(color: RaagaColors.hairlineDark),
                          ),
                          child: const Icon(Icons.queue_music_rounded, color: RaagaColors.amberGlow, size: 36),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_title, style: Theme.of(context).textTheme.titleLarge),
                              if (_description != null && _description!.isNotEmpty)
                                Text(_description!, style: Theme.of(context).textTheme.bodySmall),
                              Text('${_songs.length} tracks', style: const TextStyle(color: RaagaColors.amberGlow, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_songs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                      child: Row(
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
                    ),
                  Expanded(
                    child: _songs.isEmpty
                        ? const Center(child: Text('No tracks in this playlist yet.'))
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                            itemCount: _songs.length,
                            onReorder: widget.isAuto
                                ? (_, __) {}
                                : (oldIdx, newIdx) async {
                                    if (newIdx > oldIdx) newIdx--;
                                    setState(() {
                                      final item = _songs.removeAt(oldIdx);
                                      _songs.insert(newIdx, item);
                                    });
                                    await state.api.reorderPlaylist(
                                      widget.playlistId,
                                      _songs.map((s) => s.id).toList(),
                                    );
                                  },
                            itemBuilder: (_, i) {
                              final song = _songs[i];
                              return ListTile(
                                key: ValueKey(song.id),
                                leading: RaagaArtwork(url: song.artworkUrl, size: 48, radius: 12),
                                title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(song.subtitleDisplay, maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!widget.isAuto)
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline_rounded, size: 19),
                                        onPressed: () async {
                                          await state.api.removeSongFromPlaylist(widget.playlistId, song.id);
                                          _load();
                                        },
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.more_vert_rounded, size: 19),
                                      onPressed: () => showSongOptionsSheet(context, song),
                                    ),
                                  ],
                                ),
                                onTap: () => playOrEmbedSong(context, state, song, queue: _songs),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _rename() async {
    final ctrl = TextEditingController(text: _title);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Playlist'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              final appState = context.read<AppState>();
              Navigator.pop(ctx);
              await appState.api.renamePlaylist(widget.playlistId, ctrl.text.trim());
              await appState.loadLibrary();
              _load();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
