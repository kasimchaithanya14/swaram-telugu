import crypto from 'node:crypto';
import { Router } from 'express';
import { getDb, nowIso, parseJson } from '../db/database';
import { mapDbSongToProviderSong } from '../providers/adminLocal';
import { getOwnerUserId } from '../services/seed';

const router = Router();

// Full personal library snapshot
router.get('/', (_req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();

  const favorites = (
    db
      .prepare(
        `SELECT s.*, mp.display_name AS provider_name
         FROM favorites f
         JOIN songs s ON s.id = f.song_id
         LEFT JOIN music_providers mp ON mp.id = s.provider_id
         WHERE f.user_id = ?
         ORDER BY f.created_at DESC`
      )
      .all(userId) as Array<Record<string, unknown>>
  ).map(mapDbSongToProviderSong);

  const recentlyPlayed = (
    db
      .prepare(
        `SELECT s.*, mp.display_name AS provider_name, MAX(h.played_at) AS last_played
         FROM listening_history h
         JOIN songs s ON s.id = h.song_id
         LEFT JOIN music_providers mp ON mp.id = s.provider_id
         WHERE h.user_id = ?
         GROUP BY s.id
         ORDER BY last_played DESC
         LIMIT 50`
      )
      .all(userId) as Array<Record<string, unknown>>
  ).map(mapDbSongToProviderSong);

  const mostPlayed = (
    db
      .prepare(
        `SELECT s.*, mp.display_name AS provider_name
         FROM songs s
         LEFT JOIN music_providers mp ON mp.id = s.provider_id
         WHERE s.play_count > 0
         ORDER BY s.play_count DESC
         LIMIT 50`
      )
      .all() as Array<Record<string, unknown>>
  ).map(mapDbSongToProviderSong);

  const playlistsRaw = db
    .prepare(
      `SELECT p.*, (SELECT COUNT(*) FROM playlist_songs ps WHERE ps.playlist_id = p.id) AS track_count
       FROM playlists p
       WHERE p.user_id = ?
       ORDER BY p.is_auto DESC, p.sort_order ASC, p.created_at DESC`
    )
    .all(userId) as Array<Record<string, unknown>>;

  const playlists = playlistsRaw.map((p) => {
    let trackCount = Number(p.track_count || 0);
    if (p.auto_key === 'favorites') trackCount = favorites.length;
    if (p.auto_key === 'recently_played') trackCount = recentlyPlayed.length;
    if (p.auto_key === 'most_played') trackCount = mostPlayed.length;
    return {
      id: p.id,
      name: p.name,
      description: p.description,
      coverUrl: p.cover_url,
      isAuto: Boolean(p.is_auto),
      autoKey: p.auto_key,
      trackCount,
      createdAt: p.created_at,
      updatedAt: p.updated_at,
    };
  });

  const favoriteArtists = (
    db.prepare(`SELECT * FROM artists WHERE is_favorite = 1 ORDER BY name ASC`).all() as Array<Record<string, unknown>>
  ).map((a) => ({
    id: a.id,
    name: a.name,
    nameTelugu: a.name_telugu,
    roles: parseJson<string[]>(a.roles_json, []),
    imageUrl: a.image_url,
  }));

  const savedAlbums = (
    db.prepare(`SELECT * FROM albums WHERE is_saved = 1 ORDER BY updated_at DESC`).all() as Array<Record<string, unknown>>
  ).map((al) => ({
    id: al.id,
    title: al.title,
    movieName: al.movie_name,
    artworkUrl: al.artwork_url,
    releaseYear: al.release_year,
    musicDirector: al.music_director,
  }));

  res.json({ favorites, recentlyPlayed, mostPlayed, playlists, favoriteArtists, savedAlbums });
});

// Favorites
router.post('/favorites/:songId', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  db.prepare(
    `INSERT OR IGNORE INTO favorites (user_id, song_id, created_at) VALUES (?, ?, ?)`
  ).run(userId, req.params.songId, nowIso());
  res.json({ ok: true, isFavorite: true });
});

router.delete('/favorites/:songId', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  db.prepare(`DELETE FROM favorites WHERE user_id = ? AND song_id = ?`).run(userId, req.params.songId);
  res.json({ ok: true, isFavorite: false });
});

// Playlists CRUD
router.post('/playlists', (req, res) => {
  const name = String(req.body?.name || '').trim();
  if (!name) {
    res.status(400).json({ error: 'Playlist name is required' });
    return;
  }
  const db = getDb();
  const userId = getOwnerUserId();
  const id = `pl_${crypto.randomUUID().slice(0, 12)}`;
  const now = nowIso();
  db.prepare(
    `INSERT INTO playlists (id, user_id, name, description, cover_url, is_auto, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, 0, ?, ?)`
  ).run(id, userId, name, req.body?.description || null, req.body?.coverUrl || null, now, now);

  res.status(201).json({
    id,
    name,
    description: req.body?.description || null,
    coverUrl: req.body?.coverUrl || null,
    isAuto: false,
    trackCount: 0,
    createdAt: now,
  });
});

router.get('/playlists/:id', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const pl = db
    .prepare(`SELECT * FROM playlists WHERE id = ? AND user_id = ?`)
    .get(req.params.id, userId) as Record<string, unknown> | undefined;
  if (!pl) {
    res.status(404).json({ error: 'Playlist not found' });
    return;
  }

  let songs: ReturnType<typeof mapDbSongToProviderSong>[] = [];
  if (pl.auto_key === 'favorites') {
    songs = (
      db
        .prepare(
          `SELECT s.*, mp.display_name AS provider_name FROM favorites f
           JOIN songs s ON s.id = f.song_id LEFT JOIN music_providers mp ON mp.id = s.provider_id
           WHERE f.user_id = ? ORDER BY f.created_at DESC`
        )
        .all(userId) as Array<Record<string, unknown>>
    ).map(mapDbSongToProviderSong);
  } else if (pl.auto_key === 'recently_played') {
    songs = (
      db
        .prepare(
          `SELECT s.*, mp.display_name AS provider_name, MAX(h.played_at) AS lp FROM listening_history h
           JOIN songs s ON s.id = h.song_id LEFT JOIN music_providers mp ON mp.id = s.provider_id
           WHERE h.user_id = ? GROUP BY s.id ORDER BY lp DESC LIMIT 50`
        )
        .all(userId) as Array<Record<string, unknown>>
    ).map(mapDbSongToProviderSong);
  } else if (pl.auto_key === 'most_played') {
    songs = (
      db
        .prepare(
          `SELECT s.*, mp.display_name AS provider_name FROM songs s
           LEFT JOIN music_providers mp ON mp.id = s.provider_id
           WHERE s.play_count > 0 ORDER BY s.play_count DESC LIMIT 50`
        )
        .all() as Array<Record<string, unknown>>
    ).map(mapDbSongToProviderSong);
  } else {
    songs = (
      db
        .prepare(
          `SELECT s.*, mp.display_name AS provider_name, ps.position
           FROM playlist_songs ps
           JOIN songs s ON s.id = ps.song_id
           LEFT JOIN music_providers mp ON mp.id = s.provider_id
           WHERE ps.playlist_id = ?
           ORDER BY ps.position ASC, ps.added_at ASC`
        )
        .all(req.params.id) as Array<Record<string, unknown>>
    ).map(mapDbSongToProviderSong);
  }

  res.json({
    id: pl.id,
    name: pl.name,
    description: pl.description,
    coverUrl: pl.cover_url,
    isAuto: Boolean(pl.is_auto),
    autoKey: pl.auto_key,
    songs,
  });
});

router.patch('/playlists/:id', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const pl = db
    .prepare(`SELECT is_auto FROM playlists WHERE id = ? AND user_id = ?`)
    .get(req.params.id, userId) as { is_auto: number } | undefined;
  if (!pl) {
    res.status(404).json({ error: 'Playlist not found' });
    return;
  }
  if (pl.is_auto) {
    res.status(400).json({ error: 'Automatic playlists cannot be renamed' });
    return;
  }
  db.prepare(
    `UPDATE playlists
     SET name = COALESCE(?, name),
         description = COALESCE(?, description),
         cover_url = COALESCE(?, cover_url),
         updated_at = ?
     WHERE id = ? AND user_id = ?`
  ).run(
    req.body?.name ? String(req.body.name).trim() : null,
    req.body?.description !== undefined ? String(req.body.description) : null,
    req.body?.coverUrl !== undefined ? String(req.body.coverUrl) : null,
    nowIso(),
    req.params.id,
    userId
  );
  res.json({ ok: true });
});

router.delete('/playlists/:id', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const pl = db
    .prepare(`SELECT is_auto FROM playlists WHERE id = ? AND user_id = ?`)
    .get(req.params.id, userId) as { is_auto: number } | undefined;
  if (!pl) {
    res.status(404).json({ error: 'Playlist not found' });
    return;
  }
  if (pl.is_auto) {
    res.status(400).json({ error: 'Automatic playlists cannot be deleted' });
    return;
  }
  db.prepare(`DELETE FROM playlists WHERE id = ? AND user_id = ?`).run(req.params.id, userId);
  res.json({ ok: true });
});

router.post('/playlists/:id/songs', (req, res) => {
  const songId = String(req.body?.songId || '').trim();
  if (!songId) {
    res.status(400).json({ error: 'songId is required' });
    return;
  }
  const db = getDb();
  const maxPos = db
    .prepare(`SELECT COALESCE(MAX(position), -1) AS p FROM playlist_songs WHERE playlist_id = ?`)
    .get(req.params.id) as { p: number };
  db.prepare(
    `INSERT OR IGNORE INTO playlist_songs (playlist_id, song_id, position, added_at) VALUES (?, ?, ?, ?)`
  ).run(req.params.id, songId, maxPos.p + 1, nowIso());
  res.json({ ok: true });
});

router.delete('/playlists/:id/songs/:songId', (req, res) => {
  const db = getDb();
  db.prepare(`DELETE FROM playlist_songs WHERE playlist_id = ? AND song_id = ?`).run(
    req.params.id,
    req.params.songId
  );
  res.json({ ok: true });
});

router.put('/playlists/:id/reorder', (req, res) => {
  const songIds = req.body?.songIds as string[];
  if (!Array.isArray(songIds)) {
    res.status(400).json({ error: 'songIds array is required' });
    return;
  }
  const db = getDb();
  const stmt = db.prepare(`UPDATE playlist_songs SET position = ? WHERE playlist_id = ? AND song_id = ?`);
  songIds.forEach((songId, idx) => stmt.run(idx, req.params.id, songId));
  res.json({ ok: true });
});

// Profile & listening statistics
router.get('/stats', (_req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();

  const totals = db
    .prepare(
      `SELECT COUNT(*) AS total_plays, COALESCE(SUM(duration_played_ms), 0) AS total_ms
       FROM listening_history WHERE user_id = ?`
    )
    .get(userId) as { total_plays: number; total_ms: number };

  const favCount = (db.prepare(`SELECT COUNT(*) AS c FROM favorites WHERE user_id = ?`).get(userId) as { c: number }).c;
  const playlistCount = (
    db.prepare(`SELECT COUNT(*) AS c FROM playlists WHERE user_id = ? AND is_auto = 0`).get(userId) as { c: number }
  ).c;

  const topSongs = (
    db
      .prepare(
        `SELECT s.*, mp.display_name AS provider_name
         FROM songs s LEFT JOIN music_providers mp ON mp.id = s.provider_id
         WHERE s.play_count > 0 ORDER BY s.play_count DESC LIMIT 10`
      )
      .all() as Array<Record<string, unknown>>
  ).map(mapDbSongToProviderSong);

  const artistPlayCounts = new Map<string, number>();
  for (const s of topSongs) {
    for (const singer of s.singers) {
      artistPlayCounts.set(singer, (artistPlayCounts.get(singer) || 0) + (s.playCount || 0));
    }
  }
  const topArtists = Array.from(artistPlayCounts.entries())
    .sort((a, b) => b[1] - a[1])
    .slice(0, 8)
    .map(([name, plays]) => ({ name, plays }));

  res.json({
    totalPlays: totals.total_plays,
    totalListeningMinutes: Math.round(totals.total_ms / 60000),
    favoritesCount: favCount,
    customPlaylistsCount: playlistCount,
    topSongs,
    topArtists,
  });
});

router.delete('/history', (_req, res) => {
  const db = getDb();
  db.prepare(`DELETE FROM listening_history WHERE user_id = ?`).run(getOwnerUserId());
  res.json({ ok: true });
});

export default router;
