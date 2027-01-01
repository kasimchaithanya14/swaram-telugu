import { config } from '../config';
import { buildDedupKey } from '../services/dedup';
import { normalizePhonetic } from '../services/transliteration';
import { fetchWithTimeout, MusicProviderAdapter, ProviderSong, SearchOptions } from './types';

interface YouTubeSearchItem {
  id?: { videoId?: string };
  snippet?: {
    title?: string;
    channelTitle?: string;
    publishedAt?: string;
    thumbnails?: {
      high?: { url?: string };
      medium?: { url?: string };
    };
  };
}

/**
 * YouTube Data API v3 Adapter (STRICTLY metadata & official video discovery ONLY).
 * - Requires `YOUTUBE_API_KEY` in backend `.env`.
 * - Does NOT extract audio, proxy streams, download, or bypass YouTube restrictions.
 * - Playback mode is ALWAYS `external_only` with an official YouTube watch URL.
 */
export class YouTubeMetadataProvider implements MusicProviderAdapter {
  get status() {
    return {
      id: 'youtube_meta',
      displayName: 'YouTube Discovery (Open Official)',
      providerType: 'metadata_only' as const,
      requiresApiKey: true,
      isConfigured: Boolean(config.youtubeApiKey),
      allowsStreaming: false,
      allowsDownload: false,
      allowsLyrics: false,
      attributionText: 'Video metadata provided by YouTube Data API v3. Audio is never extracted; opens officially in YouTube.',
      officialUrl: 'https://www.youtube.com',
    };
  }

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    if (!config.youtubeApiKey) return [];
    const limit = Math.min(Math.max(options.limit || 8, 1), 20);
    const url = new URL('https://www.googleapis.com/youtube/v3/search');
    url.searchParams.set('key', config.youtubeApiKey);
    url.searchParams.set('part', 'snippet');
    url.searchParams.set('type', 'video');
    url.searchParams.set('videoCategoryId', '10'); // Music category
    url.searchParams.set('maxResults', String(limit));
    url.searchParams.set('q', /telugu/i.test(query) ? query : `${query} telugu song`);

    try {
      const res = await fetchWithTimeout(url.toString());
      if (!res.ok) return [];
      const data = (await res.json()) as { items?: YouTubeSearchItem[] };
      return (data.items || [])
        .filter((i) => Boolean(i.id?.videoId && i.snippet?.title))
        .map((i) => {
          const videoId = i.id!.videoId!;
          const title = i.snippet!.title!.replace(/&amp;/g, '&').replace(/&#39;/g, "'").replace(/&quot;/g, '"');
          const channel = i.snippet!.channelTitle || 'YouTube';
          const year = i.snippet!.publishedAt ? Number(i.snippet!.publishedAt.slice(0, 4)) : null;
          return {
            id: `yt_${videoId}`,
            dedupKey: buildDedupKey({
              title,
              singers: [channel],
              providerId: 'youtube_meta',
              externalId: videoId,
            }),
            title,
            titlePhonetic: normalizePhonetic(title),
            singers: [channel],
            actors: [],
            durationMs: 0,
            releaseYear: Number.isFinite(year) ? year : null,
            language: 'Telugu',
            genre: 'Telugu',
            moods: [],
            artworkUrl: i.snippet!.thumbnails?.high?.url || i.snippet!.thumbnails?.medium?.url || null,
            providerId: 'youtube_meta',
            providerName: this.status.displayName,
            externalId: videoId,
            playbackMode: 'external_only' as const,
            streamUrl: null, // NEVER extract YouTube audio
            downloadUrl: null, // NEVER download from YouTube
            officialUrl: `https://www.youtube.com/watch?v=${videoId}`,
            isDownloadable: false,
            licenseInfo: 'Metadata only via YouTube Data API v3. Opens official YouTube app/page.',
            isAvailable: true,
          };
        });
    } catch {
      return [];
    }
  }
}
