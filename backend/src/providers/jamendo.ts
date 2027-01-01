import { config } from '../config';
import { buildDedupKey } from '../services/dedup';
import { normalizePhonetic } from '../services/transliteration';
import { fetchWithTimeout, MusicProviderAdapter, ProviderSong, SearchOptions } from './types';

interface JamendoTrack {
  id: string;
  name: string;
  artist_name: string;
  album_name?: string;
  duration: number;
  releasedate?: string;
  image?: string;
  audio?: string;
  audiodownload?: string;
  audiodownload_allowed?: boolean;
  shareurl?: string;
  license_ccurl?: string;
}

/**
 * Jamendo Music API Adapter (Licensed Creative Commons catalog).
 * - Requires free `JAMENDO_CLIENT_ID` in backend `.env`.
 * - Respects `audiodownload_allowed` per track for authorized offline downloads.
 */
export class JamendoProvider implements MusicProviderAdapter {
  get status() {
    return {
      id: 'jamendo',
      displayName: 'Jamendo (Creative Commons)',
      providerType: 'licensed_api' as const,
      requiresApiKey: true,
      isConfigured: Boolean(config.jamendoClientId),
      allowsStreaming: true,
      allowsDownload: true,
      allowsLyrics: false,
      attributionText: 'Independent and Creative Commons music licensed via Jamendo API.',
      officialUrl: 'https://www.jamendo.com',
    };
  }

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    if (!config.jamendoClientId) return [];
    const limit = Math.min(Math.max(options.limit || 15, 1), 30);
    const url = new URL('https://api.jamendo.com/v3.0/tracks/');
    url.searchParams.set('client_id', config.jamendoClientId);
    url.searchParams.set('format', 'json');
    url.searchParams.set('limit', String(limit));
    url.searchParams.set('search', query);
    url.searchParams.set('audioformat', 'mp32'); // Best MP3 VBR (~192-320 kbps)
    url.searchParams.set('include', 'licenses');

    try {
      const res = await fetchWithTimeout(url.toString());
      if (!res.ok) return [];
      const data = (await res.json()) as { results?: JamendoTrack[] };
      return (data.results || []).map((t) => {
        const downloadable = Boolean(t.audiodownload_allowed && t.audiodownload);
        const year = t.releasedate ? Number(t.releasedate.slice(0, 4)) : null;
        const qualityStreams = t.audio
          ? {
              standard: {
                url: t.audio.replace('mp32', 'mp31'),
                format: 'mp3',
                bitrateKbps: 96,
                label: 'MP3 • 96 kbps',
              },
              high: {
                url: t.audio,
                format: 'mp3',
                bitrateKbps: 192,
                label: 'MP3 VBR High',
              },
              very_high: {
                url: t.audio,
                format: 'mp3',
                bitrateKbps: 192,
                label: 'MP3 VBR Best Available',
              },
            }
          : undefined;
        return {
          id: `jamendo_${t.id}`,
          dedupKey: buildDedupKey({
            title: t.name,
            albumName: t.album_name || null,
            singers: [t.artist_name],
            providerId: 'jamendo',
            externalId: t.id,
          }),
          title: t.name,
          titlePhonetic: normalizePhonetic(t.name),
          albumName: t.album_name || null,
          singers: [t.artist_name],
          actors: [],
          durationMs: (t.duration || 0) * 1000,
          releaseYear: Number.isFinite(year) ? year : null,
          language: 'Telugu',
          genre: 'Independent / CC',
          moods: [],
          artworkUrl: t.image || null,
          providerId: 'jamendo',
          providerName: this.status.displayName,
          externalId: t.id,
          playbackMode: t.audio ? 'full_stream' : 'external_only',
          streamUrl: t.audio || null,
          downloadUrl: downloadable ? t.audiodownload || null : null,
          qualityStreams,
          officialUrl: t.shareurl || null,
          isDownloadable: downloadable,
          licenseInfo: t.license_ccurl || 'Creative Commons full-length track (Jamendo)',
          mimeType: 'audio/mpeg',
          bitrateKbps: 192,
          isAvailable: true,
        };
      });
    } catch {
      return [];
    }
  }
}
