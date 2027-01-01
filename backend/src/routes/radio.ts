import { Router } from 'express';
import { getDb } from '../db/database';
import { mapDbSongToProviderSong } from '../providers/adminLocal';
import { providerRegistry } from '../providers/registry';

const router = Router();

/**
 * Generates a personal continuous radio session based on a seed type:
 * song | singer | director | movie | genre | playlist.
 * Clearly distinguishes `provider_search` vs `local_metadata` recommendations.
 */
router.post('/session', async (req, res) => {
  const seedType = String(req.body?.seedType || 'genre');
  const seedValue = String(req.body?.seedValue || 'Telugu Melody').trim();
  const limit = Math.min(Math.max(Number(req.body?.limit || 20), 5), 40);
  const db = getDb();

  let searchQuery = seedValue;
  if (seedType === 'playlist') {
    const firstSongs = db
      .prepare(
        `SELECT s.title, s.singers_json FROM playlist_songs ps
         JOIN songs s ON s.id = ps.song_id WHERE ps.playlist_id = ? LIMIT 3`
      )
      .all(seedValue) as Array<{ title: string }>;
    searchQuery = firstSongs.map((s) => s.title).join(' ') || 'telugu melody';
  }

  // First try local metadata matches
  const localRes = await providerRegistry.searchAll(searchQuery, { limit }, false);
  // Then enrich with authorized online catalog results
  const onlineRes = await providerRegistry.searchAll(searchQuery, { limit }, true);

  const localIds = new Set(localRes.songs.map((s) => s.id));
  const combined = [
    ...localRes.songs.map((s) => ({ ...s, recommendationSource: 'local_metadata' })),
    ...onlineRes.songs
      .filter((s) => !localIds.has(s.id))
      .map((s) => ({ ...s, recommendationSource: 'provider_catalog' })),
  ].slice(0, limit);

  // Fallback to top played local songs if query returned sparse results
  if (combined.length < 4) {
    const fallback = (
      db
        .prepare(
          `SELECT s.*, mp.display_name AS provider_name FROM songs s
           LEFT JOIN music_providers mp ON mp.id = s.provider_id
           WHERE s.is_available = 1 ORDER BY s.play_count DESC LIMIT ?`
        )
        .all(limit) as Array<Record<string, unknown>>
    ).map((r) => ({
      ...mapDbSongToProviderSong(r),
      recommendationSource: 'local_metadata',
    }));
    for (const f of fallback) {
      if (!combined.some((c) => c.id === f.id)) combined.push(f);
    }
  }

  // Prioritize FULL-LENGTH songs first in Radio queues (never trick listeners with 30s previews)
  const modeRank = (mode: string, providerId: string) =>
    mode === 'local_file' ? 5 : mode === 'full_stream' ? 4 : providerId === 'youtube_meta' ? 3 : mode === 'preview_30s' ? 2 : 1;
  combined.sort((a, b) => modeRank(b.playbackMode, b.providerId) - modeRank(a.playbackMode, a.providerId));

  res.json({
    sessionId: `radio_${Date.now()}`,
    seedType,
    seedValue,
    fullSongsCount: combined.filter((s) => s.playbackMode === 'local_file' || s.playbackMode === 'full_stream').length,
    note: 'Full-length authorized tracks are queued first. Each track indicates local metadata vs provider catalog.',
    queue: combined.slice(0, limit),
  });
});

export default router;
