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

  res.json({
    sessionId: `radio_${Date.now()}`,
    seedType,
    seedValue,
    note: 'Each track indicates whether it was queued from local library metadata or authorized online provider search.',
    queue: combined.slice(0, limit),
  });
});

export default router;
