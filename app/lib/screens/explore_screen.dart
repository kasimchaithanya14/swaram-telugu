import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';
import 'search_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  String _selectedType = 'all';
  String _selectedSort = 'popular';
  bool _loading = true;
  List<dynamic> _categories = [];
  List<Song> _songs = [];

  final _types = const [
    ('all', 'All'),
    ('mood', 'Moods'),
    ('decade', 'Decades'),
    ('genre', 'Genres'),
    ('section', 'Collections'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await context.read<AppState>().api.getExplore(type: _selectedType, sort: _selectedSort);
      if (!mounted) return;
      setState(() {
        _categories = data['categories'] as List? ?? [];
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
    return AmbientGlowBackdrop(
      topAccent: RaagaColors.violetSoft,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 170),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Explore', style: Theme.of(context).textTheme.headlineLarge),
                        Text('Moods, Decades & Curated Collections', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: RaagaColors.amberGlow)),
                      ],
                    ),
                  ),
                  DropdownButton<String>(
                    value: _selectedSort,
                    underline: const SizedBox.shrink(),
                    dropdownColor: RaagaColors.plumElevated,
                    items: const [
                      DropdownMenuItem(value: 'popular', child: Text('Popular')),
                      DropdownMenuItem(value: 'newest', child: Text('Newest')),
                      DropdownMenuItem(value: 'title', child: Text('A–Z')),
                      DropdownMenuItem(value: 'downloadable', child: Text('Offline Ready')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _selectedSort = v);
                      _load();
                    },
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                scrollDirection: Axis.horizontal,
                itemCount: _types.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final (key, label) = _types[i];
                  final active = _selectedType == key;
                  return ChoiceChip(
                    label: Text(label),
                    selected: active,
                    selectedColor: RaagaColors.saffron,
                    onSelected: (_) {
                      setState(() => _selectedType = key);
                      _load();
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _categories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.72,
                ),
                itemBuilder: (_, i) {
                  final cat = _categories[i] as Map<String, dynamic>;
                  final isEven = i.isEven;
                  return GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SearchScreen(initialQuery: cat['searchQuery']?.toString() ?? cat['title']?.toString()),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: isEven
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF1F1D15), Color(0xFF10100C)],
                              )
                            : const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFFFEE99), Color(0xFFF5C518)],
                              ),
                        border: Border.all(
                          color: isEven
                              ? RaagaColors.amberGlow.withValues(alpha: 0.35)
                              : RaagaColors.lightText.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            cat['title']?.toString() ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isEven ? RaagaColors.ivory : RaagaColors.midnight,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            (cat['categoryType']?.toString() ?? 'collection').toUpperCase(),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 9.5,
                              letterSpacing: 1.0,
                              color: isEven ? RaagaColors.amberGlow : RaagaColors.lightMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SectionHeader(title: 'Catalog Tracks'),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: RaagaColors.saffron)),
              )
            else if (_songs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                child: Text(
                  'No cached tracks yet. Pull to refresh on Discover or search online to populate your catalog.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ..._songs.map(
                (song) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: RaagaTrackTile(
                    song: song,
                    isFavorite: state.isFavorite(song.id),
                    onFavorite: () => state.toggleFavorite(song),
                    onTap: () => playOrEmbedSong(context, state, song, queue: _songs),
                    onMore: () => showSongOptionsSheet(context, song),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
