import { Router } from 'express';
import { getDb, nowIso, parseJson } from '../db/database';
import { mapDbSongToProviderSong } from '../providers/adminLocal';
import { providerRegistry } from '../providers/registry';
import { ProviderSong } from '../providers/types';
import { getOwnerUserId } from '../services/seed';

const router = Router();

export function upsertSongToDb(song: ProviderSong, categoryId?: string): void {
  const db = getDb();
  const now = nowIso();
  db.prepare(
    `INSERT INTO songs (
      id, dedup_key, title, title_telugu, title_phonetic, movie_name, movie_name_telugu,
      album_name, singers_json, music_director, lyricist, actors_json, duration_ms,
      release_year, language, genre, moods_json, artwork_url, provider_id, external_id,
      playback_mode, stream_url, download_url, official_url, quality_urls_json, is_downloadable, license_info,
      mime_type, bitrate_kbps, file_size_bytes, lyrics_text, lyrics_telugu, lyrics_translit,
      lyrics_synced_lrc, lyrics_source, is_available, created_at, updated_at
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)
    ON CONFLICT(dedup_key) DO UPDATE SET
      stream_url = CASE
        WHEN excluded.playback_mode IN ('local_file','full_stream') THEN excluded.stream_url
        ELSE COALESCE(songs.stream_url, excluded.stream_url)
      END,
      quality_urls_json = CASE
        WHEN excluded.quality_urls_json IS NOT NULL AND excluded.quality_urls_json != '{}' THEN excluded.quality_urls_json
        ELSE songs.quality_urls_json
      END,
      bitrate_kbps = COALESCE(excluded.bitrate_kbps, songs.bitrate_kbps),
      artwork_url = COALESCE(excluded.artwork_url, songs.artwork_url),
      official_url = COALESCE(excluded.official_url, songs.official_url),
      updated_at = excluded.updated_at`
  ).run(
    song.id,
    song.dedupKey,
    song.title,
    song.titleTelugu || null,
    song.titlePhonetic || null,
    song.movieName || null,
    song.movieNameTelugu || null,
    song.albumName || null,
    JSON.stringify(song.singers || []),
    song.musicDirector || null,
    song.lyricist || null,
    JSON.stringify(song.actors || []),
    song.durationMs || 0,
    song.releaseYear || null,
    song.language || 'Telugu',
    song.genre || null,
    JSON.stringify(song.moods || []),
    song.artworkUrl || null,
    song.providerId,
    song.externalId || null,
    song.playbackMode,
    song.streamUrl || null,
    song.downloadUrl || null,
    song.officialUrl || null,
    JSON.stringify(song.qualityStreams || {}),
    song.isDownloadable ? 1 : 0,
    song.licenseInfo || null,
    song.mimeType || null,
    song.bitrateKbps || null,
    song.fileSizeBytes || null,
    song.lyricsText || null,
    song.lyricsTelugu || null,
    song.lyricsTranslit || null,
    song.lyricsSyncedLrc || null,
    song.lyricsSource || null,
    now,
    now
  );

  if (categoryId) {
    const existing = db
      .prepare(`SELECT id FROM songs WHERE dedup_key = ?`)
      .get(song.dedupKey) as { id: string } | undefined;
    if (existing) {
      db.prepare(
        `INSERT OR IGNORE INTO song_categories (song_id, category_id, sort_order) VALUES (?, ?, 0)`
      ).run(existing.id, categoryId);
    }
  }
}

router.get('/home', async (_req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();

  const categories = db
    .prepare(`SELECT * FROM music_categories ORDER BY sort_order ASC`)
    .all() as Array<Record<string, unknown>>;

  const artists = db
    .prepare(`SELECT * FROM artists ORDER BY popularity_score DESC LIMIT 20`)
    .all()
    .map((r) => {
      const row = r as Record<string, unknown>;
      return {
        id: row.id,
        name: row.name,
        nameTelugu: row.name_telugu,
        roles: parseJson<string[]>(row.roles_json, []),
        imageUrl: row.image_url,
        biography: row.biography,
        popularityScore: row.popularity_score,
        isFavorite: Boolean(row.is_favorite),
      };
    });

  const recentlyPlayedRows = db
    .prepare(
      `SELECT DISTINCT s.*, mp.display_name AS provider_name, MAX(h.played_at) AS last_played
       FROM listening_history h
       JOIN songs s ON s.id = h.song_id
       LEFT JOIN music_providers mp ON mp.id = s.provider_id
       WHERE h.user_id = ?
       GROUP BY s.id
       ORDER BY last_played DESC
       LIMIT 15`
    )
    .all(userId) as Array<Record<string, unknown>>;

  const recentlyPlayed = recentlyPlayedRows.map(mapDbSongToProviderSong);

  // Prioritize FULL-LENGTH songs (local uploads, full authorized streams, official YouTube embeds) ahead of 30s previews!
  const recommendedRows = db
    .prepare(
      `SELECT s.*, mp.display_name AS provider_name
       FROM songs s
       LEFT JOIN music_providers mp ON mp.id = s.provider_id
       WHERE s.is_available = 1
       ORDER BY
         CASE
           WHEN s.playback_mode = 'local_file' THEN 5
           WHEN s.playback_mode = 'full_stream' THEN 4
           WHEN s.provider_id = 'youtube_meta' THEN 3
           WHEN s.playback_mode = 'preview_30s' THEN 2
           ELSE 1
         END DESC,
         s.play_count DESC, s.release_year DESC, s.created_at DESC
       LIMIT 20`
    )
    .all() as Array<Record<string, unknown>>;

  const sections = categories.map((cat) => {
    const catId = String(cat.id);
    const songRows = db
      .prepare(
        `SELECT s.*, mp.display_name AS provider_name
         FROM song_categories sc
         JOIN songs s ON s.id = sc.song_id
         LEFT JOIN music_providers mp ON mp.id = s.provider_id
         WHERE sc.category_id = ? AND s.is_available = 1
         ORDER BY
           CASE
             WHEN s.playback_mode = 'local_file' THEN 5
             WHEN s.playback_mode = 'full_stream' THEN 4
             WHEN s.provider_id = 'youtube_meta' THEN 3
             WHEN s.playback_mode = 'preview_30s' THEN 2
             ELSE 1
           END DESC,
           sc.sort_order ASC, s.play_count DESC
         LIMIT 16`
      )
      .all(catId) as Array<Record<string, unknown>>;

    return {
      id: catId,
      title: cat.title,
      titleTelugu: cat.title_telugu,
      categoryType: cat.category_type,
      accentColor: cat.accent_color,
      searchQuery: cat.search_query,
      songs: songRows.map(mapDbSongToProviderSong),
    };
  });

  const allSongsCount = (db.prepare(`SELECT COUNT(*) AS c FROM songs WHERE is_available = 1`).get() as { c: number }).c;
  const featuredSong =
    recommendedRows.length > 0
      ? mapDbSongToProviderSong(recommendedRows[0])
      : null;

  res.json({
    featured: featuredSong,
    totalCatalogTracks: allSongsCount,
    recentlyPlayed,
    recommended: recommendedRows.map(mapDbSongToProviderSong),
    topSingers: artists.filter((a) => a.roles.includes('singer')),
    musicDirectors: artists.filter((a) => a.roles.includes('music_director')),
    sections,
    providers: providerRegistry.getAllStatuses(),
  });
});

/**
 * Removes all 30-second iTunes preview tracks and disables `itunes` preview provider
 * so every single track in SWARAA is a full-length song (YouTube official embed or local file).
 */
router.post('/disable-previews', (_req, res) => {
  const db = getDb();
  const info = db.prepare(`DELETE FROM songs WHERE playback_mode = 'preview_30s'`).run();
  db.prepare(`UPDATE music_providers SET is_enabled = 0, updated_at = ? WHERE id = 'itunes'`).run(nowIso());
  res.json({ ok: true, removedPreviews: Number(info.changes || 0), itunesDisabled: true });
});

/**
 * Fetches REAL Telugu music from authorized online APIs
 * and caches them into the local SQLite database for Discover carousels.
 */
router.post('/refresh-online', async (req, res) => {
  const db = getDb();
  const requestedIds = Array.isArray(req.body?.categoryIds)
    ? (req.body.categoryIds as string[])
    : null;

  const categories = db
    .prepare(`SELECT id, search_query FROM music_categories WHERE search_query IS NOT NULL ORDER BY sort_order ASC`)
    .all() as Array<{ id: string; search_query: string }>;

  const targets = requestedIds
    ? categories.filter((c) => requestedIds.includes(c.id))
    : categories;

  const summary: Record<string, { total: number; fullLength: number; preview: number }> = {};

  for (const cat of targets) {
    const { songs } = await providerRegistry.searchAll(cat.search_query, { limit: 20 }, true);
    let fullLength = 0;
    let preview = 0;
    for (const s of songs) {
      upsertSongToDb(s, cat.id);
      if (s.playbackMode === 'full_stream' || s.playbackMode === 'local_file' || s.providerId === 'youtube_meta') {
        fullLength++;
      } else if (s.playbackMode === 'preview_30s') {
        preview++;
      }
    }
    summary[cat.id] = { total: songs.length, fullLength, preview };
  }

  res.json({
    ok: true,
    refreshedCategories: Object.keys(summary).length,
    counts: summary,
  });
});

router.get('/explore', (req, res) => {
  const db = getDb();
  const type = String(req.query.type || 'all');
  const sort = String(req.query.sort || 'popular');
  const genre = String(req.query.genre || '').trim();
  const mood = String(req.query.mood || '').trim();
  const decade = String(req.query.decade || '').trim();

  const categories =
    type === 'all'
      ? db.prepare(`SELECT * FROM music_categories ORDER BY sort_order ASC`).all()
      : db.prepare(`SELECT * FROM music_categories WHERE category_type = ? ORDER BY sort_order ASC`).all(type);

  const allSongsRows = db
    .prepare(
      `SELECT s.*, mp.display_name AS provider_name
       FROM songs s
       LEFT JOIN music_providers mp ON mp.id = s.provider_id
       WHERE s.is_available = 1
       LIMIT 300`
    )
    .all() as Array<Record<string, unknown>>;

  let songs = allSongsRows.map(mapDbSongToProviderSong);

  if (genre) {
    songs = songs.filter((s) => (s.genre || '').toLowerCase().includes(genre.toLowerCase()));
  }
  if (mood) {
    songs = songs.filter((s) => s.moods.some((m) => m.toLowerCase().includes(mood.toLowerCase())));
  }
  if (decade) {
    const start = Number(decade.replace(/s$/i, ''));
    if (Number.isFinite(start)) {
      songs = songs.filter((s) => (s.releaseYear || 0) >= start && (s.releaseYear || 0) < start + 10);
    }
  }

  if (sort === 'newest') {
    songs.sort((a, b) => (b.releaseYear || 0) - (a.releaseYear || 0));
  } else if (sort === 'title') {
    songs.sort((a, b) => a.title.localeCompare(b.title));
  } else if (sort === 'downloadable') {
    songs.sort((a, b) => Number(b.isDownloadable) - Number(a.isDownloadable));
  } else {
    songs.sort((a, b) => (b.playCount || 0) - (a.playCount || 0));
  }

  const artists = db
    .prepare(`SELECT * FROM artists ORDER BY popularity_score DESC`)
    .all()
    .map((r) => {
      const row = r as Record<string, unknown>;
      return {
        id: row.id,
        name: row.name,
        nameTelugu: row.name_telugu,
        roles: parseJson<string[]>(row.roles_json, []),
        imageUrl: row.image_url,
        biography: row.biography,
        popularityScore: row.popularity_score,
      };
    });

  res.json({
    categories: (categories as Array<Record<string, unknown>>).map((c) => ({
      id: c.id,
      title: c.title,
      titleTelugu: c.title_telugu,
      categoryType: c.category_type,
      accentColor: c.accent_color,
      searchQuery: c.search_query,
    })),
    artists,
    songs: songs.slice(0, 60),
  });
});

router.get('/providers', (_req, res) => {
  res.json({ providers: providerRegistry.getAllStatuses() });
});

export default router;
