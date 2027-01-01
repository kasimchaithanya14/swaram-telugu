import { Router } from 'express';
import { getDb, nowIso, parseJson } from '../db/database';
import { mapDbSongToProviderSong } from '../providers/adminLocal';
import { fetchAuthorizedLyrics } from '../providers/lrclib';
import { searchMusicBrainzMetadata } from '../providers/musicbrainz';
import { providerRegistry } from '../providers/registry';
import { getOwnerUserId } from '../services/seed';

const router = Router();

router.get('/:id', async (req, res) => {
  const db = getDb();
  const row = db
    .prepare(
      `SELECT s.*, mp.display_name AS provider_name
       FROM songs s
       LEFT JOIN music_providers mp ON mp.id = s.provider_id
       WHERE s.id = ?`
    )
    .get(req.params.id) as Record<string, unknown> | undefined;

  if (!row) {
    res.status(404).json({ error: 'Song not found' });
    return;
  }

  const userId = getOwnerUserId();
  const fav = db
    .prepare(`SELECT 1 FROM favorites WHERE user_id = ? AND song_id = ?`)
    .get(userId, req.params.id);

  res.json({
    ...mapDbSongToProviderSong(row),
    isFavorite: Boolean(fav),
  });
});

router.get('/:id/lyrics', async (req, res) => {
  const db = getDb();
  const row = db
    .prepare(`SELECT * FROM songs WHERE id = ?`)
    .get(req.params.id) as Record<string, unknown> | undefined;

  if (!row) {
    res.status(404).json({ error: 'Song not found' });
    return;
  }

  const song = mapDbSongToProviderSong(row);

  // Admin / authorized local lyrics always come first
  if (song.lyricsText || song.lyricsTelugu || song.lyricsSyncedLrc) {
    res.json({
      available: true,
      songId: song.id,
      title: song.title,
      lyricsText: song.lyricsText,
      lyricsTelugu: song.lyricsTelugu,
      lyricsTranslit: song.lyricsTranslit,
      lyricsSyncedLrc: song.lyricsSyncedLrc,
      source: song.lyricsSource || 'Authorized Local Entry',
      isSynchronized: Boolean(song.lyricsSyncedLrc),
    });
    return;
  }

  // Optional opt-in authorized provider
  const external = await fetchAuthorizedLyrics(song.title, song.singers[0] || '');
  if (external) {
    res.json({
      available: true,
      songId: song.id,
      title: song.title,
      lyricsText: external.plainLyrics,
      lyricsTelugu: null,
      lyricsTranslit: null,
      lyricsSyncedLrc: external.syncedLyricsLrc,
      source: external.source,
      isSynchronized: Boolean(external.syncedLyricsLrc),
      notice: external.notice,
    });
    return;
  }

  res.json({
    available: false,
    songId: song.id,
    title: song.title,
    lyricsText: null,
    lyricsTelugu: null,
    lyricsTranslit: null,
    lyricsSyncedLrc: null,
    source: null,
    isSynchronized: false,
    notice:
      'Authorized lyrics are not available for this track. SWARAM never scrapes copyrighted lyrics. You can add licensed/personal lyrics via Admin or enable opt-in LRCLIB in backend/.env.',
  });
});

router.get('/:id/metadata', async (req, res) => {
  const db = getDb();
  const row = db
    .prepare(`SELECT * FROM songs WHERE id = ?`)
    .get(req.params.id) as Record<string, unknown> | undefined;
  if (!row) {
    res.status(404).json({ error: 'Song not found' });
    return;
  }
  const song = mapDbSongToProviderSong(row);
  const mbMatches = await searchMusicBrainzMetadata(`${song.title} ${song.singers[0] || ''}`.trim(), 3);
  res.json({ songId: song.id, musicBrainz: mbMatches });
});

router.post('/:id/play', (req, res) => {
  const db = getDb();
  const userId = getOwnerUserId();
  const song = db.prepare(`SELECT id FROM songs WHERE id = ?`).get(req.params.id);
  if (!song) {
    res.status(404).json({ error: 'Song not found' });
    return;
  }
  const durationPlayedMs = Math.max(0, Number(req.body?.durationPlayedMs || 0));
  const completed = req.body?.completed ? 1 : 0;
  const sourceContext = String(req.body?.sourceContext || 'app');

  db.prepare(
    `UPDATE songs SET play_count = play_count + 1, updated_at = ? WHERE id = ?`
  ).run(nowIso(), req.params.id);

  db.prepare(
    `INSERT INTO listening_history (id, user_id, song_id, played_at, duration_played_ms, completed, source_context)
     VALUES (?, ?, ?, ?, ?, ?, ?)`
  ).run(`hist_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`, userId, req.params.id, nowIso(), durationPlayedMs, completed, sourceContext);

  res.json({ ok: true });
});

router.get('/artist/:name', async (req, res) => {
  const name = decodeURIComponent(req.params.name).trim();
  const db = getDb();
  const artistRow = db
    .prepare(`SELECT * FROM artists WHERE lower(name) LIKE ? LIMIT 1`)
    .get(`%${name.toLowerCase()}%`) as Record<string, unknown> | undefined;

  const { songs } = await providerRegistry.searchAll(name, { limit: 20, field: 'all' }, true);

  res.json({
    artist: artistRow
      ? {
          id: artistRow.id,
          name: artistRow.name,
          nameTelugu: artistRow.name_telugu,
          roles: parseJson<string[]>(artistRow.roles_json, []),
          imageUrl: artistRow.image_url,
          biography: artistRow.biography,
          isFavorite: Boolean(artistRow.is_favorite),
        }
      : {
          id: `art_dyn_${name.toLowerCase().replace(/[^a-z0-9]/g, '')}`,
          name,
          roles: ['singer'],
          isFavorite: false,
        },
    songs,
    albums: Array.from(
      new Map(
        songs
          .filter((s) => s.albumName || s.movieName)
          .map((s) => [
            s.movieName || s.albumName,
            {
              title: s.albumName || s.movieName,
              movieName: s.movieName || s.albumName,
              artworkUrl: s.artworkUrl,
              releaseYear: s.releaseYear,
              musicDirector: s.musicDirector,
            },
          ])
      ).values()
    ),
  });
});

router.get('/album/:title', async (req, res) => {
  const title = decodeURIComponent(req.params.title).trim();
  const { songs } = await providerRegistry.searchAll(title, { limit: 25, field: 'album' }, true);
  const first = songs[0];
  res.json({
    album: {
      title,
      movieName: first?.movieName || title,
      artworkUrl: first?.artworkUrl || null,
      releaseYear: first?.releaseYear || null,
      musicDirector: first?.musicDirector || null,
      singers: Array.from(new Set(songs.flatMap((s) => s.singers))),
    },
    songs,
  });
});

export default router;
