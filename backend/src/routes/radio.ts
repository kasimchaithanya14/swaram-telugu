import { Router } from 'express';
import { config } from '../config';
import { getDb } from '../db/database';
import { mapDbSongToProviderSong } from '../providers/adminLocal';
import { providerRegistry } from '../providers/registry';
import { fetchWithTimeout } from '../providers/types';

const router = Router();

interface RadioBrowserStation {
  stationuuid: string;
  name: string;
  url?: string;
  url_resolved?: string;
  homepage?: string;
  favicon?: string;
  tags?: string;
  countrycode?: string;
  codec?: string;
  bitrate?: number;
  votes?: number;
  clickcount?: number;
  lastcheckok?: number;
}

export interface LiveRadioStation {
  id: string;
  name: string;
  streamUrl: string;
  homepage: string | null;
  favicon: string | null;
  tags: string[];
  country: string;
  codec: string;
  bitrate: number;
  isLive: true;
  providerId: 'radio_browser';
}

const RADIO_MIRRORS = [
  'https://de1.api.radio-browser.info',
  'https://nl1.api.radio-browser.info',
  'https://at1.api.radio-browser.info',
];

let cachedStations: { at: number; stations: LiveRadioStation[] } | null = null;

async function fetchLiveTeluguStations(): Promise<LiveRadioStation[]> {
  if (cachedStations && Date.now() - cachedStations.at < 10 * 60_000) {
    return cachedStations.stations;
  }

  for (const mirror of RADIO_MIRRORS) {
    try {
      const url = new URL(`${mirror}/json/stations/search`);
      url.searchParams.set('language', 'telugu');
      url.searchParams.set('hidebroken', 'true');
      url.searchParams.set('order', 'clickcount');
      url.searchParams.set('reverse', 'true');
      url.searchParams.set('limit', '40');

      const res = await fetchWithTimeout(
        url.toString(),
        { headers: { 'User-Agent': config.musicBrainzUserAgent, Accept: 'application/json' } },
        7000
      );
      if (!res.ok) continue;

      const raw = (await res.json()) as RadioBrowserStation[];
      const seenUrls = new Set<string>();
      const stations: LiveRadioStation[] = [];

      for (const s of raw) {
        const streamUrl = (s.url_resolved || s.url || '').trim();
        // HTTPS only so web browsers never block mixed-content audio streams
        if (!streamUrl.startsWith('https://')) continue;
        // Skip HLS video muxes when pure MP3/AAC works everywhere cleanly
        if (streamUrl.endsWith('.m3u8')) continue;
        if (seenUrls.has(streamUrl)) continue;
        seenUrls.add(streamUrl);

        const cleanName = (s.name || 'Telugu Radio').trim();
        stations.push({
          id: `radio_${s.stationuuid}`,
          name: cleanName,
          streamUrl,
          homepage: s.homepage || null,
          favicon: s.favicon && s.favicon.startsWith('https://') ? s.favicon : null,
          tags: (s.tags || '')
            .split(',')
            .map((t) => t.trim())
            .filter(Boolean)
            .slice(0, 5),
          country: s.countrycode || 'IN',
          codec: (s.codec || 'MP3').toUpperCase(),
          bitrate: Number(s.bitrate || 0),
          isLive: true,
          providerId: 'radio_browser',
        });
      }

      // Sort highest-bitrate clean MP3 stations first
      stations.sort((a, b) => {
        const aMp3 = a.codec.includes('MP3') ? 1 : 0;
        const bMp3 = b.codec.includes('MP3') ? 1 : 0;
        if (aMp3 !== bMp3) return bMp3 - aMp3;
        return b.bitrate - a.bitrate;
      });

      if (stations.length > 0) {
        cachedStations = { at: Date.now(), stations };
        return stations;
      }
    } catch {
      // try next mirror
    }
  }

  return cachedStations?.stations || [];
}

/**
 * GET /api/radio/stations?tag=all|hits|90s|devotional|news
 * Returns real, live, 24/7 audio-only Telugu FM / online radio streams (no video, no API key needed).
 */
router.get('/stations', async (req, res) => {
  const tag = String(req.query.tag || '').trim().toLowerCase();
  const query = String(req.query.q || '').trim().toLowerCase();
  let stations = await fetchLiveTeluguStations();

  if (tag && tag !== 'all') {
    stations = stations.filter(
      (s) =>
        s.name.toLowerCase().includes(tag) ||
        s.tags.some((t) => t.toLowerCase().includes(tag))
    );
  }
  if (query) {
    stations = stations.filter(
      (s) =>
        s.name.toLowerCase().includes(query) ||
        s.tags.some((t) => t.toLowerCase().includes(query))
    );
  }

  res.json({
    source: 'Radio Browser (Open Public Radio Directory)',
    count: stations.length,
    stations,
  });
});

/**
 * POST /api/radio/session
 * Generates a personal continuous radio session based on a seed type:
 * song | singer | director | movie | genre | playlist.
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
        `SELECT s.title FROM playlist_songs ps
         JOIN songs s ON s.id = ps.song_id WHERE ps.playlist_id = ? LIMIT 3`
      )
      .all(seedValue) as Array<{ title: string }>;
    searchQuery = firstSongs.map((s) => s.title).join(' ') || 'telugu melody';
  }

  const localRes = await providerRegistry.searchAll(searchQuery, { limit }, false);
  const onlineRes = await providerRegistry.searchAll(searchQuery, { limit }, true);

  const localIds = new Set(localRes.songs.map((s) => s.id));
  const combined = [
    ...localRes.songs.map((s) => ({ ...s, recommendationSource: 'local_metadata' })),
    ...onlineRes.songs
      .filter((s) => !localIds.has(s.id))
      .map((s) => ({ ...s, recommendationSource: 'provider_catalog' })),
  ].slice(0, limit);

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

  const modeRank = (mode: string, providerId: string) =>
    mode === 'local_file' ? 5 : mode === 'full_stream' ? 4 : providerId === 'youtube_meta' ? 3 : mode === 'preview_30s' ? 2 : 1;
  combined.sort((a, b) => modeRank(b.playbackMode, b.providerId) - modeRank(a.playbackMode, a.providerId));

  res.json({
    sessionId: `radio_${Date.now()}`,
    seedType,
    seedValue,
    fullSongsCount: combined.filter(
      (s) => s.playbackMode === 'local_file' || s.playbackMode === 'full_stream' || s.providerId === 'youtube_meta'
    ).length,
    note: 'Full-length authorized tracks are queued first. Each track indicates local metadata vs provider catalog.',
    queue: combined.slice(0, limit),
  });
});

export default router;
