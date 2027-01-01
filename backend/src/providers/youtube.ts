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
 * YouTube Data API v3 Adapter (Official Embedded Player & Metadata Discovery).
 * - Requires free `YOUTUBE_API_KEY` in backend `.env`.
 * - Does NOT extract audio, proxy streams, download MP3s, or bypass YouTube restrictions.
 * - Plays complete official Telugu movie songs strictly via YouTube's official IFrame Embed Player.
 */
export class YouTubeMetadataProvider implements MusicProviderAdapter {
  get status() {
    return {
      id: 'youtube_meta',
      displayName: 'YouTube Official Embed (Full Songs)',
      providerType: 'metadata_only' as const,
      requiresApiKey: true,
      isConfigured: Boolean(config.youtubeApiKey),
      allowsStreaming: Boolean(config.youtubeApiKey), // Official IFrame embed only
      allowsDownload: false,
      allowsLyrics: false,
      attributionText:
        'Official YouTube embedded player via YouTube Data API v3. Audio is never extracted or downloaded.',
      officialUrl: 'https://www.youtube.com',
    };
  }

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    if (!config.youtubeApiKey) return [];
    const limit = Math.min(Math.max(options.limit || 12, 1), 25);
    const url = new URL('https://www.googleapis.com/youtube/v3/search');
    url.searchParams.set('key', config.youtubeApiKey);
    url.searchParams.set('part', 'snippet');
    url.searchParams.set('type', 'video');
    url.searchParams.set('videoEmbeddable', 'true'); // Only return videos that permit official embedding!
    url.searchParams.set('videoCategoryId', '10'); // Music category
    url.searchParams.set('maxResults', String(limit));
    url.searchParams.set('q', /telugu/i.test(query) ? query : `${query} telugu full song`);

    try {
      const res = await fetchWithTimeout(url.toString());
      if (!res.ok) return [];
      const data = (await res.json()) as { items?: YouTubeSearchItem[] };
      return (data.items || [])
        .filter((i) => Boolean(i.id?.videoId && i.snippet?.title))
        .map((i) => {
          const videoId = i.id!.videoId!;
          const title = i
            .snippet!.title!.replace(/&amp;/g, '&')
            .replace(/&#39;/g, "'")
            .replace(/&quot;/g, '"');
          const channel = i.snippet!.channelTitle || 'YouTube';
          const year = i.snippet!.publishedAt ? Number(i.snippet!.publishedAt.slice(0, 4)) : null;
          const embedUrl = `https://www.youtube.com/embed/${videoId}?autoplay=1&rel=0&modestbranding=1`;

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
            genre: 'Telugu Cinema',
            moods: [],
            artworkUrl: i.snippet!.thumbnails?.high?.url || i.snippet!.thumbnails?.medium?.url || null,
            providerId: 'youtube_meta',
            providerName: this.status.displayName,
            externalId: videoId,
            playbackMode: 'external_only' as const,
            streamUrl: null, // NEVER extract YouTube audio
            downloadUrl: null, // NEVER download from YouTube
            officialUrl: `https://www.youtube.com/watch?v=${videoId}`,
            qualityStreams: {
              high: {
                url: embedUrl,
                format: 'youtube_embed',
                label: 'Official YouTube Embed (Full Song)',
              },
            },
            isDownloadable: false,
            licenseInfo:
              'Official YouTube IFrame Embed via YouTube Data API v3. Zero audio extraction.',
            isAvailable: true,
          };
        });
    } catch {
      return [];
    }
  }
}
