import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';
import '../widgets/song_options_sheet.dart';
import 'downloads_screen.dart';
import 'playlist_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return AmbientGlowBackdrop(
      topAccent: RaagaColors.wineDeep,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 170),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('My Music', style: Theme.of(context).textTheme.headlineLarge),
                      Text('Your playlists, likes & offline downloads', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: RaagaColors.amberGlow)),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RaagaColors.saffron,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () => _showCreatePlaylistDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Playlist'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Quick smart tiles
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.05,
              children: [
                _smartTile(
                  context,
                  'Liked Songs',
                  '${state.favorites.length} tracks',
                  Icons.favorite_rounded,
                  const Color(0xFF141411),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlaylistScreen(
                        playlistId: 'auto_favorites',
                        title: 'Liked Songs',
                        isAuto: true,
                      ),
                    ),
                  ),
                ),
                _smartTile(
                  context,
                  'Downloads',
                  '${state.downloads.offlineSongs.length} offline',
                  Icons.download_done_rounded,
                  const Color(0xFFF5C518),
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
                ),
                _smartTile(
                  context,
                  'Recently Played',
                  '${state.recentlyPlayed.length} tracks',
                  Icons.history_rounded,
                  const Color(0xFFF5C518),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlaylistScreen(
                        playlistId: 'auto_recently_played',
                        title: 'Recently Played',
                        isAuto: true,
                      ),
                    ),
                  ),
                ),
                _smartTile(
                  context,
                  'Most Played',
                  '${state.mostPlayed.length} tracks',
                  Icons.local_fire_department_rounded,
                  const Color(0xFF141411),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlaylistScreen(
                        playlistId: 'auto_most_played',
                        title: 'Most Played',
                        isAuto: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text('My Playlists', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            ...state.playlists.where((p) => !p.isAuto).map((pl) => _playlistRow(context, state, pl)),
            if (state.playlists.where((p) => !p.isAuto).isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: RaagaColors.plumSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: RaagaColors.hairlineDark),
                ),
                child: const Text('Create your first custom Telugu playlist with the "+ Playlist" button above.'),
              ),
            if (state.favorites.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text('Recent Favorites', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              ...state.favorites.take(8).map((song) => RaagaTrackTile(
                    song: song,
                    isFavorite: true,
                    onFavorite: () => state.toggleFavorite(song),
                    onTap: () => playOrEmbedSong(context, state, song, queue: state.favorites),
                    onMore: () => showSongOptionsSheet(context, song),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _smartTile(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    final isYellow = color.computeLuminance() > 0.4;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: color,
          border: Border.all(
            color: isYellow
                ? RaagaColors.lightText.withValues(alpha: 0.14)
                : RaagaColors.amberGlow.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isYellow ? RaagaColors.midnight : RaagaColors.amberGlow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isYellow ? RaagaColors.amberGlow : RaagaColors.midnight,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: isYellow ? RaagaColors.midnight : RaagaColors.ivory,
                        ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isYellow ? RaagaColors.lightMuted : RaagaColors.amberGlow,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _playlistRow(BuildContext context, AppState state, PlaylistSummary pl) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: RaagaColors.amethystGradient,
          ),
          child: const Icon(Icons.queue_music_rounded, color: Colors.white),
        ),
        title: Text(pl.name),
        subtitle: Text('${pl.trackCount} songs${pl.description != null ? " • ${pl.description}" : ""}'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PlaylistScreen(playlistId: pl.id, title: pl.name, isAuto: pl.isAuto),
          ),
        ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final state = context.read<AppState>();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        title: const Text('Create Playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(hintText: 'Playlist name')),
            const SizedBox(height: 10),
            TextField(controller: descCtrl, decoration: const InputDecoration(hintText: 'Description (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: RaagaColors.saffron, foregroundColor: Colors.white),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await state.api.createPlaylist(nameCtrl.text.trim(), description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim());
              await state.loadLibrary();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}
