import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';

/// Classic physical-style FM Radio Tuner backed by real 24/7 live Telugu FM audio streams.
/// Features a big frequency display (MHz), interactive tuner dial slider, Prev/Next tune buttons,
/// 6 programmable memory presets, volume & mute, ON AIR indicator, and full station list.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> with SingleTickerProviderStateMixin {
  static const String _presetsKey = 'swaraa_radio_presets_v1';
  // Classic FM band frequencies assigned to live stations
  static const List<String> _fmFrequencies = [
    '91.1', '92.7', '93.5', '94.3', '95.0', '96.2', '97.4', '98.3',
    '99.1', '100.1', '101.3', '101.9', '102.8', '103.6', '104.8', '106.4',
    '107.1', '107.9',
  ];

  bool _loading = true;
  bool _isMuted = false;
  double _lastVolume = 0.9;
  int _tunedIndex = 0;
  bool _radioOn = false;
  List<Map<String, dynamic>> _stations = [];
  List<String?> _presetIds = List<String?>.filled(6, null);

  late final AnimationController _blinkCtrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _loadStationsAndPresets();
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStationsAndPresets() async {
    setState(() => _loading = true);
    final api = context.read<AppState>().api;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawPresets = prefs.getString(_presetsKey);
      if (rawPresets != null) {
        final decoded = (jsonDecode(rawPresets) as List).map((e) => e?.toString()).toList();
        if (decoded.length == 6) _presetIds = decoded;
      }

      final list = await api.getLiveRadioStations();
      if (!mounted) return;
      setState(() {
        _stations = list;
        // Default first 6 preset slots to top 6 stations if unassigned
        for (var i = 0; i < 6 && i < list.length; i++) {
          _presetIds[i] ??= list[i]['id']?.toString();
        }
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  String _freqFor(int index) =>
      index >= 0 && index < _fmFrequencies.length ? _fmFrequencies[index] : (88.1 + (index % 19) * 1.0).toStringAsFixed(1);

  Map<String, dynamic>? get _currentStation =>
      _stations.isEmpty ? null : _stations[_tunedIndex.clamp(0, _stations.length - 1)];

  Future<void> _tuneTo(int index, {bool autoPlay = true}) async {
    if (_stations.isEmpty) return;
    final wrapped = (index + _stations.length) % _stations.length;
    setState(() => _tunedIndex = wrapped);
    if (autoPlay || _radioOn) {
      await _playCurrentStation();
    }
  }

  Future<void> _playCurrentStation() async {
    final station = _currentStation;
    if (station == null) return;
    final state = context.read<AppState>();
    final id = station['id']?.toString() ?? '';
    final bitrate = (station['bitrate'] as num?)?.toInt() ?? 0;
    final codec = station['codec']?.toString() ?? 'MP3';
    final freq = _freqFor(_tunedIndex);

    final liveSong = Song(
      id: id,
      dedupKey: id,
      title: '${station['name']} ($freq FM)',
      movieName: 'Live Telugu Radio • $codec${bitrate > 0 ? " $bitrate kbps" : ""}',
      singers: ['ON AIR • LIVE'],
      artworkUrl: station['favicon']?.toString(),
      providerId: 'radio_browser',
      providerName: 'Live Telugu FM',
      playbackMode: PlaybackMode.fullStream,
      streamUrl: station['streamUrl']?.toString(),
      bitrateKbps: bitrate > 0 ? bitrate : null,
      officialUrl: station['homepage']?.toString(),
      isDownloadable: false,
      licenseInfo: 'Live 24/7 public radio stream via Radio Browser directory.',
    );

    setState(() => _radioOn = true);
    await state.audio.playSong(liveSong, newQueue: [liveSong]);
    if (mounted && state.audio.errorNotifier.value != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Station busy — try tuning Next/Prev. (${state.audio.errorNotifier.value})')),
      );
      setState(() => _radioOn = false);
    }
  }

  Future<void> _togglePower() async {
    final state = context.read<AppState>();
    if (_radioOn && state.audio.isPlayingNotifier.value) {
      await state.audio.pause();
      setState(() => _radioOn = false);
    } else {
      await _playCurrentStation();
    }
  }

  Future<void> _savePreset(int slot) async {
    final station = _currentStation;
    if (station == null) return;
    setState(() => _presetIds[slot] = station['id']?.toString());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_presetsKey, jsonEncode(_presetIds));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved ${station['name']} to Preset ${slot + 1}')),
    );
  }

  void _openPreset(int slot) {
    final targetId = _presetIds[slot];
    if (targetId == null) return;
    final idx = _stations.indexWhere((s) => s['id']?.toString() == targetId);
    if (idx >= 0) _tuneTo(idx, autoPlay: true);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final st = _currentStation;
    final freq = _freqFor(_tunedIndex);
    final bitrate = (st?['bitrate'] as num?)?.toInt() ?? 0;
    final codec = st?['codec']?.toString() ?? 'MP3';

    return AmbientGlowBackdrop(
      child: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                color: RaagaColors.saffron,
                onRefresh: _loadStationsAndPresets,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 175),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('FM Radio', style: Theme.of(context).textTheme.headlineLarge),
                            Text(
                              'Live audio-only tuner • No video',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            ValueListenableBuilder<Duration?>(
                              valueListenable: state.audio.sleepRemainingNotifier,
                              builder: (_, rem, __) => IconButton(
                                tooltip: rem == null ? 'Sleep Timer' : 'Sleep in ${formatDuration(rem)}',
                                icon: Icon(
                                  Icons.bedtime_rounded,
                                  color: rem != null ? RaagaColors.saffron : RaagaColors.lightText,
                                ),
                                onPressed: () {
                                  const next = [15, 30, 60];
                                  final curr = rem?.inMinutes ?? 0;
                                  final pick = next.firstWhere((m) => m > curr, orElse: () => 0);
                                  state.audio.setSleepTimerMinutes(pick == 0 ? null : pick);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(pick == 0 ? 'Radio sleep timer off' : 'Radio will stop in $pick min'),
                                    ),
                                  );
                                },
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh Stations',
                              icon: const Icon(Icons.refresh_rounded),
                              onPressed: _loadStationsAndPresets,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // === CLASSIC PHYSICAL RADIO TUNER CHASSIS ===
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: RaagaColors.heroBackdrop,
                        border: Border.all(color: RaagaColors.amberGlow.withValues(alpha: 0.4), width: 1.4),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.32),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Top status bar: ON AIR / STEREO / SIGNAL / BITRATE
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              FadeTransition(
                                opacity: _radioOn ? _blinkCtrl : const AlwaysStoppedAnimation(0.45),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _radioOn
                                        ? RaagaColors.saffron
                                        : Colors.white.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _radioOn ? '● ON AIR' : 'STANDBY',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.0,
                                      color: _radioOn ? RaagaColors.midnight : RaagaColors.mutedRose,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                'STEREO • $codec${bitrate > 0 ? " $bitrate kbps" : ""}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: RaagaColors.amberGlow,
                                ),
                              ),
                              Row(
                                children: List.generate(
                                  4,
                                  (b) => Container(
                                    width: 3.5,
                                    height: 6.0 + b * 3.0,
                                    margin: const EdgeInsets.only(left: 2),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(2),
                                      color: _radioOn ? RaagaColors.amberGlow : Colors.white24,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          // Digital Frequency Display Screen
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A0A07),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: RaagaColors.amberGlow.withValues(alpha: 0.25)),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      freq,
                                      style: const TextStyle(
                                        fontSize: 54,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2.0,
                                        color: RaagaColors.amberGlow,
                                        height: 1.0,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'MHz',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: RaagaColors.mutedRose,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  st?['name']?.toString() ?? 'No stations available',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: RaagaColors.ivory,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Classic Horizontal Tuner Ruler + Needle
                          _buildTunerDial(),
                          // Interactive Slider to scrub stations like a real tuning knob
                          if (_stations.length > 1)
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                activeTrackColor: RaagaColors.amberGlow,
                                inactiveTrackColor: Colors.white24,
                                thumbColor: RaagaColors.saffron,
                                trackHeight: 5,
                              ),
                              child: Slider(
                                value: _tunedIndex.toDouble().clamp(0, (_stations.length - 1).toDouble()),
                                min: 0,
                                max: (_stations.length - 1).toDouble(),
                                divisions: _stations.length - 1,
                                onChanged: (v) => setState(() => _tunedIndex = v.round()),
                                onChangeEnd: (v) => _tuneTo(v.round(), autoPlay: _radioOn),
                              ),
                            ),
                          const SizedBox(height: 6),
                          // Tactile Radio Controls: Prev Tune | BIG POWER/PLAY | Next Tune
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _dialButton(
                                icon: Icons.skip_previous_rounded,
                                label: 'PREV',
                                onTap: () => _tuneTo(_tunedIndex - 1),
                              ),
                              GestureDetector(
                                onTap: _togglePower,
                                child: Container(
                                  width: 78,
                                  height: 78,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RaagaColors.accentGradient,
                                    boxShadow: [
                                      BoxShadow(
                                        color: RaagaColors.amberGlow.withValues(alpha: _radioOn ? 0.55 : 0.25),
                                        blurRadius: _radioOn ? 26 : 12,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _radioOn ? Icons.stop_rounded : Icons.play_arrow_rounded,
                                    size: 42,
                                    color: RaagaColors.midnight,
                                  ),
                                ),
                              ),
                              _dialButton(
                                icon: Icons.skip_next_rounded,
                                label: 'NEXT',
                                onTap: () => _tuneTo(_tunedIndex + 1),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Volume + Mute row
                          ValueListenableBuilder<double>(
                            valueListenable: state.audio.volumeNotifier,
                            builder: (_, vol, __) => Row(
                              children: [
                                IconButton(
                                  icon: Icon(
                                    _isMuted || vol == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                                    color: RaagaColors.amberGlow,
                                  ),
                                  onPressed: () {
                                    if (_isMuted) {
                                      setState(() => _isMuted = false);
                                      state.audio.setVolume(_lastVolume > 0 ? _lastVolume : 0.85);
                                    } else {
                                      _lastVolume = vol;
                                      setState(() => _isMuted = true);
                                      state.audio.setVolume(0);
                                    }
                                  },
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      activeTrackColor: RaagaColors.amberGlow,
                                      inactiveTrackColor: Colors.white24,
                                      thumbColor: RaagaColors.saffron,
                                    ),
                                    child: Slider(
                                      value: vol,
                                      min: 0,
                                      max: 1,
                                      onChanged: (v) {
                                        setState(() => _isMuted = v == 0);
                                        state.audio.setVolume(v);
                                      },
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(vol * 100).round()}%',
                                  style: const TextStyle(fontSize: 11, color: RaagaColors.mutedRose, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // === 6 PROGRAMMABLE FM PRESET MEMORY BUTTONS ===
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Memory Presets (1–6)', style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          'Hold to save',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 6,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.75,
                      ),
                      itemBuilder: (_, i) {
                        final id = _presetIds[i];
                        final sIdx = _stations.indexWhere((s) => s['id']?.toString() == id);
                        final active = sIdx >= 0 && sIdx == _tunedIndex && _radioOn;
                        final label = sIdx >= 0 ? _freqFor(sIdx) : '--.-';
                        final name = sIdx >= 0 ? _stations[sIdx]['name']?.toString() ?? '' : 'Empty';
                        return GestureDetector(
                          onTap: () => _openPreset(i),
                          onLongPress: () => _savePreset(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: active ? RaagaColors.saffron : const Color(0xFF141411),
                              border: Border.all(
                                color: active ? RaagaColors.lightText : RaagaColors.amberGlow.withValues(alpha: 0.35),
                                width: active ? 1.5 : 1.0,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'CH ${i + 1} • $label',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: active ? RaagaColors.midnight : RaagaColors.amberGlow,
                                  ),
                                ),
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: active ? RaagaColors.midnight : RaagaColors.ivory.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    Text('All Live Telugu Stations (${_stations.length})', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    ...List.generate(_stations.length, (i) {
                      final s = _stations[i];
                      final isCurrent = i == _tunedIndex;
                      final br = (s['bitrate'] as num?)?.toInt() ?? 0;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: isCurrent ? const Color(0xFF141411) : Theme.of(context).colorScheme.surface,
                          border: Border.all(
                            color: isCurrent ? RaagaColors.saffron : RaagaColors.hairlineLight,
                            width: isCurrent ? 1.5 : 1.0,
                          ),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 52,
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: isCurrent ? RaagaColors.saffron : RaagaColors.lightElevated,
                            ),
                            child: Center(
                              child: Text(
                                _freqFor(i),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: RaagaColors.midnight,
                                ),
                              ),
                            ),
                          ),
                          title: Text(
                            s['name']?.toString() ?? 'Station',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: isCurrent ? RaagaColors.amberGlow : null,
                                ),
                          ),
                          subtitle: Text(
                            '${s['codec'] ?? 'MP3'}${br > 0 ? " • $br kbps" : ""} • ${s['country'] ?? 'IN'}',
                            style: TextStyle(
                              fontSize: 11,
                              color: isCurrent ? RaagaColors.ivory.withValues(alpha: 0.78) : null,
                            ),
                          ),
                          trailing: isCurrent && _radioOn
                              ? const MiniBarsIndicator(active: true, color: RaagaColors.amberGlow)
                              : Icon(
                                  Icons.play_arrow_rounded,
                                  color: isCurrent ? RaagaColors.amberGlow : RaagaColors.lightText,
                                ),
                          onTap: () => _tuneTo(i, autoPlay: true),
                        ),
                      );
                    }),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildTunerDial() {
    final total = _stations.isEmpty ? 1 : _stations.length;
    final ratio = total <= 1 ? 0.5 : _tunedIndex / (total - 1);
    return SizedBox(
      height: 40,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final needleX = (ratio * (width - 4)).clamp(0.0, width - 4);
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(33, (i) {
                  final major = i % 4 == 0;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: major ? 2 : 1,
                        height: major ? 18 : 10,
                        color: major ? RaagaColors.amberGlow.withValues(alpha: 0.85) : Colors.white24,
                      ),
                    ],
                  );
                }),
              ),
              Positioned(
                left: needleX,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 3.5,
                  decoration: BoxDecoration(
                    color: RaagaColors.saffron,
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(color: RaagaColors.amberGlow.withValues(alpha: 0.9), blurRadius: 8),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _dialButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: const Color(0xFF242219),
          border: Border.all(color: RaagaColors.amberGlow.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: RaagaColors.amberGlow, size: 28),
            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: RaagaColors.ivory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
