export type PlaybackMode = 'full_stream' | 'preview_30s' | 'external_only' | 'local_file';

export interface ProviderSong {
  id: string;
  dedupKey: string;
  title: string;
  titleTelugu?: string | null;
  titlePhonetic?: string | null;
  movieName?: string | null;
  movieNameTelugu?: string | null;
  albumName?: string | null;
  singers: string[];
  musicDirector?: string | null;
  lyricist?: string | null;
  actors: string[];
  durationMs: number;
  releaseYear?: number | null;
  language: string;
  genre?: string | null;
  moods: string[];
  artworkUrl?: string | null;
  providerId: string;
  providerName?: string;
  externalId?: string | null;
  playbackMode: PlaybackMode;
  streamUrl?: string | null;
  downloadUrl?: string | null;
  officialUrl?: string | null;
  isDownloadable: boolean;
  licenseInfo?: string | null;
  mimeType?: string | null;
  bitrateKbps?: number | null;
  fileSizeBytes?: number | null;
  lyricsText?: string | null;
  lyricsTelugu?: string | null;
  lyricsTranslit?: string | null;
  lyricsSyncedLrc?: string | null;
  lyricsSource?: string | null;
  playCount?: number;
  isAvailable?: boolean;
}

export interface ProviderStatus {
  id: string;
  displayName: string;
  providerType: 'local' | 'public_domain' | 'licensed_api' | 'preview_catalog' | 'metadata_only';
  requiresApiKey: boolean;
  isConfigured: boolean;
  allowsStreaming: boolean;
  allowsDownload: boolean;
  allowsLyrics: boolean;
  attributionText: string;
  officialUrl: string;
}

export interface SearchOptions {
  limit?: number;
  field?: 'all' | 'song' | 'movie' | 'singer' | 'director' | 'lyricist' | 'album' | 'actor';
  language?: string;
}

export interface MusicProviderAdapter {
  readonly status: ProviderStatus;
  search(query: string, options?: SearchOptions): Promise<ProviderSong[]>;
  getRelated?(song: ProviderSong, limit?: number): Promise<ProviderSong[]>;
  checkAvailability?(song: ProviderSong): Promise<boolean>;
}

export async function fetchWithTimeout(
  url: string,
  init: RequestInit = {},
  timeoutMs = 7000
): Promise<Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}
