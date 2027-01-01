import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';
import 'admin_screen.dart';
import 'downloads_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final stats = state.stats;

    return AmbientGlowBackdrop(
      topAccent: RaagaColors.burgundy,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 170),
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
                    width: 68,
                    height: 68,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RaagaColors.accentGradient),
                    child: const Center(
                      child: Icon(Icons.person_rounded, size: 36, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.currentUser?['displayName']?.toString() ?? 'Personal Listener',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text(
                          '${state.appName} Private Edition',
                          style: const TextStyle(color: RaagaColors.amberGlow, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // Listening statistics
            Row(
              children: [
                _statCard(context, '${stats.totalPlays}', 'Plays', const Color(0xFF141411)),
                const SizedBox(width: 10),
                _statCard(context, '${stats.totalListeningMinutes}', 'Minutes', const Color(0xFFF5C518)),
                const SizedBox(width: 10),
                _statCard(context, '${stats.favoritesCount}', 'Liked', const Color(0xFF141411)),
                const SizedBox(width: 10),
                _statCard(context, '${stats.customPlaylistsCount}', 'Playlists', const Color(0xFFF5C518)),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.download_for_offline_rounded, color: RaagaColors.success),
                    title: const Text('Downloads & Storage'),
                    subtitle: Text('${state.downloads.offlineSongs.length} offline tracks'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  ListTile(
                    leading: const Icon(Icons.admin_panel_settings_rounded, color: RaagaColors.saffron),
                    title: const Text('Admin / Music Management'),
                    subtitle: Text(state.isAdminAuthenticated ? 'Signed in as admin' : 'Protected personal upload console'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen())),
                  ),
                  const Divider(height: 1, color: RaagaColors.hairlineDark),
                  ListTile(
                    leading: const Icon(Icons.settings_rounded, color: RaagaColors.amethyst),
                    title: const Text('Settings & Preferences'),
                    subtitle: const Text('Server, quality, theme, language, backup'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                  ),
                ],
              ),
            ),
            if (stats.topArtists.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text('Most Played Artists', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: stats.topArtists
                    .map((a) => Chip(
                          label: Text('${a['name']} (${a['plays']})'),
                        ))
                    .toList(),
              ),
            ],
            if (stats.topSongs.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text('Most Played Songs', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              ...stats.topSongs.take(6).map((song) => RaagaTrackTile(
                    song: song,
                    isFavorite: state.isFavorite(song.id),
                    onFavorite: () => state.toggleFavorite(song),
                    onTap: () => playOrEmbedSong(context, state, song, queue: stats.topSongs),
                    onMore: () => showSongOptionsSheet(context, song),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statCard(BuildContext context, String value, String label, Color color) {
    final isYellow = color.computeLuminance() > 0.4;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: color,
          border: Border.all(
            color: isYellow
                ? RaagaColors.lightText.withValues(alpha: 0.14)
                : RaagaColors.amberGlow.withValues(alpha: 0.32),
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: isYellow ? RaagaColors.midnight : RaagaColors.amberGlow,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                color: isYellow ? RaagaColors.lightMuted : RaagaColors.ivory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
