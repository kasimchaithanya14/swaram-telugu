import { getDb, nowIso } from '../db/database';
import { deduplicateSongs } from '../services/dedup';
import { expandSearchQuery } from '../services/transliteration';
import { AdminLocalProvider } from './adminLocal';
import { InternetArchiveProvider } from './internetArchive';
import { ItunesProvider } from './itunes';
import { JamendoProvider } from './jamendo';
import { SpotifyProvider } from './spotify';
import { MusicProviderAdapter, ProviderSong, ProviderStatus, SearchOptions } from './types';
import { YouTubeMetadataProvider } from './youtube';

export class ProviderRegistry {
  private readonly providers: MusicProviderAdapter[];

  constructor() {
    this.providers = [
      new AdminLocalProvider(),
      new SpotifyProvider(),
      new InternetArchiveProvider(),
      new ItunesProvider(),
      new JamendoProvider(),
      new YouTubeMetadataProvider(),
    ];
  }

  getAllStatuses(): ProviderStatus[] {
    const db = getDb();
    const disabledIds = new Set(
      (db.prepare(`SELECT id FROM music_providers WHERE is_enabled = 0`).all() as Array<{ id: string }>).map(
        (r) => r.id
      )
    );
    return this.providers.map((p) => ({
      ...p.status,
      isEnabled: !disabledIds.has(p.status.id),
    })) as ProviderStatus[];
  }

  syncProvidersToDb(): void {
    const db = getDb();
    const now = nowIso();
    const stmt = db.prepare(`
      INSERT INTO music_providers (
        id, display_name, provider_type, is_enabled, requires_api_key, is_configured,
        allows_streaming, allows_download, allows_lyrics, attribution_text, official_url, created_at, updated_at
      ) VALUES (?, ?, ?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        display_name = excluded.display_name,
        provider_type = excluded.provider_type,
        requires_api_key = excluded.requires_api_key,
        is_configured = excluded.is_configured,
        allows_streaming = excluded.allows_streaming,
        allows_download = excluded.allows_download,
        allows_lyrics = excluded.allows_lyrics,
        attribution_text = excluded.attribution_text,
        official_url = excluded.official_url,
        updated_at = excluded.updated_at
    `);

    for (const p of this.providers) {
      const s = p.status;
      stmt.run(
        s.id,
        s.displayName,
        s.providerType,
        s.requiresApiKey ? 1 : 0,
        s.isConfigured ? 1 : 0,
        s.allowsStreaming ? 1 : 0,
        s.allowsDownload ? 1 : 0,
        s.allowsLyrics ? 1 : 0,
        s.attributionText,
        s.officialUrl,
        now,
        now
      );
    }
  }

  async searchAll(
    rawQuery: string,
    options: SearchOptions = {},
    includeOnline = true
  ): Promise<{
    songs: ProviderSong[];
    expandedQuery: ReturnType<typeof expandSearchQuery>;
    providerBreakdown: Record<string, number>;
  }> {
    const expanded = expandSearchQuery(rawQuery);
    const db = getDb();
    const enabledRows = db
      .prepare(`SELECT id FROM music_providers WHERE is_enabled = 1`)
      .all() as Array<{ id: string }>;
    const enabledIds = new Set(enabledRows.map((r) => r.id));

    const activeProviders = this.providers.filter((p) => {
      if (!enabledIds.has(p.status.id)) return false;
      if (!p.status.isConfigured) return false;
      if (!includeOnline && p.status.id !== 'admin_local') return false;
      return true;
    });

    const settled = await Promise.allSettled(
      activeProviders.map(async (p) => {
        // Use original query for local DB (handles Telugu + aliases), Latin translit for external APIs
        const q = p.status.id === 'admin_local' ? expanded.original : expanded.latinQuery || expanded.original;
        const tracks = await p.search(q, options);
        return { id: p.status.id, tracks };
      })
    );

    const allTracks: ProviderSong[] = [];
    const breakdown: Record<string, number> = {};

    for (const res of settled) {
      if (res.status === 'fulfilled') {
        breakdown[res.value.id] = res.value.tracks.length;
        allTracks.push(...res.value.tracks);
      }
    }

    const deduped = deduplicateSongs(allTracks);
    // Always prioritize full-length authorized streams, local uploads & official YouTube embeds ahead of 30s previews!
    const modeRank = (mode: string, providerId: string) => {
      if (mode === 'local_file') return 5;
      if (mode === 'full_stream') return 4;
      if (providerId === 'youtube_meta') return 3;
      if (mode === 'preview_30s') return 2;
      return 1;
    };
    deduped.sort((a, b) => modeRank(b.playbackMode, b.providerId) - modeRank(a.playbackMode, a.providerId));

    return {
      songs: deduped,
      expandedQuery: expanded,
      providerBreakdown: breakdown,
    };
  }
}

export const providerRegistry = new ProviderRegistry();
