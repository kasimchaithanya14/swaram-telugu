import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _userCtrl = TextEditingController(text: 'swaraa_owner');
  final _passCtrl = TextEditingController();
  final _folderCtrl = TextEditingController();

  final _titleCtrl = TextEditingController();
  final _titleTeCtrl = TextEditingController();
  final _movieCtrl = TextEditingController();
  final _singersCtrl = TextEditingController();
  final _directorCtrl = TextEditingController();
  final _streamCtrl = TextEditingController();
  final _artworkCtrl = TextEditingController();
  final _lyricsTeCtrl = TextEditingController();
  bool _downloadable = true;
  File? _pickedAudio;
  File? _pickedArtwork;
  bool _busy = false;
  List<Song> _adminSongs = [];

  @override
  void initState() {
    super.initState();
    if (context.read<AppState>().isAdminAuthenticated) _loadSongs();
  }

  Future<void> _loadSongs() async {
    try {
      final songs = await context.read<AppState>().api.adminListSongs();
      if (mounted) setState(() => _adminSongs = songs);
    } catch (_) {}
  }

  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      await context.read<AppState>().login(_userCtrl.text.trim(), _passCtrl.text);
      await _loadSongs();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitSong() async {
    if (_titleCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().api.adminAddSong(
        {
          'title': _titleCtrl.text.trim(),
          'titleTelugu': _titleTeCtrl.text.trim(),
          'movieName': _movieCtrl.text.trim(),
          'singers': _singersCtrl.text.trim(),
          'musicDirector': _directorCtrl.text.trim(),
          'streamUrl': _streamCtrl.text.trim(),
          'artworkUrl': _artworkCtrl.text.trim(),
          'lyricsTelugu': _lyricsTeCtrl.text.trim(),
          'isDownloadable': _downloadable ? 'true' : 'false',
          'categoryIds': 'trending',
        },
        audioFile: _pickedAudio,
        artworkFile: _pickedArtwork,
      );
      _titleCtrl.clear();
      _titleTeCtrl.clear();
      _movieCtrl.clear();
      _singersCtrl.clear();
      _directorCtrl.clear();
      _streamCtrl.clear();
      _artworkCtrl.clear();
      _lyricsTeCtrl.clear();
      setState(() {
        _pickedAudio = null;
        _pickedArtwork = null;
      });
      await _loadSongs();
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        await context.read<AppState>().loadHome();
        messenger.showSnackBar(const SnackBar(content: Text('Track added to SWARAA library')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload error: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Music Manager'),
        actions: [
          if (state.isAdminAuthenticated)
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              onPressed: state.logout,
            ),
        ],
      ),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.burgundy,
        child: !state.isAdminAuthenticated ? _buildLoginForm() : _buildAdminDashboard(state),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 42, color: RaagaColors.saffron),
                const SizedBox(height: 12),
                Text('Owner Authentication', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Default dev credentials are in backend/.env.example.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(controller: _userCtrl, decoration: const InputDecoration(labelText: 'Username')),
                const SizedBox(height: 10),
                TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: RaagaColors.saffron, foregroundColor: Colors.white),
                    onPressed: _busy ? null : _login,
                    child: Text(_busy ? 'Signing in...' : 'Sign In'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdminDashboard(AppState state) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add Authorized Song / Upload', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Song Title *')),
                const SizedBox(height: 8),
                TextField(controller: _movieCtrl, decoration: const InputDecoration(labelText: 'Movie / Album Name')),
                const SizedBox(height: 8),
                TextField(controller: _singersCtrl, decoration: const InputDecoration(labelText: 'Singers (comma separated)')),
                const SizedBox(height: 8),
                TextField(controller: _directorCtrl, decoration: const InputDecoration(labelText: 'Music Director')),
                const SizedBox(height: 8),
                TextField(controller: _streamCtrl, decoration: const InputDecoration(labelText: 'Authorized Streaming URL (or pick file below)')),
                const SizedBox(height: 8),
                TextField(controller: _artworkCtrl, decoration: const InputDecoration(labelText: 'Artwork URL (optional)')),
                const SizedBox(height: 8),
                TextField(controller: _lyricsTeCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Authorized Lyrics (optional)')),
                const SizedBox(height: 10),
                if (!kIsWeb)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final res = await FilePicker.platform.pickFiles(type: FileType.audio);
                            if (res?.files.single.path != null) {
                              setState(() => _pickedAudio = File(res!.files.single.path!));
                            }
                          },
                          icon: const Icon(Icons.audio_file_rounded),
                          label: Text(_pickedAudio == null ? 'Pick Audio File' : 'Audio Ready'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final res = await FilePicker.platform.pickFiles(type: FileType.image);
                            if (res?.files.single.path != null) {
                              setState(() => _pickedArtwork = File(res!.files.single.path!));
                            }
                          },
                          icon: const Icon(Icons.image_rounded),
                          label: Text(_pickedArtwork == null ? 'Pick Artwork' : 'Art Ready'),
                        ),
                      ),
                    ],
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Permit Offline Download'),
                  value: _downloadable,
                  activeThumbColor: RaagaColors.saffron,
                  onChanged: (v) => setState(() => _downloadable = v),
                ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: RaagaColors.saffron, foregroundColor: Colors.white),
                    onPressed: _busy ? null : _submitSong,
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: Text(_busy ? 'Saving...' : 'Save to Library'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bulk Import Local Full-Length Folder', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Import your own MP3, FLAC, M4A, OGG, or WAV files from a folder on the server PC.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _folderCtrl,
                  decoration: const InputDecoration(labelText: 'Server Folder Path (e.g. D:\\Music\\Telugu)'),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () async {
                            if (_folderCtrl.text.trim().isEmpty) return;
                            setState(() => _busy = true);
                            final messenger = ScaffoldMessenger.of(context);
                            try {
                              final res = await state.api.adminImportFolder(_folderCtrl.text.trim());
                              await _loadSongs();
                              await state.loadHome();
                              messenger.showSnackBar(
                                SnackBar(content: Text('Imported ${res['importedCount']} full-length tracks')),
                              );
                            } catch (e) {
                              messenger.showSnackBar(SnackBar(content: Text('Import failed: $e')));
                            } finally {
                              if (mounted) setState(() => _busy = false);
                            }
                          },
                    icon: const Icon(Icons.folder_copy_rounded),
                    label: const Text('Import Full Songs'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () async {
            final res = await state.api.adminCheckAvailability();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Checked ${res['checked']} streams • ${res['unavailable']} unavailable')),
            );
          },
          icon: const Icon(Icons.health_and_safety_rounded),
          label: const Text('Check Unavailable Tracks'),
        ),
        const SizedBox(height: 18),
        Text('Managed Tracks (${_adminSongs.length})', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ..._adminSongs.map((s) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: RaagaArtwork(url: s.artworkUrl, size: 46, radius: 10),
                title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${s.providerId} • ${s.playbackBadge}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: RaagaColors.danger),
                  onPressed: () async {
                    await state.api.adminDeleteSong(s.id);
                    await _loadSongs();
                  },
                ),
              ),
            )),
      ],
    );
  }
}
