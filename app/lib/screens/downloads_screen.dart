import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/raaga_theme.dart';
import '../widgets/raaga_widgets.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final dl = state.downloads;
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads & Offline')),
      body: AmbientGlowBackdrop(
        topAccent: RaagaColors.violetSoft,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: RaagaColors.heroBackdrop,
                border: Border.all(color: RaagaColors.hairlineDark),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sd_storage_rounded, color: RaagaColors.success, size: 32),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${dl.formatBytes(dl.totalStorageBytes)} used offline',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          '${dl.offlineSongs.length} authorized tracks stored locally',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (dl.activeDownloads.isNotEmpty) ...[
              Text('Currently Downloading', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ...dl.activeDownloads.map((item) => Card(
                    child: ListTile(
                      leading: RaagaArtwork(url: item.song.artworkUrl, size: 46, radius: 10),
                      title: Text(item.song.title),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: item.progress > 0 ? item.progress : null,
                            color: RaagaColors.saffron,
                          ),
                          const SizedBox(height: 4),
                          Text('${(item.progress * 100).round()}% • ${item.status.name}'),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(item.status == DownloadStatus.paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                            onPressed: () => item.status == DownloadStatus.paused
                                ? dl.resumeDownload(item.song)
                                : dl.pauseDownload(item.song.id),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => dl.cancelDownload(item.song.id),
                          ),
                        ],
                      ),
                    ),
                  )),
              const SizedBox(height: 16),
            ],
            if (dl.failedDownloads.isNotEmpty) ...[
              Text('Failed Downloads', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ...dl.failedDownloads.map((item) => Card(
                    child: ListTile(
                      title: Text(item.song.title),
                      subtitle: Text(item.errorMessage ?? 'Failed', maxLines: 2),
                      trailing: IconButton(
                        icon: const Icon(Icons.refresh_rounded, color: RaagaColors.saffron),
                        onPressed: () => dl.resumeDownload(item.song),
                      ),
                    ),
                  )),
              const SizedBox(height: 16),
            ],
            Text('Downloaded Songs (${dl.offlineSongs.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (dl.offlineSongs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  'No offline tracks yet.\nOnly authorized public-domain, Creative Commons, or admin-uploaded songs can be downloaded for offline listening.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ...dl.offlineSongs.map((song) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: RaagaArtwork(url: song.artworkUrl, size: 48, radius: 12),
                      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(song.subtitleDisplay, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: RaagaColors.danger),
                        onPressed: () => dl.deleteOfflineSong(song.id),
                      ),
                      onTap: () => state.playSong(song, queue: dl.offlineSongs),
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}
