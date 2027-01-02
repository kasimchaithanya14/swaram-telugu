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
  bool _loadingStations = true;
  String _stationTag = 'all';
  String? _activeLiveId;
  List<Map<String, dynamic>> _liveStations = [];
  List<Song> _queue = [];
  String? _activeLabel;

  final _stationTags = const [
    ('all', 'All Live'),
    ('90s', '90s Hits'),
    ('devotional', 'Devotional'),
    ('bhajan', 'Bhakti'),
    ('pop', 'Modern'),
    ('news', 'FM / News'),
  ];

  final _presets = const [
    ('genre', 'Telugu Melody Classics', 'Timeless vocal melodies', Color(0xFF1E1C14)),
    ('singer', 'S. P. Balasubrahmanyam', 'Golden era playback', Color(0xFFF5C518)),
    ('director', 'M. M. Keeravani', 'Cinematic orchestral hits', Color(0xFFF5C518)),
    ('director', 'Devi Sri Prasad', 'High-energy mass beats', Color(0xFF191812)),
    ('genre', 'Annamacharya Devotional', 'Classical devotional', Color(0xFF232016)),
    ('movie', 'Sita Ramam', 'Romantic soundtrack mood', Color(0xFFFFE57F)),
  ];

  @override
  void initState() {
    super.initState();
    _loadLiveStations();
  }

  Future<void> _loadLiveStations() async {
    setState(() => _loadingStations = true);
    try {
      final list = await context.read<AppState>().api.getLiveRadioStations(tag: _stationTag);
      if (mounted) setState(() => _liveStations = list);
    } catch (_) {}
    if (mounted) setState(() => _loadingStations = false);
  }

  Future<void> _playLiveStation(Map<String, dynamic> station) async {
    final state = context.read<AppState>();
    final id = station['id']?.toString() ?? '';
    if (_activeLiveId == id && state.audio.isPlayingNotifier.value) {
      await state.audio.pause();
      setState(() => _activeLiveId = null);
      return;
    }

    final tags = (station['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [];
    final bitrate = (station['bitrate'] as num?)?.toInt() ?? 0;
    final codec = station['codec']?.toString() ?? 'MP3';

    final liveSong = Song(
      id: id,
      dedupKey: id,
      title: station['name']?.toString() ?? 'Telugu Live Radio',
      movieName: 'Live Telugu FM • $codec${bitrate > 0 ? " $bitrate kbps" : ""}',
      singers: [tags.isNotEmpty ? tags.first.toUpperCase() : 'LIVE RADIO'],
      artworkUrl: station['favicon']?.toString(),
      providerId: 'radio_browser',
      providerName: 'Live FM Radio (Audio Only)',
      playbackMode: PlaybackMode.fullStream,
      streamUrl: station['streamUrl']?.toString(),
      bitrateKbps: bitrate > 0 ? bitrate : null,
      officialUrl: station['homepage']?.toString(),
      isDownloadable: false,
      licenseInfo: 'Live 24/7 public radio stream via Radio Browser directory.',
    );

    setState(() => _activeLiveId = id);
    await state.audio.playSong(liveSong, newQueue: [liveSong]);
    if (mounted && state.audio.errorNotifier.value != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(state.audio.errorNotifier.value!)),
      );
      setState(() => _activeLiveId = null);
    }
  }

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
      if (queue.isNotEmpty) {
        await playOrEmbedSong(context, state, queue.first, queue: queue);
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
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: RaagaColors.saffron,
          onRefresh: _loadLiveStations,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 175),
            children: [
              Text('Live Telugu Radio', style: Theme.of(context).textTheme.headlineLarge),
              Text(
                '24/7 audio-only live FM streams • No video • Background & lock-screen ready',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _stationTags.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final (key, label) = _stationTags[i];
                    final selected = _stationTag == key;
                    return ChoiceChip(
                      label: Text(label, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      selectedColor: RaagaColors.lightText,
                      onSelected: (_) {
                        setState(() => _stationTag = key);
                        _loadLiveStations();
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              if (_loadingStations)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_liveStations.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: Theme.of(context).colorScheme.surface,
                    border: Border.all(color: RaagaColors.hairlineLight),
                  ),
                  child: const Text('No live stations matched this filter. Pull down to refresh.'),
                )
              else
                ..._liveStations.map((st) {
                  final id = st['id']?.toString() ?? '';
                  final isActive = _activeLiveId == id;
                  final bitrate = (st['bitrate'] as num?)?.toInt() ?? 0;
                  final codec = st['codec']?.toString() ?? 'MP3';
                  final tags = (st['tags'] as List?)?.join(' • ') ?? '';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: isActive ? const Color(0xFF141411) : Theme.of(context).colorScheme.surface,
                      border: Border.all(
                        color: isActive ? RaagaColors.saffron : RaagaColors.hairlineLight,
                        width: isActive ? 1.6 : 1.0,
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: isActive ? RaagaColors.saffron : const Color(0xFF141411),
                        ),
                        child: Center(
                          child: isActive
                              ? const MiniBarsIndicator(active: true, color: RaagaColors.midnight)
                              : const Icon(Icons.radio_rounded, color: RaagaColors.amberGlow),
                        ),
                      ),
                      title: Text(
                        st['name']?.toString() ?? 'Live Radio',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: isActive ? RaagaColors.amberGlow : null,
                            ),
                      ),
                      subtitle: Text(
                        'LIVE • $codec${bitrate > 0 ? " $bitrate kbps" : ""}${tags.isNotEmpty ? " • $tags" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: isActive ? RaagaColors.ivory.withValues(alpha: 0.8) : null,
                        ),
                      ),
                      trailing: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isActive ? RaagaColors.amberGlow : RaagaColors.saffron,
                        ),
                        child: Icon(
                          isActive ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: RaagaColors.midnight,
                        ),
                      ),
                      onTap: () => _playLiveStation(st),
                    ),
                  );
                }),
              const SizedBox(height: 22),
              Text('Personal Seed Radio', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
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
                    Text(
                      'Create Custom Station',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: RaagaColors.ivory),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        DropdownButton<String>(
                          value: _seedType,
                          dropdownColor: RaagaColors.plumElevated,
                          style: const TextStyle(color: RaagaColors.amberGlow, fontWeight: FontWeight.w600),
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
                            style: const TextStyle(color: RaagaColors.ivory),
                            decoration: const InputDecoration(
                              hintText: 'Seed song, singer, movie...',
                              isDense: true,
                              fillColor: RaagaColors.plumElevated,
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
                          foregroundColor: RaagaColors.midnight,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _loading ? null : () => _startRadio(_seedType, _seedCtrl.text.trim()),
                        icon: const Icon(Icons.graphic_eq_rounded),
                        label: Text(_loading ? 'Tuning Station...' : 'Start Custom Station'),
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
                          color: RaagaColors.lightElevated,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          song.recommendationSource == 'local_metadata' ? 'Local' : 'Provider',
                          style: const TextStyle(fontSize: 9.5, color: RaagaColors.lightText, fontWeight: FontWeight.w600),
                        ),
                      ),
                    )),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
