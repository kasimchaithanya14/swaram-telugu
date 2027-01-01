import crypto from 'node:crypto';
import { Router } from 'express';
import { getDb, nowIso } from '../db/database';
import { providerRegistry } from '../providers/registry';
import { SearchOptions } from '../providers/types';
import { getOwnerUserId } from '../services/seed';
import { upsertSongToDb } from './discover';

const router = Router();

const TRENDING_SEARCHES = [
  'Butta Bomma',
  'Naatu Naatu',
  'Samajavaragamana',
  'Srivalli',
  'Sita Ramam',
  'SP Balasubrahmanyam',
  'Sid Sriram',
  'Annamacharya Keerthanas',
  'Ilaiyaraaja Telugu',
  'Devi Sri Prasad',
  'MM Keeravani',
  'Ala Vaikunthapurramuloo',
];

router.get('/', async (req, res) => {
  const query = String(req.query.q || '').trim();
  const field = String(req.query.field || 'all') as SearchOptions['field'];
  const includeOnline = String(req.query.online || 'true') !== 'false';
  const fullOnly = String(req.query.fullOnly || 'false') === 'true';
  const limit = Math.min(Math.max(Number(req.query.limit || 25), 1), 50);

  if (!query) {
    res.json({ query: '', results: [], expandedQuery: null, providerBreakdown: {} });
    return;
  }

  const { songs, expandedQuery, providerBreakdown } = await providerRegistry.searchAll(
    query,
    { limit, field },
    includeOnline
  );

  // Cache returned authorized tracks
  for (const song of songs) {
    upsertSongToDb(song);
  }

  const filteredSongs = fullOnly
    ? songs.filter((s) => s.playbackMode === 'local_file' || s.playbackMode === 'full_stream')
    : songs;

  // Record search history
  const db = getDb();
  const userId = getOwnerUserId();
  db.prepare(
    `INSERT INTO search_history (id, user_id, query, result_count, searched_at) VALUES (?, ?, ?, ?, ?)`
  ).run(crypto.randomUUID(), userId, query, filteredSongs.length, nowIso());

  res.json({
    query,
    expandedQuery,
    providerBreakdown,
    fullOnly,
    fullSongsCount: songs.filter((s) => s.playbackMode === 'local_file' || s.playbackMode === 'full_stream').length,
    previewOnlyCount: songs.filter((s) => s.playbackMode === 'preview_30s').length,
    count: filteredSongs.length,
    results: filteredSongs,
  });
});

router.get('/suggestions', (req, res) => {
  const q = String(req.query.q || '').trim().toLowerCase();
  const db = getDb();
  const userId = getOwnerUserId();

  const recentRows = db
    .prepare(
      `SELECT query, MAX(searched_at) AS last_at
       FROM search_history
       WHERE user_id = ?
       GROUP BY query
       ORDER BY last_at DESC
       LIMIT 10`
    )
    .all(userId) as Array<{ query: string }>;

  const localTitles = db
    .prepare(`SELECT title, movie_name FROM songs WHERE is_available = 1 LIMIT 100`)
    .all() as Array<{ title: string; movie_name: string | null }>;

  const pool = new Set<string>([
    ...TRENDING_SEARCHES,
    ...recentRows.map((r) => r.query),
    ...localTitles.map((t) => t.title),
    ...localTitles.map((t) => t.movie_name || '').filter(Boolean),
  ]);

  const suggestions = q
    ? Array.from(pool).filter((item) => item.toLowerCase().includes(q)).slice(0, 12)
    : TRENDING_SEARCHES.slice(0, 10);

  res.json({
    suggestions,
    recent: recentRows.map((r) => r.query),
    trending: TRENDING_SEARCHES,
  });
});

router.delete('/history', (_req, res) => {
  const db = getDb();
  db.prepare(`DELETE FROM search_history WHERE user_id = ?`).run(getOwnerUserId());
  res.json({ ok: true });
});

export default router;
