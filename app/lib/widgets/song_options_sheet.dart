import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../screens/album_screen.dart';
import '../screens/artist_screen.dart';
import '../screens/lyrics_screen.dart';
import '../screens/youtube_embed_screen.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import 'raaga_widgets.dart';

/// Unified playback router guaranteeing FULL-LENGTH playback everywhere in SWARAA.
/// - Local uploads & full authorized streams -> native background audio player (`just_audio`).
/// - YouTube embeds & legacy 30s preview tracks -> official full-length YouTube Embedded Player.
Future<void> playOrEmbedSong(
  BuildContext context,
  AppState state,
  Song song, {
  List<Song>? queue,
}) async {
  if (song.isFullLength) {
    await state.playSong(song, queue: queue);
    return;
  }
  await state.audio.pause();
  if (!context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => YouTubeEmbedScreen(song: song, queue: queue),
    ),
  );
}

/// Shows rich contextual actions for any track (Play, Queue, Favorite, Add to Playlist,
/// Download if authorized, Start Radio, Lyrics, Artist/Album, Open Official Provider, Share).
Future<void> showSongOptionsSheet(BuildContext context, Song song) async {
  final state = context.read<AppState>();
  final messenger = ScaffoldMessenger.of(context);

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      decoration: BoxDecoration(
        color: Theme.of(ctx).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: const Border(top: BorderSide(color: RaagaColors.hairlineDark)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              RaagaArtwork(url: song.artworkUrl, size: 58, radius: 14),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.titleMedium),
                    Text(song.subtitleDisplay, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    PlaybackBadge(song: song),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: RaagaColors.hairlineDark),
          ListTile(
            leading: const Icon(Icons.play_circle_fill_rounded, color: RaagaColors.saffron),
            title: const Text('Play Full Song (YouTube Embed)'),
            subtitle: const Text('Free official embedded player inside SWARAA'),
            onTap: () {
              Navigator.pop(ctx);
              state.audio.pause();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => YouTubeEmbedScreen(song: song)),
              );
            },
          ),
          if (song.canPlayInApp)
            ListTile(
              leading: const Icon(Icons.play_arrow_rounded, color: RaagaColors.saffron),
              title: const Text('Play Now'),
              onTap: () {
                Navigator.pop(ctx);
                state.playSong(song);
              },
            ),
          if (song.canPlayInApp)
            ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: const Text('Add to Queue'),
              onTap: () {
                Navigator.pop(ctx);
                state.audio.addToQueue(song);
                messenger.showSnackBar(SnackBar(content: Text('Queued "${song.title}"')));
              },
            ),
          ListTile(
            leading: Icon(
              state.isFavorite(song.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: RaagaColors.saffron,
            ),
            title: Text(state.isFavorite(song.id) ? 'Remove from Liked Songs' : 'Add to Liked Songs'),
            onTap: () {
              Navigator.pop(ctx);
              state.toggleFavorite(song);
            },
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: const Text('Add to Playlist'),
            onTap: () {
              Navigator.pop(ctx);
              _showAddToPlaylistDialog(context, song);
            },
          ),
          if (song.isDownloadable)
            ListTile(
              leading: const Icon(Icons.download_for_offline_rounded, color: RaagaColors.success),
              title: Text(state.downloads.isDownloaded(song.id) ? 'Downloaded (Offline Ready)' : 'Download for Offline'),
              subtitle: const Text('Authorized by source license'),
              onTap: () async {
                Navigator.pop(ctx);
                final err = await state.downloads.downloadSong(
                  song,
                  preferredQuality: state.audio.preferredQuality,
                );
                messenger.showSnackBar(
                  SnackBar(content: Text(err ?? 'Downloaded "${song.title}" for offline playback')),
                );
              },
            ),
          ListTile(
            leading: const Icon(Icons.lyrics_rounded),
            title: const Text('View Lyrics'),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => LyricsScreen(song: song)));
            },
          ),
          if (song.singers.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.person_search_rounded),
              title: Text('Go to Artist (${song.singers.first})'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ArtistScreen(artistName: song.singers.first)),
                );
              },
            ),
          if (song.movieName != null && song.movieName!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.album_rounded),
              title: Text('Go to Album (${song.movieName})'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AlbumScreen(albumTitle: song.movieName!)),
                );
              },
            ),
          if (song.officialUrl != null && song.officialUrl!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded, color: RaagaColors.warning),
              title: const Text('Open on Official Provider'),
              subtitle: Text(song.providerName),
              onTap: () async {
                Navigator.pop(ctx);
                await launchUrl(Uri.parse(song.officialUrl!), mode: LaunchMode.externalApplication);
              },
            ),
          ListTile(
            leading: const Icon(Icons.share_rounded),
            title: const Text('Share Song Info'),
            onTap: () {
              Navigator.pop(ctx);
              final text = '${song.title} — ${song.singersDisplay}'
                  '${song.movieName != null ? " (${song.movieName})" : ""}'
                  '${song.officialUrl != null ? "\n${song.officialUrl}" : ""}';
              Share.share(text);
            },
          ),
        ],
      ),
    ),
  );
}

Future<void> _showAddToPlaylistDialog(BuildContext context, Song song) async {
  final state = context.read<AppState>();
  final customPlaylists = state.playlists.where((p) => !p.isAuto).toList();
  final messenger = ScaffoldMessenger.of(context);

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Theme.of(ctx).colorScheme.surface,
      title: const Text('Add to Playlist'),
      content: customPlaylists.isEmpty
          ? const Text('No custom playlists yet. Create one in My Music first.')
          : SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: customPlaylists.length,
                itemBuilder: (_, i) {
                  final pl = customPlaylists[i];
                  return ListTile(
                    leading: const Icon(Icons.queue_music_rounded, color: RaagaColors.saffron),
                    title: Text(pl.name),
                    subtitle: Text('${pl.trackCount} songs'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await state.api.addSongToPlaylist(pl.id, song.id);
                      await state.loadLibrary();
                      messenger.showSnackBar(SnackBar(content: Text('Added to "${pl.name}"')));
                    },
                  );
                },
              ),
            ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
      ],
    ),
  );
}
