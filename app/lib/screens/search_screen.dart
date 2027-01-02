import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';
import 'youtube_embed_screen.dart';

class SearchScreen extends StatefulWidget {
  final String? initialQuery;
  const SearchScreen({super.key, this.initialQuery});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _field = 'all';
  bool _fullOnly = false;
  bool _searching = false;
  bool _hasSearched = false;
  List<Song> _results = [];
  List<String> _trending = [];
  List<String> _recent = [];
  Map<String, dynamic> _breakdown = {};
  int _fullCount = 0;
  int _previewCount = 0;
  String? _translitNote;

  final _fields = const [
    ('all', 'All'),
    ('song', 'Song'),
    ('movie', 'Movie'),
    ('singer', 'Singer'),
    ('director', 'Director'),
    ('lyricist', 'Lyricist'),
    ('album', 'Album'),
    ('actor', 'Actor'),
  ];

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _controller.text = widget.initialQuery!;
      _runSearch(widget.initialQuery!);
    }
  }

  Future<void> _loadSuggestions() async {
    try {
      final data = await context.read<AppState>().api.getSearchSuggestions('');
      if (!mounted) return;
      setState(() {
        _trending = (data['trending'] as List? ?? []).map((e) => e.toString()).toList();
        _recent = (data['recent'] as List? ?? []).map((e) => e.toString()).toList();
      });
    } catch (_) {}
  }

  Future<void> _runSearch(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return;
    setState(() {
      _searching = true;
      _hasSearched = true;
    });
    try {
      final state = context.read<AppState>();
      final data = await state.api.search(clean, field: _field, online: !state.isOffline, fullOnly: _fullOnly);
      if (!mounted) return;
      final exp = data['expandedQuery'] as Map<String, dynamic>?;
      setState(() {
        _results = (data['results'] as List? ?? [])
            .map((e) => Song.fromJson(e as Map<String, dynamic>))
            .toList();
        _breakdown = Map<String, dynamic>.from(data['providerBreakdown'] as Map? ?? {});
        _fullCount = (data['fullSongsCount'] as num?)?.toInt() ?? 0;
        _previewCount = (data['previewOnlyCount'] as num?)?.toInt() ?? 0;
        _translitNote = exp != null && exp['isTelugu'] == true
            ? 'Telugu matched as "${exp['latinQuery']}"'
            : null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Search error: $e')));
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Discover & Search')),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.burgundy,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: TextField(
                controller: _controller,
                autofocus: widget.initialQuery == null,
                textInputAction: TextInputAction.search,
                onSubmitted: _runSearch,
                decoration: InputDecoration(
                  hintText: 'Search song, movie, singer, director, album...',
                  prefixIcon: const Icon(Icons.search_rounded, color: RaagaColors.saffron),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_controller.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _controller.clear();
                            setState(() {
                              _hasSearched = false;
                              _results = [];
                              _breakdown = {};
                              _translitNote = null;
                            });
                          },
                        ),
                      IconButton(
                        tooltip: 'Search',
                        icon: const Icon(Icons.arrow_forward_rounded),
                        onPressed: () => _runSearch(_controller.text),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _fields.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return FilterChip(
                      label: const Text('Full Songs Only', style: TextStyle(fontSize: 12)),
                      selected: _fullOnly,
                      selectedColor: RaagaColors.success.withValues(alpha: 0.35),
                      onSelected: (v) {
                        setState(() => _fullOnly = v);
                        if (_controller.text.trim().isNotEmpty) _runSearch(_controller.text);
                      },
                    );
                  }
                  final (key, label) = _fields[i - 1];
                  return ChoiceChip(
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    selected: _field == key,
                    selectedColor: RaagaColors.saffron,
                    onSelected: (_) {
                      setState(() => _field = key);
                      if (_controller.text.trim().isNotEmpty) _runSearch(_controller.text);
                    },
                  );
                },
              ),
            ),
            if (_translitNote != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 2),
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 15, color: RaagaColors.amberGlow),
                    const SizedBox(width: 6),
                    Text(_translitNote!, style: const TextStyle(fontSize: 12, color: RaagaColors.amberGlow)),
                  ],
                ),
              ),
            if (_breakdown.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Full: $_fullCount • 30s Preview: $_previewCount • ${_breakdown.entries.map((e) => '${e.key} (${e.value})').join(' • ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _searching
                  ? const Center(child: CircularProgressIndicator(color: RaagaColors.saffron))
                  : !_hasSearched
                      ? _buildDiscoveryChips()
                      : _results.isEmpty
                          ? Center(
                              child: Text(
                                'No authorized matches found.\nTry another Telugu or English spelling.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 6, 12, 100),
                              itemCount: _results.length,
                              itemBuilder: (_, i) {
                                final song = _results[i];
                                return RaagaTrackTile(
                                  song: song,
                                  isFavorite: state.isFavorite(song.id),
                                  onFavorite: () => state.toggleFavorite(song),
                                  onTap: () async {
                                    if (song.isFullLength) {
                                      await state.playSong(song, queue: _results);
                                    } else if (song.providerId == 'youtube_meta' || song.isPreviewOnly) {
                                      await state.audio.pause();
                                      if (!context.mounted) return;
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => YouTubeEmbedScreen(song: song, queue: _results),
                                        ),
                                      );
                                    } else if (song.officialUrl != null) {
                                      await launchUrl(Uri.parse(song.officialUrl!), mode: LaunchMode.externalApplication);
                                    }
                                  },
                                  onMore: () => showSongOptionsSheet(context, song),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscoveryChips() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (_recent.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recent Searches', style: Theme.of(context).textTheme.titleMedium),
              TextButton(
                onPressed: () async {
                  await context.read<AppState>().api.clearSearchHistory();
                  setState(() => _recent = []);
                },
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _recent
                .map((q) => ActionChip(
                      label: Text(q),
                      onPressed: () {
                        _controller.text = q;
                        _runSearch(q);
                      },
                    ))
                .toList(),
          ),
          const SizedBox(height: 20),
        ],
        Text('Trending Telugu Searches', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _trending
              .map((q) => ActionChip(
                    avatar: const Icon(Icons.trending_up_rounded, size: 15, color: RaagaColors.saffron),
                    label: Text(q),
                    onPressed: () {
                      _controller.text = q;
                      _runSearch(q);
                    },
                  ))
              .toList(),
        ),
      ],
    );
  }
}
