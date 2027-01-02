import crypto from 'node:crypto';
import { Router } from 'express';
import { config } from '../config';
import { getDb, nowIso } from '../db/database';
import { escapeHtml } from '../middleware/security';
import {
  clearSpotifyAuth,
  getStoredSpotifyAuth,
  getValidSpotifyAccessToken,
  hasDistinctSpotifySecret,
  mapSpotifyTrack,
  saveSpotifyAuth,
} from '../providers/spotify';
import { fetchWithTimeout } from '../providers/types';

const router = Router();
// Stores state -> optional PKCE code_verifier for secret-less OAuth 2.0 PKCE
const pendingStates = new Map<string, string | null>();

const SPOTIFY_SCOPES = [
  'streaming',
  'user-read-email',
  'user-read-private',
  'user-library-read',
  'playlist-read-private',
  'playlist-read-collaborative',
  'user-read-playback-state',
  'user-modify-playback-state',
  'user-read-currently-playing',
].join(' ');

router.get('/status', (_req, res) => {
  const auth = getStoredSpotifyAuth();
  const configured = Boolean(config.spotifyClientId);
  res.json({
    credentialsConfigured: configured,
    authMode: hasDistinctSpotifySecret() ? 'client_secret' : 'pkce',
    redirectUri: config.spotifyRedirectUri,
    connected: Boolean(auth),
    displayName: auth?.displayName || null,
    email: auth?.email || null,
    product: auth?.product || null,
    isPremium: auth?.product === 'premium',
  });
});

// Initiates official Spotify OAuth 2.0 Authorization Code flow (auto-uses PKCE when no Client Secret is set!)
router.get('/login', (_req, res) => {
  if (!config.spotifyClientId) {
    res.status(400).json({
      error:
        'SPOTIFY_CLIENT_ID is not configured yet. Add it in backend/.env and restart the server.',
      redirectUri: config.spotifyRedirectUri,
      dashboardUrl: 'https://developer.spotify.com/dashboard',
    });
    return;
  }
  const state = crypto.randomBytes(16).toString('hex');
  const useSecret = hasDistinctSpotifySecret();
  const verifier = useSecret ? null : crypto.randomBytes(48).toString('base64url');
  pendingStates.set(state, verifier);
  setTimeout(() => pendingStates.delete(state), 10 * 60_000);

  const authUrl = new URL('https://accounts.spotify.com/authorize');
  authUrl.searchParams.set('response_type', 'code');
  authUrl.searchParams.set('client_id', config.spotifyClientId);
  authUrl.searchParams.set('scope', SPOTIFY_SCOPES);
  authUrl.searchParams.set('redirect_uri', config.spotifyRedirectUri);
  authUrl.searchParams.set('state', state);
  authUrl.searchParams.set('show_dialog', 'true');
  if (verifier) {
    const challenge = crypto.createHash('sha256').update(verifier).digest('base64url');
    authUrl.searchParams.set('code_challenge_method', 'S256');
    authUrl.searchParams.set('code_challenge', challenge);
  }

  res.redirect(authUrl.toString());
});

router.get('/callback', async (req, res) => {
  const code = String(req.query.code || '');
  const state = String(req.query.state || '');
  const err = String(req.query.error || '');

  if (err) {
    res.status(400).send(`<h2>Spotify connection cancelled: ${escapeHtml(err)}</h2><p><a href="/">Back to SWARAA</a></p>`);
    return;
  }
  if (!code || !pendingStates.has(state)) {
    res.status(400).send('<h2>Invalid or expired Spotify login state.</h2><p><a href="/">Back to SWARAA</a></p>');
    return;
  }
  const verifier = pendingStates.get(state) || null;
  pendingStates.delete(state);

  try {
    const headers: Record<string, string> = {
      'Content-Type': 'application/x-www-form-urlencoded',
    };
    const body = new URLSearchParams({
      grant_type: 'authorization_code',
      code,
      redirect_uri: config.spotifyRedirectUri,
    });
    if (verifier) {
      // Official OAuth 2.0 PKCE token exchange (no Client Secret needed!)
      body.set('client_id', config.spotifyClientId);
      body.set('code_verifier', verifier);
    } else {
      const basic = Buffer.from(`${config.spotifyClientId}:${config.spotifyClientSecret}`).toString('base64');
      headers.Authorization = `Basic ${basic}`;
    }

    const tokenRes = await fetchWithTimeout('https://accounts.spotify.com/api/token', {
      method: 'POST',
      headers,
      body: body.toString(),
    });

    if (!tokenRes.ok) {
      const txt = await tokenRes.text();
      res.status(502).send(`<h2>Spotify token exchange failed</h2><pre>${escapeHtml(txt)}</pre><a href="/">Back to SWARAA</a>`);
      return;
    }

    const tokenData = (await tokenRes.json()) as {
      access_token: string;
      refresh_token: string;
      expires_in: number;
      scope?: string;
    };

    // Fetch profile to detect Premium status for Web Playback SDK
    const meRes = await fetchWithTimeout('https://api.spotify.com/v1/me', {
      headers: { Authorization: `Bearer ${tokenData.access_token}` },
    });
    const me = meRes.ok
      ? ((await meRes.json()) as { display_name?: string; email?: string; product?: string; country?: string })
      : {};

    saveSpotifyAuth({
      accessToken: tokenData.access_token,
      refreshToken: tokenData.refresh_token,
      expiresAt: Date.now() + (tokenData.expires_in || 3600) * 1000,
      scope: tokenData.scope,
      displayName: me.display_name || 'Spotify Listener',
      email: me.email,
      product: me.product || 'free',
      country: me.country,
    });

    // Redirect cleanly back to SWARAA
    res.redirect(`${config.publicBaseUrl}/?spotify=connected`);
  } catch (e) {
    res.status(500).send(`<h2>Spotify connection error</h2><pre>${escapeHtml(String(e))}</pre><a href="/">Back to SWARAA</a>`);
  }
});

// Supplies short-lived user access token to the official Spotify Web Playback SDK
router.get('/token', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify account not connected.' });
    return;
  }
  const auth = getStoredSpotifyAuth();
  res.json({ accessToken: token, isPremium: auth?.product === 'premium' });
});

router.post('/logout', (_req, res) => {
  clearSpotifyAuth();
  res.json({ ok: true });
});

router.get('/devices', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  const r = await fetchWithTimeout('https://api.spotify.com/v1/me/player/devices', {
    headers: { Authorization: `Bearer ${token}` },
  });
  res.status(r.status).json(await r.json());
});

router.get('/me/playlists', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  const r = await fetchWithTimeout('https://api.spotify.com/v1/me/playlists?limit=30', {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!r.ok) {
    res.status(r.status).json(await r.json());
    return;
  }
  const data = (await r.json()) as {
    items?: Array<{ id: string; name: string; description?: string; images?: Array<{ url: string }>; tracks?: { total: number } }>;
  };
  res.json({
    playlists: (data.items || []).map((p) => ({
      id: p.id,
      name: p.name,
      description: p.description || null,
      coverUrl: p.images?.[0]?.url || null,
      trackCount: p.tracks?.total || 0,
    })),
  });
});

router.get('/me/tracks', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  const r = await fetchWithTimeout('https://api.spotify.com/v1/me/tracks?limit=50', {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!r.ok) {
    res.status(r.status).json(await r.json());
    return;
  }
  const data = (await r.json()) as { items?: Array<{ track: Parameters<typeof mapSpotifyTrack>[0] }> };
  res.json({ tracks: (data.items || []).filter((i) => i.track).map((i) => mapSpotifyTrack(i.track)) });
});

router.put('/play', async (req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  const deviceId = req.body?.deviceId ? String(req.body.deviceId) : '';
  const uris = Array.isArray(req.body?.uris)
    ? (req.body.uris as string[])
    : req.body?.uri
      ? [String(req.body.uri)]
      : [];
  const positionMs = Math.max(0, Number(req.body?.positionMs || 0));

  const url = new URL('https://api.spotify.com/v1/me/player/play');
  if (deviceId) url.searchParams.set('device_id', deviceId);

  const r = await fetchWithTimeout(url.toString(), {
    method: 'PUT',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      ...(uris.length > 0 ? { uris } : {}),
      position_ms: positionMs,
    }),
  });
  if (r.status === 204 || r.ok) {
    res.json({ ok: true });
    return;
  }
  const text = await r.text();
  res.status(r.status).json({ error: text || 'Spotify playback request failed (ensure Spotify app or web player is active and account is Premium).' });
});

router.post('/pause', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  await fetchWithTimeout('https://api.spotify.com/v1/me/player/pause', {
    method: 'PUT',
    headers: { Authorization: `Bearer ${token}` },
  });
  res.json({ ok: true });
});

router.post('/next', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  await fetchWithTimeout('https://api.spotify.com/v1/me/player/next', {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}` },
  });
  res.json({ ok: true });
});

router.post('/previous', async (_req, res) => {
  const token = await getValidSpotifyAccessToken();
  if (!token) {
    res.status(401).json({ error: 'Spotify not connected' });
    return;
  }
  await fetchWithTimeout('https://api.spotify.com/v1/me/player/previous', {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}` },
  });
  res.json({ ok: true });
});

/**
 * Removes non-movie public-domain filler tracks (Internet Archive) and disables
 * `internet_archive` so SWARAA focuses exclusively on main Telugu movie songs.
 */
router.post('/cleanup-filler', (_req, res) => {
  const db = getDb();
  const info = db.prepare(`DELETE FROM songs WHERE provider_id = 'internet_archive'`).run();
  db.prepare(`UPDATE music_providers SET is_enabled = 0, updated_at = ? WHERE id = 'internet_archive'`).run(
    nowIso()
  );
  res.json({ ok: true, removedTracks: Number(info.changes || 0), internetArchiveDisabled: true });
});

export default router;
