import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { Router } from 'express';
import multer from 'multer';
import { config } from '../config';
import { getDb, nowIso } from '../db/database';
import { requireAdmin } from '../middleware/auth';
import { isSafeHttpUrl } from '../middleware/security';
import { mapDbSongToProviderSong } from '../providers/adminLocal';
import { fetchWithTimeout } from '../providers/types';
import { buildDedupKey } from '../services/dedup';
import { normalizePhonetic } from '../services/transliteration';

const router = Router();

// All admin routes strictly require authenticated admin JWT
router.use(requireAdmin);

const storage = multer.diskStorage({
  destination: (_req, file, cb) => {
    const sub = file.fieldname === 'artwork' ? 'artwork' : 'audio';
    const target = path.join(config.uploadDir, sub);
    fs.mkdirSync(target, { recursive: true });
    cb(null, target);
  },
  filename: (_req, file, cb) => {
    const ext = path.extname(file.originalname).replace(/[^a-zA-Z0-9.]/g, '').slice(0, 8) || '.bin';
    cb(null, `${Date.now()}_${crypto.randomUUID().slice(0, 8)}${ext}`);
  },
});

const upload = multer({
  storage,
  limits: { fileSize: 60 * 1024 * 1024 },
  fileFilter: (_req, file, cb) => {
    const allowedAudio = ['audio/mpeg', 'audio/mp4', 'audio/x-m4a', 'audio/flac', 'audio/ogg', 'audio/wav', 'audio/aac'];
    const allowedImg = ['image/jpeg', 'image/png', 'image/webp'];
    if (file.fieldname === 'audio' && allowedAudio.includes(file.mimetype)) return cb(null, true);
    if (file.fieldname === 'artwork' && allowedImg.includes(file.mimetype)) return cb(null, true);
    cb(new Error(`Unsupported file type: ${file.mimetype}`));
  },
});

router.get('/songs', (_req, res) => {
  const db = getDb();
  const rows = db
    .prepare(
      `SELECT s.*, mp.display_name AS provider_name
       FROM songs s LEFT JOIN music_providers mp ON mp.id = s.provider_id
       ORDER BY s.created_at DESC LIMIT 300`
    )
    .all() as Array<Record<string, unknown>>;
  res.json({ songs: rows.map(mapDbSongToProviderSong) });
});

router.post(
  '/songs',
  upload.fields([
    { name: 'audio', maxCount: 1 },
    { name: 'artwork', maxCount: 1 },
  ]),
  (req, res) => {
    const files = req.files as Record<string, Express.Multer.File[]> | undefined;
    const audioFile = files?.audio?.[0];
    const artFile = files?.artwork?.[0];

    const title = String(req.body?.title || '').trim();
    if (!title) {
      res.status(400).json({ error: 'Song title is required' });
      return;
    }
    if (!audioFile && !isSafeHttpUrl(req.body?.streamUrl)) {
      res.status(400).json({ error: 'Invalid stream URL. Only http:// and https:// URLs are permitted.' });
      return;
    }
    if (!artFile && !isSafeHttpUrl(req.body?.artworkUrl)) {
      res.status(400).json({ error: 'Invalid artwork URL. Only http:// and https:// URLs are permitted.' });
      return;
    }

    const singers = parseCsvList(req.body?.singers);
    const actors = parseCsvList(req.body?.actors);
    const moods = parseCsvList(req.body?.moods);
    const categoryIds = parseCsvList(req.body?.categoryIds);
    const movieName = req.body?.movieName ? String(req.body.movieName).trim() : null;
    const albumName = req.body?.albumName ? String(req.body.albumName).trim() : movieName;

    const streamUrl = audioFile
      ? `${config.publicBaseUrl}/uploads/audio/${audioFile.filename}`
      : req.body?.streamUrl
        ? String(req.body.streamUrl).trim()
        : null;

    const artworkUrl = artFile
      ? `${config.publicBaseUrl}/uploads/artwork/${artFile.filename}`
      : req.body?.artworkUrl
        ? String(req.body.artworkUrl).trim()
        : null;

    const isDownloadable = String(req.body?.isDownloadable ?? 'true') !== 'false' && Boolean(streamUrl);
    const id = `local_${crypto.randomUUID().slice(0, 12)}`;
    const now = nowIso();
    const dedupKey = buildDedupKey({
      title,
      movieName,
      albumName,
      singers,
      providerId: 'admin_local',
      externalId: id,
    });

    const db = getDb();
    db.prepare(
      `INSERT INTO songs (
        id, dedup_key, title, title_telugu, title_phonetic, movie_name, album_name,
        singers_json, music_director, lyricist, actors_json, duration_ms, release_year,
        language, genre, moods_json, artwork_url, provider_id, playback_mode, stream_url,
        download_url, is_downloadable, license_info, mime_type, file_size_bytes,
        lyrics_text, lyrics_telugu, lyrics_translit, lyrics_source, is_available, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'admin_local', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)`
    ).run(
      id,
      dedupKey,
      title,
      req.body?.titleTelugu || null,
      normalizePhonetic(title),
      movieName,
      albumName,
      JSON.stringify(singers),
      req.body?.musicDirector || null,
      req.body?.lyricist || null,
      JSON.stringify(actors),
      Number(req.body?.durationMs || 0),
      req.body?.releaseYear ? Number(req.body.releaseYear) : null,
      req.body?.language || 'Telugu',
      req.body?.genre || 'Telugu',
      JSON.stringify(moods),
      artworkUrl,
      audioFile ? 'local_file' : streamUrl ? 'full_stream' : 'external_only',
      streamUrl,
      isDownloadable ? streamUrl : null,
      isDownloadable ? 1 : 0,
      req.body?.licenseInfo || 'Authorized personal admin entry',
      audioFile?.mimetype || 'audio/mpeg',
      audioFile?.size || null,
      req.body?.lyricsText || null,
      req.body?.lyricsTelugu || null,
      req.body?.lyricsTranslit || null,
      req.body?.lyricsText || req.body?.lyricsTelugu ? 'Owner / Admin Entry' : null,
      now,
      now
    );

    const catStmt = db.prepare(
      `INSERT OR IGNORE INTO song_categories (song_id, category_id, sort_order) VALUES (?, ?, 0)`
    );
    for (const cid of categoryIds) {
      catStmt.run(id, cid);
    }

    res.status(201).json({ id, title, streamUrl, artworkUrl, isDownloadable });
  }
);

router.patch('/songs/:id', (req, res) => {
  const db = getDb();
  const existing = db.prepare(`SELECT id FROM songs WHERE id = ?`).get(req.params.id);
  if (!existing) {
    res.status(404).json({ error: 'Song not found' });
    return;
  }

  db.prepare(
    `UPDATE songs
     SET title = COALESCE(?, title),
         title_telugu = COALESCE(?, title_telugu),
         movie_name = COALESCE(?, movie_name),
         album_name = COALESCE(?, album_name),
         music_director = COALESCE(?, music_director),
         lyricist = COALESCE(?, lyricist),
         genre = COALESCE(?, genre),
         stream_url = COALESCE(?, stream_url),
         artwork_url = COALESCE(?, artwork_url),
         is_downloadable = COALESCE(?, is_downloadable),
         is_available = COALESCE(?, is_available),
         lyrics_text = COALESCE(?, lyrics_text),
         lyrics_telugu = COALESCE(?, lyrics_telugu),
         updated_at = ?
     WHERE id = ?`
  ).run(
    req.body?.title ?? null,
    req.body?.titleTelugu ?? null,
    req.body?.movieName ?? null,
    req.body?.albumName ?? null,
    req.body?.musicDirector ?? null,
    req.body?.lyricist ?? null,
    req.body?.genre ?? null,
    req.body?.streamUrl ?? null,
    req.body?.artworkUrl ?? null,
    req.body?.isDownloadable !== undefined ? (req.body.isDownloadable ? 1 : 0) : null,
    req.body?.isAvailable !== undefined ? (req.body.isAvailable ? 1 : 0) : null,
    req.body?.lyricsText ?? null,
    req.body?.lyricsTelugu ?? null,
    nowIso(),
    req.params.id
  );
  res.json({ ok: true });
});

router.delete('/songs/:id', (req, res) => {
  const db = getDb();
  db.prepare(`DELETE FROM songs WHERE id = ?`).run(req.params.id);
  res.json({ ok: true });
});

router.post('/categories', (req, res) => {
  const title = String(req.body?.title || '').trim();
  if (!title) {
    res.status(400).json({ error: 'Category title is required' });
    return;
  }
  const id = title.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '');
  const db = getDb();
  db.prepare(
    `INSERT INTO music_categories (id, title, title_telugu, category_type, accent_color, search_query, sort_order, created_at)
     VALUES (?, ?, ?, ?, ?, ?, 99, ?)
     ON CONFLICT(id) DO UPDATE SET title = excluded.title, search_query = excluded.search_query`
  ).run(
    id,
    title,
    req.body?.titleTelugu || null,
    req.body?.categoryType || 'section',
    req.body?.accentColor || '#E86A33',
    req.body?.searchQuery || title,
    nowIso()
  );
  res.status(201).json({ id, title });
});

router.patch('/providers/:id', (req, res) => {
  const db = getDb();
  const isEnabled = req.body?.isEnabled ? 1 : 0;
  db.prepare(`UPDATE music_providers SET is_enabled = ?, updated_at = ? WHERE id = ?`).run(
    isEnabled,
    nowIso(),
    req.params.id
  );
  res.json({ ok: true, id: req.params.id, isEnabled: Boolean(isEnabled) });
});

/**
 * Bulk-imports legally owned local audio files (MP3/M4A/FLAC/OGG/WAV/AAC)
 * from a specified server folder directly into SWARAA as full-length playable tracks.
 */
router.post('/import-folder', (req, res) => {
  const rawFolder = String(req.body?.folderPath || '').trim();
  const folderPath = path.resolve(rawFolder);
  const blockedPrefixes = ['c:\\windows', 'c:\\program files', 'c:\\program files (x86)', '/etc', '/bin', '/usr', '/system'];
  if (
    !rawFolder ||
    blockedPrefixes.some((p) => folderPath.toLowerCase().startsWith(p)) ||
    !fs.existsSync(folderPath) ||
    !fs.statSync(folderPath).isDirectory()
  ) {
    res.status(400).json({ error: 'Provide a valid non-system music folder path on the server machine.' });
    return;
  }
  const destDir = path.join(config.uploadDir, 'audio');
  fs.mkdirSync(destDir, { recursive: true });
  const allowedExt = new Set(['.mp3', '.m4a', '.flac', '.ogg', '.wav', '.aac']);
  const entries = fs.readdirSync(folderPath);
  const db = getDb();
  const now = nowIso();
  const imported: Array<{ id: string; title: string; format: string; sizeBytes: number }> = [];

  for (const name of entries) {
    const ext = path.extname(name).toLowerCase();
    if (!allowedExt.has(ext)) continue;
    const srcFile = path.join(folderPath, name);
    const stat = fs.statSync(srcFile);
    if (!stat.isFile() || stat.size === 0) continue;

    const safeFile = `${Date.now()}_${crypto.randomUUID().slice(0, 8)}${ext}`;
    fs.copyFileSync(srcFile, path.join(destDir, safeFile));

    const cleanTitle = path.basename(name, ext).replace(/[_-]+/g, ' ').replace(/\s+/g, ' ').trim();
    const id = `local_${crypto.randomUUID().slice(0, 12)}`;
    const streamUrl = `${config.publicBaseUrl}/uploads/audio/${safeFile}`;
    const format = ext.slice(1);
    const isLossless = format === 'flac' || format === 'wav';
    const qualityStreams = {
      [isLossless ? 'lossless' : 'high']: {
        url: streamUrl,
        format,
        sizeBytes: stat.size,
        label: isLossless ? `${format.toUpperCase()} Lossless` : `${format.toUpperCase()} Original`,
      },
    };
    const dedupKey = buildDedupKey({
      title: cleanTitle,
      providerId: 'admin_local',
      externalId: id,
    });

    db.prepare(
      `INSERT OR IGNORE INTO songs (
        id, dedup_key, title, title_phonetic, album_name, singers_json, duration_ms,
        language, genre, artwork_url, provider_id, playback_mode, stream_url,
        download_url, quality_urls_json, is_downloadable, license_info, mime_type,
        file_size_bytes, is_available, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, '["Personal Library"]', 0, 'Telugu', 'Personal Collection', NULL, 'admin_local', 'local_file', ?, ?, ?, 1, 'Owner-imported personal full-length file', ?, ?, 1, ?, ?)`
    ).run(
      id,
      dedupKey,
      cleanTitle,
      normalizePhonetic(cleanTitle),
      path.basename(folderPath),
      streamUrl,
      streamUrl,
      JSON.stringify(qualityStreams),
      format === 'flac' ? 'audio/flac' : format === 'm4a' ? 'audio/mp4' : format === 'ogg' ? 'audio/ogg' : format === 'wav' ? 'audio/wav' : 'audio/mpeg',
      stat.size,
      now,
      now
    );

    imported.push({ id, title: cleanTitle, format, sizeBytes: stat.size });
  }

  res.json({ importedCount: imported.length, imported });
});

router.post('/check-availability', async (_req, res) => {
  const db = getDb();
  const rows = db
    .prepare(`SELECT id, title, stream_url FROM songs WHERE stream_url IS NOT NULL LIMIT 30`)
    .all() as Array<{ id: string; title: string; stream_url: string }>;

  const results: Array<{ id: string; title: string; ok: boolean; status?: number }> = [];
  for (const r of rows) {
    try {
      const resp = await fetchWithTimeout(r.stream_url, { method: 'HEAD' }, 5000);
      const ok = resp.ok || resp.status === 206 || resp.status === 405;
      db.prepare(`UPDATE songs SET is_available = ?, last_checked_at = ? WHERE id = ?`).run(
        ok ? 1 : 0,
        nowIso(),
        r.id
      );
      results.push({ id: r.id, title: r.title, ok, status: resp.status });
    } catch {
      db.prepare(`UPDATE songs SET is_available = 0, last_checked_at = ? WHERE id = ?`).run(nowIso(), r.id);
      results.push({ id: r.id, title: r.title, ok: false });
    }
  }
  res.json({ checked: results.length, unavailable: results.filter((r) => !r.ok).length, results });
});

function parseCsvList(input: unknown): string[] {
  if (Array.isArray(input)) return input.map(String).map((s) => s.trim()).filter(Boolean);
  if (typeof input === 'string' && input.trim()) {
    return input.split(',').map((s) => s.trim()).filter(Boolean);
  }
  return [];
}

export default router;
