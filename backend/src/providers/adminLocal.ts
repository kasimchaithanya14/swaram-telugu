import { getDb, parseJson } from '../db/database';
import { expandSearchQuery, normalizePhonetic } from '../services/transliteration';
import { MusicProviderAdapter, PlaybackMode, ProviderSong, SearchOptions } from './types';

/**
 * Personal Admin & Local Library Adapter.
 * Serves audio files uploaded by the owner and authorized external streaming URLs.
 * Supports full streaming and offline downloads (when marked downloadable by admin).
 */
export class AdminLocalProvider implements MusicProviderAdapter {
  readonly status = {
    id: 'admin_local',
    displayName: 'Personal Library (Admin / Uploads)',
    providerType: 'local' as const,
    requiresApiKey: false,
    isConfigured: true,
    allowsStreaming: true,
    allowsDownload: true,
    allowsLyrics: true,
    attributionText: 'Your authorized personal uploads and curated streaming links.',
    officialUrl: '',
  };

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    const db = getDb();
    const limit = options.limit || 30;
    const expanded = expandSearchQuery(query);
    const rows = db
      .prepare(
        `SELECT s.*, mp.display_name AS provider_name
         FROM songs s
         LEFT JOIN music_providers mp ON mp.id = s.provider_id
         WHERE s.is_available = 1
         ORDER BY s.play_count DESC, s.created_at DESC
         LIMIT 250`
      )
      .all() as Record<string, unknown>[];

    if (!query.trim()) {
      return rows.slice(0, limit).map(mapDbSongToProviderSong);
    }

    const qTokens = expanded.normalized.split(' ').filter(Boolean);
    const qRaw = expanded.original.toLowerCase();
    const aliasNorms = expanded.aliases.map((a) => normalizePhonetic(a));

    const scored = rows
      .map((row) => {
        const song = mapDbSongToProviderSong(row);
        const fieldText = this.buildSearchBlob(song, options.field);
        const fieldNorm = normalizePhonetic(fieldText);
        let score = 0;
        if (fieldText.toLowerCase().includes(qRaw)) score += 10;
        if (expanded.normalized && fieldNorm.includes(expanded.normalized)) score += 9;
        for (const a of expanded.aliases) {
          if (fieldText.toLowerCase().includes(a.toLowerCase())) score += 8;
        }
        for (const an of aliasNorms) {
          if (an && fieldNorm.includes(an)) score += 7;
        }
        for (const t of qTokens) {
          if (t.length >= 2 && fieldNorm.includes(t)) score += 2;
        }
        return { song, score };
      })
      .filter((x) => x.score > 0)
      .sort((a, b) => b.score - a.score)
      .slice(0, limit)
      .map((x) => x.song);

    return scored;
  }

  private buildSearchBlob(song: ProviderSong, field?: SearchOptions['field']): string {
    switch (field) {
      case 'song':
        return [song.title, song.titleTelugu, song.titlePhonetic].filter(Boolean).join(' ');
      case 'movie':
        return [song.movieName, song.movieNameTelugu, song.albumName].filter(Boolean).join(' ');
      case 'singer':
        return song.singers.join(' ');
      case 'director':
        return song.musicDirector || '';
      case 'lyricist':
        return song.lyricist || '';
      case 'album':
        return [song.albumName, song.movieName].filter(Boolean).join(' ');
      case 'actor':
        return song.actors.join(' ');
      default:
        return [
          song.title,
          song.titleTelugu,
          song.titlePhonetic,
          song.movieName,
          song.movieNameTelugu,
          song.albumName,
          song.singers.join(' '),
          song.musicDirector,
          song.lyricist,
          song.actors.join(' '),
          song.genre,
          song.moods.join(' '),
        ]
          .filter(Boolean)
          .join(' ');
    }
  }
}

export function mapDbSongToProviderSong(row: Record<string, unknown>): ProviderSong {
  return {
    id: String(row.id),
    dedupKey: String(row.dedup_key),
    title: String(row.title),
    titleTelugu: (row.title_telugu as string) || null,
    titlePhonetic: (row.title_phonetic as string) || null,
    movieName: (row.movie_name as string) || null,
    movieNameTelugu: (row.movie_name_telugu as string) || null,
    albumName: (row.album_name as string) || null,
    singers: parseJson<string[]>(row.singers_json, []),
    musicDirector: (row.music_director as string) || null,
    lyricist: (row.lyricist as string) || null,
    actors: parseJson<string[]>(row.actors_json, []),
    durationMs: Number(row.duration_ms || 0),
    releaseYear: row.release_year ? Number(row.release_year) : null,
    language: String(row.language || 'Telugu'),
    genre: (row.genre as string) || null,
    moods: parseJson<string[]>(row.moods_json, []),
    artworkUrl: (row.artwork_url as string) || null,
    providerId: String(row.provider_id),
    providerName: (row.provider_name as string) || String(row.provider_id),
    externalId: (row.external_id as string) || null,
    playbackMode: String(row.playback_mode || 'external_only') as PlaybackMode,
    streamUrl: (row.stream_url as string) || null,
    downloadUrl: (row.download_url as string) || null,
    officialUrl: (row.official_url as string) || null,
    qualityStreams: parseJson(row.quality_urls_json, {}),
    isDownloadable: Boolean(row.is_downloadable),
    licenseInfo: (row.license_info as string) || null,
    mimeType: (row.mime_type as string) || null,
    bitrateKbps: row.bitrate_kbps ? Number(row.bitrate_kbps) : null,
    fileSizeBytes: row.file_size_bytes ? Number(row.file_size_bytes) : null,
    lyricsText: (row.lyrics_text as string) || null,
    lyricsTelugu: (row.lyrics_telugu as string) || null,
    lyricsTranslit: (row.lyrics_translit as string) || null,
    lyricsSyncedLrc: (row.lyrics_synced_lrc as string) || null,
    lyricsSource: (row.lyrics_source as string) || null,
    playCount: Number(row.play_count || 0),
    isAvailable: Boolean(row.is_available),
  };
}
