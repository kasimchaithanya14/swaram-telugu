import { config } from '../config';
import { fetchWithTimeout } from './types';

export interface LyricsResult {
  plainLyrics?: string | null;
  syncedLyricsLrc?: string | null;
  source: string;
  isAuthorized: boolean;
  notice: string;
}

/**
 * Authorized lyrics lookup interface.
 * - Disabled by default (`ENABLE_LRCLIB_LYRICS=false`).
 * - Never scrapes copyrighted lyric websites.
 * - Admin-provided lyrics on local tracks always take priority.
 */
export async function fetchAuthorizedLyrics(title: string, artist: string): Promise<LyricsResult | null> {
  if (!config.enableLrclibLyrics) {
    return null;
  }
  const url = new URL('https://lrclib.net/api/get');
  url.searchParams.set('track_name', title);
  url.searchParams.set('artist_name', artist);

  try {
    const res = await fetchWithTimeout(url.toString(), {
      headers: { 'User-Agent': config.musicBrainzUserAgent },
    });
    if (!res.ok) return null;
    const data = (await res.json()) as {
      plainLyrics?: string;
      syncedLyrics?: string;
    };
    if (!data.plainLyrics && !data.syncedLyrics) return null;
    return {
      plainLyrics: data.plainLyrics || null,
      syncedLyricsLrc: data.syncedLyrics || null,
      source: 'LRCLIB (Opt-in)',
      isAuthorized: true,
      notice: 'Displayed via user-enabled LRCLIB provider.',
    };
  } catch {
    return null;
  }
}
