import { Router } from 'express';
import { getDb, nowIso, parseJson } from '../db/database';
import { DEFAULT_SETTINGS, getOwnerUserId } from '../services/seed';

const router = Router();

router.get('/', (_req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const rows = db
    .prepare(`SELECT key, value_json FROM app_settings WHERE user_id = ?`)
    .all(userId) as Array<{ key: string; value_json: string }>;

  const settings: Record<string, unknown> = { ...DEFAULT_SETTINGS };
  for (const r of rows) {
    settings[r.key] = parseJson(r.value_json, settings[r.key]);
  }
  res.json({ settings });
});

router.put('/', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const updates = req.body?.settings as Record<string, unknown> | undefined;
  if (!updates || typeof updates !== 'object') {
    res.status(400).json({ error: 'settings object is required' });
    return;
  }
  const stmt = db.prepare(
    `INSERT INTO app_settings (user_id, key, value_json, updated_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(user_id, key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`
  );
  const now = nowIso();
  for (const [k, v] of Object.entries(updates)) {
    stmt.run(userId, k, JSON.stringify(v), now);
  }
  res.json({ ok: true });
});

router.get('/backup', (_req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  res.json({
    exportedAt: nowIso(),
    version: 1,
    settings: db.prepare(`SELECT key, value_json FROM app_settings WHERE user_id = ?`).all(userId),
    playlists: db.prepare(`SELECT * FROM playlists WHERE user_id = ? AND is_auto = 0`).all(userId),
    playlistSongs: db.prepare(`SELECT * FROM playlist_songs`).all(),
    favorites: db.prepare(`SELECT * FROM favorites WHERE user_id = ?`).all(userId),
  });
});

router.post('/restore', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const backup = req.body as {
    settings?: Array<{ key: string; value_json: string }>;
    playlists?: Array<Record<string, unknown>>;
    favorites?: Array<{ song_id: string; created_at?: string }>;
  };
  const now = nowIso();

  if (Array.isArray(backup.settings)) {
    const stmt = db.prepare(
      `INSERT INTO app_settings (user_id, key, value_json, updated_at) VALUES (?, ?, ?, ?)
       ON CONFLICT(user_id, key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`
    );
    for (const s of backup.settings) {
      stmt.run(userId, s.key, s.value_json, now);
    }
  }
  if (Array.isArray(backup.favorites)) {
    const stmt = db.prepare(
      `INSERT OR IGNORE INTO favorites (user_id, song_id, created_at) VALUES (?, ?, ?)`
    );
    for (const f of backup.favorites) {
      stmt.run(userId, f.song_id, f.created_at || now);
    }
  }
  res.json({ ok: true, restoredAt: now });
});

export default router;
