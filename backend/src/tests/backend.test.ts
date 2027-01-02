import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import http from 'node:http';
import { closeDatabase, initDatabase } from '../db/database';
import { createApp } from '../index';
import { buildDedupKey, deduplicateSongs } from '../services/dedup';
import { seedDatabase } from '../services/seed';
import { expandSearchQuery, normalizePhonetic, teluguToLatin } from '../services/transliteration';
import { config } from '../config';

let server: http.Server;
let baseUrl = '';
let adminToken = '';

before(async () => {
  initDatabase(':memory:');
  seedDatabase();
  const app = createApp();
  server = http.createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', () => resolve()));
  const addr = server.address() as { port: number };
  baseUrl = `http://127.0.0.1:${addr.port}`;
});

after(async () => {
  await new Promise<void>((resolve) => server.close(() => resolve()));
  closeDatabase();
});

describe('Telugu Transliteration & Search Expansion', () => {
  it('transliterates Telugu script to Latin phonetics', () => {
    const out = teluguToLatin('బుట్ట బొమ్మ');
    assert.ok(out.toLowerCase().includes('but'));
    assert.ok(out.toLowerCase().includes('bom'));
  });

  it('matches "Butta Bomma" and "బుట్ట బొమ్మ" to the same expanded query', () => {
    const te = expandSearchQuery('బుట్ట బొమ్మ');
    const en = expandSearchQuery('Butta Bomma');
    assert.equal(te.isTelugu, true);
    assert.equal(en.isTelugu, false);
    assert.equal(te.normalized, en.normalized);
    assert.ok(en.aliases.includes('బుట్ట బొమ్మ'));
  });

  it('normalizes spelling variants consistently', () => {
    assert.equal(normalizePhonetic('Naatu Naatu'), normalizePhonetic('Natu Natu'));
    assert.equal(normalizePhonetic('Baahubali'), normalizePhonetic('Bahubali'));
  });
});

describe('Cross-Provider Deduplication', () => {
  it('produces identical dedup keys for same song across providers and keeps higher playback mode', () => {
    const k1 = buildDedupKey({
      title: 'Butta Bomma',
      movieName: 'Ala Vaikunthapurramuloo',
      singers: ['Armaan Malik'],
      providerId: 'itunes',
    });
    const k2 = buildDedupKey({
      title: 'బుట్ట బొమ్మ',
      movieName: 'Ala Vaikunthapurramuloo',
      singers: ['Armaan Malik'],
      providerId: 'admin_local',
    });
    assert.ok(k1.length === 20);
    assert.ok(k2.length === 20);

    const deduped = deduplicateSongs([
      { dedupKey: k1, playbackMode: 'preview_30s', isDownloadable: false, artworkUrl: 'http://art' },
      { dedupKey: k1, playbackMode: 'local_file', isDownloadable: true, artworkUrl: null },
    ]);
    assert.equal(deduped.length, 1);
    assert.equal(deduped[0].playbackMode, 'local_file');
    assert.equal(deduped[0].isDownloadable, true);
    assert.equal(deduped[0].artworkUrl, 'http://art');
  });
});

describe('RAAGA API Server End-to-End', () => {
  it('GET /health returns ok', async () => {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.status, 200);
    const body = (await res.json()) as { status: string; appName: string };
    assert.equal(body.status, 'ok');
    assert.equal(body.appName, config.appName);
  });

  it('GET /api/discover/home returns all seeded categories and providers', async () => {
    const res = await fetch(`${baseUrl}/api/discover/home`);
    assert.equal(res.status, 200);
    const body = (await res.json()) as {
      sections: unknown[];
      topSingers: unknown[];
      musicDirectors: unknown[];
      providers: Array<{ id: string }>;
    };
    assert.ok(body.sections.length >= 16);
    assert.ok(body.topSingers.length >= 4);
    assert.ok(body.musicDirectors.length >= 4);
    assert.ok(body.providers.some((p) => p.id === 'itunes'));
    assert.ok(body.providers.some((p) => p.id === 'internet_archive'));
    assert.ok(body.providers.some((p) => p.id === 'youtube_meta'));
  });

  it('POST /api/admin/songs rejects unauthenticated calls', async () => {
    const res = await fetch(`${baseUrl}/api/admin/songs`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ title: 'Unauthorized Track' }),
    });
    assert.equal(res.status, 401);
  });

  it('Logs in as owner/admin, adds a Telugu song, searches it in Telugu script, favorites & playlists it', async () => {
    // Login
    const loginRes = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: config.ownerUsername, password: config.ownerPassword }),
    });
    assert.equal(loginRes.status, 200);
    const loginBody = (await loginRes.json()) as { token: string; user: { role: string } };
    assert.equal(loginBody.user.role, 'admin');
    adminToken = loginBody.token;

    // Create song via Admin
    const addRes = await fetch(`${baseUrl}/api/admin/songs`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({
        title: 'Butta Bomma',
        titleTelugu: 'బుట్ట బొమ్మ',
        movieName: 'Ala Vaikunthapurramuloo',
        singers: 'Armaan Malik',
        musicDirector: 'S. Thaman',
        releaseYear: 2020,
        streamUrl: 'https://example.com/authorized-sample.mp3',
        isDownloadable: true,
        categoryIds: 'trending,romantic',
        lyricsTelugu: 'బుట్ట బొమ్మ బుట్ట బొమ్మ నన్ను సుట్టుకుంటివే',
      }),
    });
    assert.equal(addRes.status, 201);
    const created = (await addRes.json()) as { id: string };

    // Search locally using Telugu script (online=false for deterministic unit test)
    const searchRes = await fetch(
      `${baseUrl}/api/search?q=${encodeURIComponent('బుట్ట బొమ్మ')}&online=false`
    );
    assert.equal(searchRes.status, 200);
    const searchBody = (await searchRes.json()) as { results: Array<{ id: string; title: string }> };
    assert.ok(searchBody.results.some((s) => s.id === created.id));

    // Search locally using English transliteration
    const enSearchRes = await fetch(`${baseUrl}/api/search?q=Butta+Bomma&online=false`);
    const enSearchBody = (await enSearchRes.json()) as { results: Array<{ id: string }> };
    assert.ok(enSearchBody.results.some((s) => s.id === created.id));

    // Lyrics endpoint returns admin Telugu lyrics
    const lyricsRes = await fetch(`${baseUrl}/api/songs/${created.id}/lyrics`);
    const lyricsBody = (await lyricsRes.json()) as { available: boolean; lyricsTelugu: string };
    assert.equal(lyricsBody.available, true);
    assert.ok(lyricsBody.lyricsTelugu.includes('బుట్ట బొమ్మ'));

    // Favorite & record play
    assert.equal((await fetch(`${baseUrl}/api/library/favorites/${created.id}`, { method: 'POST' })).status, 200);
    assert.equal(
      (
        await fetch(`${baseUrl}/api/songs/${created.id}/play`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ durationPlayedMs: 120000, completed: true }),
        })
      ).status,
      200
    );

    // Create custom playlist, add song, reorder, verify
    const plRes = await fetch(`${baseUrl}/api/library/playlists`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: 'Late Night Telugu', description: 'Soulful favorites' }),
    });
    assert.equal(plRes.status, 201);
    const pl = (await plRes.json()) as { id: string };
    assert.equal(
      (
        await fetch(`${baseUrl}/api/library/playlists/${pl.id}/songs`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ songId: created.id }),
        })
      ).status,
      200
    );

    const plDetail = (await (await fetch(`${baseUrl}/api/library/playlists/${pl.id}`)).json()) as {
      songs: Array<{ id: string }>;
    };
    assert.equal(plDetail.songs.length, 1);

    // Stats reflect play & favorite
    const stats = (await (await fetch(`${baseUrl}/api/library/stats`)).json()) as {
      totalPlays: number;
      favoritesCount: number;
      customPlaylistsCount: number;
    };
    assert.equal(stats.totalPlays, 1);
    assert.equal(stats.favoritesCount, 1);
    assert.equal(stats.customPlaylistsCount, 1);

    // fullOnly=true returns full-length tracks and excludes previews/external_only
    const fullOnlyRes = await (
      await fetch(`${baseUrl}/api/search?q=Butta+Bomma&online=false&fullOnly=true`)
    ).json() as { fullOnly: boolean; results: Array<{ playbackMode: string }> };
    assert.equal(fullOnlyRes.fullOnly, true);
    assert.ok(fullOnlyRes.results.length >= 1);
    assert.ok(fullOnlyRes.results.every((s) => s.playbackMode === 'full_stream' || s.playbackMode === 'local_file'));
  });

  it('Returns live radio stations endpoint response structure', async () => {
    const res = await fetch(`${baseUrl}/api/radio/stations`);
    assert.equal(res.status, 200);
    const body = (await res.json()) as { source: string; count: number; stations: unknown[] };
    assert.ok(Array.isArray(body.stations));
    assert.equal(body.count, body.stations.length);
  });

  it('Serves official YouTube embed status and safe embed player HTML', async () => {
    const status = (await (await fetch(`${baseUrl}/api/youtube/status`)).json()) as {
      configured: boolean;
      embedMode: string;
    };
    assert.equal(status.embedMode, 'official_iframe');

    const bad = await fetch(`${baseUrl}/api/youtube/embed?v=invalid`);
    assert.equal(bad.status, 400);

    const ok = await fetch(`${baseUrl}/api/youtube/embed?v=dQw4w9WgXcQ&title=Test+Song&artist=Test+Artist`);
    assert.equal(ok.status, 200);
    const html = await ok.text();
    assert.ok(html.includes('https://www.youtube.com/embed/dQw4w9WgXcQ'));
    assert.ok(html.includes('SWARAA'));
  });

  it('Reports Spotify status and cleans up non-movie filler tracks', async () => {
    const status = (await (await fetch(`${baseUrl}/api/spotify/status`)).json()) as {
      connected: boolean;
      redirectUri: string;
    };
    assert.equal(typeof status.connected, 'boolean');
    assert.ok(status.redirectUri.includes('/api/spotify/callback'));

    const cleanup = (await (
      await fetch(`${baseUrl}/api/spotify/cleanup-filler`, { method: 'POST' })
    ).json()) as { ok: boolean; internetArchiveDisabled: boolean };
    assert.equal(cleanup.ok, true);
    assert.equal(cleanup.internetArchiveDisabled, true);
  });

  it('Applies security headers and hides x-powered-by', async () => {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(res.headers.get('x-frame-options'), 'SAMEORIGIN');
    assert.equal(res.headers.get('referrer-policy'), 'strict-origin-when-cross-origin');
    assert.equal(res.headers.get('x-powered-by'), null);
  });

  it('Escapes reflected HTML on Spotify callback error parameter', async () => {
    const res = await fetch(`${baseUrl}/api/spotify/callback?error=${encodeURIComponent('<script>alert(1)</script>')}`);
    assert.equal(res.status, 400);
    const body = await res.text();
    assert.ok(!body.includes('<script>'));
    assert.ok(body.includes('&lt;script&gt;'));
  });

  it('Rejects unsafe javascript: URLs in admin song creation', async () => {
    const res = await fetch(`${baseUrl}/api/admin/songs`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({
        title: 'Unsafe URL Test',
        streamUrl: 'javascript:alert(1)',
      }),
    });
    assert.equal(res.status, 400);
  });

  it('Rejects system directories on admin bulk folder import', async () => {
    const res = await fetch(`${baseUrl}/api/admin/import-folder`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({ folderPath: 'C:\\Windows\\System32' }),
    });
    assert.equal(res.status, 400);
  });

  it('Updates and backs up settings including very_high quality', async () => {
    const putRes = await fetch(`${baseUrl}/api/settings`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ settings: { audioQuality: 'very_high', downloadQuality: 'lossless', themeMode: 'dark' } }),
    });
    assert.equal(putRes.status, 200);
    const getSettings = (await (await fetch(`${baseUrl}/api/settings`)).json()) as {
      settings: { appName: string; audioQuality: string; downloadQuality: string };
    };
    assert.equal(getSettings.settings.appName, 'SWARAA');
    assert.equal(getSettings.settings.audioQuality, 'very_high');
    assert.equal(getSettings.settings.downloadQuality, 'lossless');
    const backup = (await (await fetch(`${baseUrl}/api/settings/backup`)).json()) as { version: number };
    assert.equal(backup.version, 1);
  });
});
