import { buildDedupKey } from '../services/dedup';
import { normalizePhonetic } from '../services/transliteration';
import { fetchWithTimeout, MusicProviderAdapter, ProviderSong, SearchOptions } from './types';

interface ArchiveDoc {
  identifier: string;
  title?: string;
  creator?: string | string[];
  year?: number | string;
  subject?: string | string[];
  description?: string;
  licenseurl?: string;
}

interface ArchiveFile {
  name: string;
  format?: string;
  title?: string;
  length?: string;
  size?: string;
  creator?: string;
  artist?: string;
  album?: string;
}

/**
 * Internet Archive Audio Adapter (Public Domain & Creative Commons recordings).
 * - Requires NO API key.
 * - Provides REAL full-length streaming URLs and explicitly authorized offline downloads
 *   for public-domain / CC audio collections (Carnatic, Telugu devotional, folk, classical).
 */
export class InternetArchiveProvider implements MusicProviderAdapter {
  readonly status = {
    id: 'internet_archive',
    displayName: 'Internet Archive (Public Domain / CC)',
    providerType: 'public_domain' as const,
    requiresApiKey: false,
    isConfigured: true,
    allowsStreaming: true,
    allowsDownload: true,
    allowsLyrics: false,
    attributionText: 'Public-domain and Creative Commons audio archived by archive.org.',
    officialUrl: 'https://archive.org/details/audio',
  };

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    const limit = Math.min(Math.max(options.limit || 8, 1), 15);
    const clean = query.replace(/["'()]/g, ' ').trim();
    const searchExpr = clean
      ? `(${clean}) AND mediatype:audio AND (telugu OR carnatic OR devotional OR sanskrit OR keerthana OR tyagaraja OR annamacharya)`
      : `mediatype:audio AND (telugu OR annamacharya OR carnatic)`;

    const url = new URL('https://archive.org/advancedsearch.php');
    url.searchParams.set('q', searchExpr);
    url.searchParams.append('fl[]', 'identifier');
    url.searchParams.append('fl[]', 'title');
    url.searchParams.append('fl[]', 'creator');
    url.searchParams.append('fl[]', 'year');
    url.searchParams.append('fl[]', 'subject');
    url.searchParams.append('fl[]', 'licenseurl');
    url.searchParams.set('rows', String(limit));
    url.searchParams.set('page', '1');
    url.searchParams.set('output', 'json');

    try {
      const res = await fetchWithTimeout(url.toString(), { headers: { Accept: 'application/json' } }, 8000);
      if (!res.ok) return [];
      const data = (await res.json()) as { response?: { docs?: ArchiveDoc[] } };
      const docs = data.response?.docs || [];
      const songs: ProviderSong[] = [];

      // Fetch playable MP3/OGG metadata for top few items in parallel
      const detailTargets = docs.slice(0, Math.min(docs.length, 5));
      const settled = await Promise.allSettled(detailTargets.map((doc) => this.resolveItemAudio(doc)));
      for (const item of settled) {
        if (item.status === 'fulfilled' && item.value) {
          songs.push(item.value);
        }
      }
      return songs;
    } catch {
      return [];
    }
  }

  private async resolveItemAudio(doc: ArchiveDoc): Promise<ProviderSong | null> {
    try {
      const metaUrl = `https://archive.org/metadata/${encodeURIComponent(doc.identifier)}`;
      const res = await fetchWithTimeout(metaUrl, {}, 6500);
      if (!res.ok) return null;
      const meta = (await res.json()) as { files?: ArchiveFile[] };
      const files = meta.files || [];

      const audioFile =
        files.find((f) => /\.mp3$/i.test(f.name) && (f.format || '').toLowerCase().includes('mp3')) ||
        files.find((f) => /\.(mp3|ogg|m4a)$/i.test(f.name));
      if (!audioFile) return null;

      const streamUrl = `https://archive.org/download/${encodeURIComponent(doc.identifier)}/${encodeURIComponent(audioFile.name)}`;
      const thumbUrl = `https://archive.org/services/img/${encodeURIComponent(doc.identifier)}`;
      const title = (audioFile.title || doc.title || doc.identifier).trim();
      const creatorRaw = audioFile.artist || audioFile.creator || doc.creator;
      const singers = Array.isArray(creatorRaw)
        ? creatorRaw.map(String)
        : creatorRaw
          ? [String(creatorRaw)]
          : ['Archive Contributor'];
      const durationSec = parseDurationSeconds(audioFile.length);
      const year = doc.year ? Number(String(doc.year).slice(0, 4)) : null;

      return {
        id: `ia_${doc.identifier}`,
        dedupKey: buildDedupKey({
          title,
          albumName: audioFile.album || doc.title || null,
          singers,
          providerId: this.status.id,
          externalId: doc.identifier,
        }),
        title,
        titlePhonetic: normalizePhonetic(title),
        albumName: audioFile.album || doc.title || 'Internet Archive Collection',
        singers,
        actors: [],
        durationMs: Math.round(durationSec * 1000),
        releaseYear: Number.isFinite(year) ? year : null,
        language: 'Telugu',
        genre: 'Classical / Devotional',
        moods: ['Devotional', 'Classic'],
        artworkUrl: thumbUrl,
        providerId: this.status.id,
        providerName: this.status.displayName,
        externalId: doc.identifier,
        playbackMode: 'full_stream',
        streamUrl,
        downloadUrl: streamUrl, // Permitted for public-domain / CC archive items
        officialUrl: `https://archive.org/details/${encodeURIComponent(doc.identifier)}`,
        isDownloadable: true,
        licenseInfo: doc.licenseurl || 'Internet Archive public-domain / Creative Commons audio (verify item terms).',
        mimeType: audioFile.name.endsWith('.ogg') ? 'audio/ogg' : 'audio/mpeg',
        fileSizeBytes: audioFile.size ? Number(audioFile.size) : null,
        isAvailable: true,
      };
    } catch {
      return null;
    }
  }
}

function parseDurationSeconds(raw?: string): number {
  if (!raw) return 0;
  if (raw.includes(':')) {
    const parts = raw.split(':').map((p) => Number(p) || 0);
    if (parts.length === 2) return parts[0] * 60 + parts[1];
    if (parts.length === 3) return parts[0] * 3600 + parts[1] * 60 + parts[2];
  }
  const n = Number(raw);
  return Number.isFinite(n) ? n : 0;
}
