import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _nameCtrl;
  Map<String, dynamic>? _spotifyStatus;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _urlCtrl = TextEditingController(text: state.api.baseUrl);
    _nameCtrl = TextEditingController(text: state.appName);
    _loadSpotifyStatus();
  }

  Future<void> _loadSpotifyStatus() async {
    try {
      final status = await context.read<AppState>().api.getSpotifyStatus();
      if (mounted) setState(() => _spotifyStatus = status);
    } catch (_) {}
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.violetSoft,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text('Connect Spotify Account (Full Songs)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _spotifyStatus?['connected'] == true
                              ? Icons.check_circle_rounded
                              : Icons.music_note_rounded,
                          color: _spotifyStatus?['connected'] == true
                              ? RaagaColors.success
                              : RaagaColors.saffron,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _spotifyStatus?['connected'] == true
                                ? 'Connected as ${_spotifyStatus?['displayName']} '
                                    '(${_spotifyStatus?['isPremium'] == true ? "Premium — Full Songs Ready" : "Free Account"})'
                                : _spotifyStatus?['credentialsConfigured'] == true
                                    ? 'Ready to connect your Spotify account'
                                    : 'Add SPOTIFY_CLIENT_ID & SPOTIFY_CLIENT_SECRET in backend/.env',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Redirect URI: ${_spotifyStatus?['redirectUri'] ?? "http://127.0.0.1:4000/api/spotify/callback"}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_spotifyStatus?['connected'] == true)
                          OutlinedButton.icon(
                            onPressed: () async {
                              await state.api.disconnectSpotify();
                              await _loadSpotifyStatus();
                              await state.loadHome();
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Disconnect'),
                          )
                        else
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1DB954),
                              foregroundColor: Colors.black,
                            ),
                            onPressed: () async {
                              final url = Uri.parse('${state.api.baseUrl}/api/spotify/login');
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                            },
                            icon: const Icon(Icons.link_rounded, size: 18),
                            label: const Text('Connect Spotify'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final res = await state.api.cleanupFillerTracks();
                            await state.loadHome();
                            messenger.showSnackBar(
                              SnackBar(content: Text('Removed ${res['removedTracks']} non-movie filler tracks')),
                            );
                          },
                          icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                          label: const Text('Remove Filler Tracks'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Branding & Server', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Application Name (Configurable)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _urlCtrl,
                      decoration: const InputDecoration(labelText: 'Backend API Base URL'),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: RaagaColors.saffron, foregroundColor: Colors.white),
                        onPressed: () async {
                          await state.updateSetting('appName', _nameCtrl.text.trim());
                          await state.setApiBaseUrl(_urlCtrl.text.trim());
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved & reconnected')));
                        },
                        child: const Text('Save & Reconnect'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Appearance & Language', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Dark Black & Yellow Mode'),
                    subtitle: const Text('Off = Light Yellow & Black (default)'),
                    value: state.themeMode == ThemeMode.dark,
                    activeThumbColor: RaagaColors.saffron,
                    onChanged: (dark) => state.updateThemeMode(dark ? ThemeMode.dark : ThemeMode.light),
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  ListTile(
                    title: const Text('Display Language'),
                    trailing: DropdownButton<String>(
                      value: 'en',
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'en', child: Text('English')),
                      ],
                      onChanged: (v) {
                        if (v != null) state.updateSetting('language', v);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('Playback & Audio Quality', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Streaming Audio Quality'),
                    subtitle: const Text('Uses best original bitrate available from provider'),
                    trailing: DropdownButton<String>(
                      value: const {'standard', 'high', 'very_high', 'lossless'}.contains(s['audioQuality']?.toString())
                          ? s['audioQuality'].toString()
                          : 'very_high',
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'standard', child: Text('Standard (~128 kbps)')),
                        DropdownMenuItem(value: 'high', child: Text('High (~256 kbps)')),
                        DropdownMenuItem(value: 'very_high', child: Text('Very High (up to 320 kbps)')),
                        DropdownMenuItem(value: 'lossless', child: Text('Lossless (FLAC / WAV)')),
                      ],
                      onChanged: (v) {
                        if (v != null) state.updateSetting('audioQuality', v);
                      },
                    ),
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  ListTile(
                    title: const Text('Download Quality'),
                    trailing: DropdownButton<String>(
                      value: const {'standard', 'high', 'very_high', 'lossless'}.contains(s['downloadQuality']?.toString())
                          ? s['downloadQuality'].toString()
                          : 'very_high',
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'standard', child: Text('Standard (~128 kbps)')),
                        DropdownMenuItem(value: 'high', child: Text('High (~256 kbps)')),
                        DropdownMenuItem(value: 'very_high', child: Text('Very High (up to 320 kbps)')),
                        DropdownMenuItem(value: 'lossless', child: Text('Lossless (FLAC / WAV)')),
                      ],
                      onChanged: (v) {
                        if (v != null) state.updateSetting('downloadQuality', v);
                      },
                    ),
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  SwitchListTile(
                    title: const Text('Gapless Playback'),
                    value: s['gaplessPlayback'] != false,
                    activeThumbColor: RaagaColors.saffron,
                    onChanged: (v) => state.updateSetting('gaplessPlayback', v),
                  ),
                  SwitchListTile(
                    title: const Text('Resume Last Playback on Launch'),
                    value: s['autoResumePlayback'] != false,
                    activeThumbColor: RaagaColors.saffron,
                    onChanged: (v) => state.updateSetting('autoResumePlayback', v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('Data & Authorized Providers', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.delete_sweep_rounded),
                    title: const Text('Clear Listening History'),
                    onTap: () async {
                      await state.api.clearListeningHistory();
                      await state.loadLibrary();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listening history cleared')));
                    },
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  ListTile(
                    leading: const Icon(Icons.backup_rounded, color: RaagaColors.success),
                    title: const Text('Export Library Backup JSON'),
                    subtitle: const Text('Copies playlists, favorites & settings to clipboard'),
                    onTap: () async {
                      final backup = await state.api.exportBackup();
                      await Clipboard.setData(ClipboardData(text: jsonEncode(backup)));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup JSON copied to clipboard')));
                    },
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: Text('About ${state.appName}'),
                    subtitle: const Text('v1.0.0 • Original Personal Telugu Music Application'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Connected Music Sources', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...state.providers.map((p) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      p.isConfigured ? Icons.check_circle_rounded : Icons.key_rounded,
                      color: p.isConfigured ? RaagaColors.success : RaagaColors.warning,
                    ),
                    title: Text(p.displayName),
                    subtitle: Text(
                      '${p.isConfigured ? "Ready" : "Needs API key in backend/.env"}'
                      ' • ${p.allowsDownload ? "Offline OK" : p.allowsStreaming ? "Stream/Preview" : "Metadata only"}',
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}
