import { config } from '../config';
import { getDb, nowIso, parseJson } from '../db/database';
import { buildDedupKey } from '../services/dedup';
import { getOwnerUserId } from '../services/seed';
import { normalizePhonetic } from '../services/transliteration';
import { fetchWithTimeout, MusicProviderAdapter, ProviderSong, SearchOptions } from './types';

interface StoredSpotifyAuth {
  accessToken: string;
  refreshToken: string;
  expiresAt: number; // epoch ms
  scope?: string;
  displayName?: string;
  product?: string; // 'premium' | 'free'
  email?: string;
  country?: string;
}

const AUTH_SETTING_KEY = 'spotify_oauth_session';

export function getStoredSpotifyAuth(): StoredSpotifyAuth | null {
  try {
    const db = getDb();
    const userId = getOwnerUserId();
    const row = db
      .prepare(`SELECT value_json FROM app_settings WHERE user_id = ? AND key = ?`)
      .get(userId, AUTH_SETTING_KEY) as { value_json: string } | undefined;
    if (!row) return null;
    const parsed = parseJson<StoredSpotifyAuth | null>(row.value_json, null);
    if (!parsed || !parsed.refreshToken) return null;
    return parsed;
  } catch {
    return null;
  }
}

export function saveSpotifyAuth(auth: StoredSpotifyAuth): void {
  const db = getDb();
  const userId = getOwnerUserId();
  db.prepare(
    `INSERT INTO app_settings (user_id, key, value_json, updated_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(user_id, key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`
  ).run(userId, AUTH_SETTING_KEY, JSON.stringify(auth), nowIso());
}

export function clearSpotifyAuth(): void {
  const db = getDb();
  const userId = getOwnerUserId();
  db.prepare(`DELETE FROM app_settings WHERE user_id = ? AND key = ?`).run(userId, AUTH_SETTING_KEY);
}

export function hasDistinctSpotifySecret(): boolean {
  return Boolean(
    config.spotifyClientSecret &&
      config.spotifyClientSecret.trim().length > 0 &&
      config.spotifyClientSecret.trim() !== config.spotifyClientId.trim()
  );
}

/**
 * Returns a valid Spotify user access token, automatically refreshing when near expiry.
 * Supports BOTH standard Client Secret flow and secret-less OAuth 2.0 PKCE flow.
 */
export async function getValidSpotifyAccessToken(): Promise<string | null> {
  const auth = getStoredSpotifyAuth();
  if (!auth) return null;
  if (Date.now() < auth.expiresAt - 60_000 && auth.accessToken) {
    return auth.accessToken;
  }
  if (!config.spotifyClientId) return null;

  const useSecret = hasDistinctSpotifySecret();
  const headers: Record<string, string> = {
    'Content-Type': 'application/x-www-form-urlencoded',
  };
  const body = new URLSearchParams({
    grant_type: 'refresh_token',
    refresh_token: auth.refreshToken,
  });

  if (useSecret) {
    const basic = Buffer.from(`${config.spotifyClientId}:${config.spotifyClientSecret}`).toString('base64');
    headers.Authorization = `Basic ${basic}`;
  } else {
    body.set('client_id', config.spotifyClientId);
  }

  const res = await fetchWithTimeout('https://accounts.spotify.com/api/token', {
    method: 'POST',
    headers,
    body: body.toString(),
  });
  if (!res.ok) return null;

  const data = (await res.json()) as {
    access_token: string;
    refresh_token?: string;
    expires_in: number;
    scope?: string;
  };
  const updated: StoredSpotifyAuth = {
    ...auth,
    accessToken: data.access_token,
    refreshToken: data.refresh_token || auth.refreshToken,
    expiresAt: Date.now() + (data.expires_in || 3600) * 1000,
    scope: data.scope || auth.scope,
  };
  saveSpotifyAuth(updated);
  return updated.accessToken;
}

interface SpotifyTrackItem {
  id: string;
  uri: string;
  name: string;
  duration_ms: number;
  preview_url?: string | null;
  external_urls?: { spotify?: string };
  artists?: Array<{ name: string }>;
  album?: {
    name?: string;
    release_date?: string;
    images?: Array<{ url: string; width?: number }>;
  };
}

export function mapSpotifyTrack(t: SpotifyTrackItem): ProviderSong {
  const singers = (t.artists || []).map((a) => a.name).filter(Boolean);
  const albumName = t.album?.name || null;
  const artwork = t.album?.images?.[0]?.url || null;
  const year = t.album?.release_date ? Number(t.album.release_date.slice(0, 4)) : null;

  return {
    id: `spotify_${t.id}`,
    dedupKey: buildDedupKey({
      title: t.name,
      movieName: albumName,
      albumName,
      singers,
      providerId: 'spotify',
      externalId: t.id,
    }),
    title: t.name,
    titlePhonetic: normalizePhonetic(t.name),
    movieName: albumName,
    albumName,
    singers,
    actors: [],
    durationMs: t.duration_ms || 0,
    releaseYear: Number.isFinite(year) ? year : null,
    language: 'Telugu',
    genre: 'Telugu Cinema',
    moods: [],
    artworkUrl: artwork,
    providerId: 'spotify',
    providerName: 'Spotify Official',
    externalId: t.id,
    // Full-length playback is performed strictly via official Spotify Web Playback SDK / Spotify Connect
    playbackMode: 'external_only',
    streamUrl: null,
    downloadUrl: null, // Offline MP3 downloads are prohibited by Spotify DRM/Terms
    officialUrl: t.external_urls?.spotify || `https://open.spotify.com/track/${t.id}`,
    isDownloadable: false,
    licenseInfo: 'Official Spotify catalog. Full-length streaming via connected Spotify Premium account.',
    isAvailable: true,
    // Store Spotify URI cleanly inside qualityStreams metadata so UI can trigger Spotify Connect/SDK
    qualityStreams: {
      very_high: {
        url: t.uri,
        format: 'spotify',
        bitrateKbps: 320,
        label: 'Spotify Official (up to 320 kbps)',
      },
    },
  };
}

/**
 * Official Spotify Web API Adapter.
 * - Requires owner's SPOTIFY_CLIENT_ID & SPOTIFY_CLIENT_SECRET in backend/.env.
 * - Never scrapes or bypasses DRM.
 * - Full-length playback runs via official Spotify Web Playback SDK / Spotify Connect (Premium required).
 */
export class SpotifyProvider implements MusicProviderAdapter {
  get status() {
    const auth = getStoredSpotifyAuth();
    return {
      id: 'spotify',
      displayName: 'Spotify Official (Connect Account)',
      providerType: 'licensed_api' as const,
      requiresApiKey: true,
      isConfigured: Boolean(config.spotifyClientId && auth),
      allowsStreaming: Boolean(auth?.product === 'premium'),
      allowsDownload: false,
      allowsLyrics: false,
      attributionText: 'Official Spotify Web API & Web Playback SDK. Full-length streaming requires Spotify Premium.',
      officialUrl: 'https://open.spotify.com',
    };
  }

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    const token = await getValidSpotifyAccessToken();
    if (!token) return [];
    const limit = Math.min(Math.max(options.limit || 20, 1), 30);
    const url = new URL('https://api.spotify.com/v1/search');
    url.searchParams.set('q', query);
    url.searchParams.set('type', 'track');
    url.searchParams.set('market', 'IN');
    url.searchParams.set('limit', String(limit));

    try {
      const res = await fetchWithTimeout(url.toString(), {
        headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
      });
      if (!res.ok) return [];
      const data = (await res.json()) as { tracks?: { items?: SpotifyTrackItem[] } };
      return (data.tracks?.items || []).map(mapSpotifyTrack);
    } catch {
      return [];
    }
  }
}
