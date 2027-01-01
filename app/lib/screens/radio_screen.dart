import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';

class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  final TextEditingController _seedCtrl = TextEditingController(text: 'S. P. Balasubrahmanyam');
  String _seedType = 'singer';
  bool _loading = false;
  List<Song> _queue = [];
  String? _activeLabel;

  final _presets = const [
    ('genre', 'Telugu Melody Classics', 'Timeless vocal melodies', Color(0xFF1E1C14)),
    ('singer', 'S. P. Balasubrahmanyam', 'Golden era playback', Color(0xFFF5C518)),
    ('director', 'M. M. Keeravani', 'Cinematic orchestral hits', Color(0xFFF5C518)),
    ('director', 'Devi Sri Prasad', 'High-energy mass beats', Color(0xFF191812)),
    ('genre', 'Annamacharya Devotional', 'Classical devotional', Color(0xFF232016)),
    ('movie', 'Sita Ramam', 'Romantic soundtrack mood', Color(0xFFFFE57F)),
  ];

  Future<void> _startRadio(String type, String value) async {
    setState(() {
      _loading = true;
      _seedType = type;
      _activeLabel = value;
    });
    try {
      final state = context.read<AppState>();
      final queue = await state.api.startRadio(type, value);
      if (!mounted) return;
      setState(() => _queue = queue);
      final firstPlayable = queue.where((s) => s.canPlayInApp).toList();
      if (firstPlayable.isNotEmpty) {
        await state.playSong(firstPlayable.first, queue: firstPlayable);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Radio error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return AmbientGlowBackdrop(
      topAccent: RaagaColors.burgundy,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 170),
          children: [
            Text('Personal Radio', style: Theme.of(context).textTheme.headlineLarge),
            Text('Continuous Telugu music tailored to your seed', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: RaagaColors.amberGlow)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: RaagaColors.heroBackdrop,
                border: Border.all(color: RaagaColors.hairlineDark),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Create Custom Station', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      DropdownButton<String>(
                        value: _seedType,
                        dropdownColor: RaagaColors.plumElevated,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: 'song', child: Text('Song')),
                          DropdownMenuItem(value: 'singer', child: Text('Singer')),
                          DropdownMenuItem(value: 'director', child: Text('Director')),
                          DropdownMenuItem(value: 'movie', child: Text('Movie')),
                          DropdownMenuItem(value: 'genre', child: Text('Genre')),
                          DropdownMenuItem(value: 'playlist', child: Text('Playlist')),
                        ],
                        onChanged: (v) => setState(() => _seedType = v ?? 'genre'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _seedCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Seed song, singer, movie...',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RaagaColors.saffron,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _loading ? null : () => _startRadio(_seedType, _seedCtrl.text.trim()),
                      icon: const Icon(Icons.radio_rounded),
                      label: Text(_loading ? 'Tuning Station...' : 'Start Continuous Radio'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('Curated Stations', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _presets.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.55,
              ),
              itemBuilder: (_, i) {
                final (type, title, te, color) = _presets[i];
                final isYellow = color.computeLuminance() > 0.4;
                return GestureDetector(
                  onTap: () => _startRadio(type, title),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: color,
                      border: Border.all(
                        color: isYellow
                            ? RaagaColors.lightText.withValues(alpha: 0.14)
                            : RaagaColors.amberGlow.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          color: isYellow ? RaagaColors.midnight : RaagaColors.amberGlow,
                          size: 22,
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isYellow ? RaagaColors.midnight : RaagaColors.ivory,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              te,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: isYellow ? RaagaColors.lightMuted : RaagaColors.amberGlow,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (_queue.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text('Active Station: ${_activeLabel ?? ""}', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Each track shows whether it came from local metadata or authorized provider search.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              ..._queue.map((song) => RaagaTrackTile(
                    song: song,
                    isFavorite: state.isFavorite(song.id),
                    onFavorite: () => state.toggleFavorite(song),
                    onTap: () => playOrEmbedSong(context, state, song, queue: _queue),
                    onMore: () => showSongOptionsSheet(context, song),
                    trailingExtra: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        song.recommendationSource == 'local_metadata' ? 'Local' : 'Provider',
                        style: const TextStyle(fontSize: 9.5, color: RaagaColors.mutedRose),
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }
}
