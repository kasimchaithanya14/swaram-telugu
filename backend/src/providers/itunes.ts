import { buildDedupKey } from '../services/dedup';
import { normalizePhonetic } from '../services/transliteration';
import { fetchWithTimeout, MusicProviderAdapter, ProviderSong, SearchOptions } from './types';

interface ItunesTrack {
  trackId: number;
  trackName?: string;
  artistName?: string;
  collectionName?: string;
  previewUrl?: string;
  artworkUrl100?: string;
  trackViewUrl?: string;
  collectionViewUrl?: string;
  primaryGenreName?: string;
  trackTimeMillis?: number;
  releaseDate?: string;
}

/**
 * Apple iTunes Search API Adapter (Official public catalog metadata & 30s licensed previews).
 * - Requires NO API key.
 * - Does NOT permit full-track offline downloads or bypassing Apple Music restrictions.
 * - Always provides `officialUrl` so listeners can open the track in Apple Music.
 */
export class ItunesProvider implements MusicProviderAdapter {
  readonly status = {
    id: 'itunes',
    displayName: 'iTunes Catalog (30s Previews)',
    providerType: 'preview_catalog' as const,
    requiresApiKey: false,
    isConfigured: true,
    allowsStreaming: true,
    allowsDownload: false,
    allowsLyrics: false,
    attributionText: 'Catalog metadata and 30-second licensed previews provided by Apple iTunes Search API.',
    officialUrl: 'https://music.apple.com',
  };

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    const limit = Math.min(Math.max(options.limit || 20, 1), 40);
    const term = /telugu/i.test(query) ? query : `${query} telugu`;
    const url = new URL('https://itunes.apple.com/search');
    url.searchParams.set('term', term);
    url.searchParams.set('country', 'IN');
    url.searchParams.set('media', 'music');
    url.searchParams.set('entity', 'song');
    url.searchParams.set('limit', String(limit));

    try {
      const res = await fetchWithTimeout(url.toString(), {
        headers: { Accept: 'application/json' },
      });
      if (!res.ok) return [];
      const data = (await res.json()) as { results?: ItunesTrack[] };
      const results = data.results || [];
      return results
        .filter((t) => Boolean(t.trackName))
        .map((t) => this.mapTrack(t));
    } catch {
      return [];
    }
  }

  private mapTrack(t: ItunesTrack): ProviderSong {
    const title = (t.trackName || 'Unknown Track').trim();
    const rawAlbum = (t.collectionName || '').trim();
    // Many Telugu soundtrack titles look like: "Ala Vaikunthapurramuloo (Original Motion Picture Soundtrack)"
    const movieName = rawAlbum
      .replace(/\(Original Motion Picture Soundtrack\)/gi, '')
      .replace(/\(Original Soundtrack\)/gi, '')
      .replace(/-\s*Single$/gi, '')
      .trim();
    const singers = (t.artistName || 'Unknown Artist')
      .split(/,|&|\bfeat\.?\b/i)
      .map((s) => s.trim())
      .filter(Boolean);
    const artwork = t.artworkUrl100 ? t.artworkUrl100.replace(/100x100bb/g, '600x600bb') : null;
    const year = t.releaseDate ? Number(t.releaseDate.slice(0, 4)) : null;
    const hasPreview = Boolean(t.previewUrl);

    return {
      id: `itunes_${t.trackId}`,
      dedupKey: buildDedupKey({
        title,
        movieName,
        albumName: rawAlbum,
        singers,
        providerId: this.status.id,
        externalId: String(t.trackId),
      }),
      title,
      titlePhonetic: normalizePhonetic(title),
      movieName: movieName || null,
      albumName: rawAlbum || null,
      singers,
      actors: [],
      durationMs: t.trackTimeMillis || 0,
      releaseYear: Number.isFinite(year) ? year : null,
      language: 'Telugu',
      genre: t.primaryGenreName || 'Telugu',
      moods: [],
      artworkUrl: artwork,
      providerId: this.status.id,
      providerName: this.status.displayName,
      externalId: String(t.trackId),
      playbackMode: hasPreview ? 'preview_30s' : 'external_only',
      streamUrl: t.previewUrl || null,
      downloadUrl: null, // iTunes previews are not permitted for offline redistribution
      officialUrl: t.trackViewUrl || t.collectionViewUrl || null,
      isDownloadable: false,
      licenseInfo: 'Licensed 30s preview via iTunes Search API. Open Apple Music for full playback.',
      mimeType: hasPreview ? 'audio/mp4' : null,
      isAvailable: true,
    };
  }
}
