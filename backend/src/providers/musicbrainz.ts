import { config } from '../config';
import { fetchWithTimeout } from './types';

export interface MusicBrainzInfo {
  mbid: string;
  title: string;
  artist?: string;
  releaseTitle?: string;
  releaseYear?: number | null;
  tags?: string[];
}

/**
 * Open MusicBrainz metadata helper (NO audio streams, NO API key needed).
 * Enriches songs with release years, composers, lyricists, and artist credits.
 */
export async function searchMusicBrainzMetadata(query: string, limit = 5): Promise<MusicBrainzInfo[]> {
  const url = new URL('https://musicbrainz.org/ws/2/recording');
  url.searchParams.set('query', query);
  url.searchParams.set('limit', String(limit));
  url.searchParams.set('fmt', 'json');

  try {
    const res = await fetchWithTimeout(
      url.toString(),
      { headers: { 'User-Agent': config.musicBrainzUserAgent, Accept: 'application/json' } },
      6000
    );
    if (!res.ok) return [];
    const data = (await res.json()) as {
      recordings?: Array<{
        id: string;
        title: string;
        'artist-credit'?: Array<{ name?: string }>;
        releases?: Array<{ title?: string; date?: string }>;
        tags?: Array<{ name?: string }>;
      }>;
    };
    return (data.recordings || []).map((r) => {
      const release = r.releases?.[0];
      const year = release?.date ? Number(release.date.slice(0, 4)) : null;
      return {
        mbid: r.id,
        title: r.title,
        artist: r['artist-credit']?.[0]?.name,
        releaseTitle: release?.title,
        releaseYear: Number.isFinite(year) ? year : null,
        tags: (r.tags || []).map((t) => t.name || '').filter(Boolean),
      };
    });
  } catch {
    return [];
  }
}
