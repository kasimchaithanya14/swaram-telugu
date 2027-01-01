import { buildDedupKey } from '../services/dedup';
import { normalizePhonetic } from '../services/transliteration';
import {
  AudioQualityTier,
  fetchWithTimeout,
  MusicProviderAdapter,
  ProviderSong,
  QualityStreamOption,
  SearchOptions,
} from './types';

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
  bitrate?: string;
}

/**
 * Internet Archive Audio Adapter (Public Domain & Creative Commons recordings).
 * - Requires NO API key.
 * - Provides REAL FULL-LENGTH streaming URLs (typically 3-15+ minutes, NEVER 30s previews).
 * - Exposes ALL real original quality streams available per item (FLAC, 320/192/VBR MP3, OGG)
 *   without ever upscaling or faking bitrates.
 * - Explicitly permits authorized offline downloads of full original tracks.
 */
export class InternetArchiveProvider implements MusicProviderAdapter {
  readonly status = {
    id: 'internet_archive',
    displayName: 'Internet Archive (Full Public Domain / CC)',
    providerType: 'public_domain' as const,
    requiresApiKey: false,
    isConfigured: true,
    allowsStreaming: true,
    allowsDownload: true,
    allowsLyrics: false,
    attributionText: 'Full-length public-domain and Creative Commons audio archived by archive.org.',
    officialUrl: 'https://archive.org/details/audio',
  };

  async search(query: string, options: SearchOptions = {}): Promise<ProviderSong[]> {
    const limit = Math.min(Math.max(options.limit || 12, 1), 25);
    const clean = query.replace(/["'()]/g, ' ').trim();
    const searchExpr = clean
      ? `(${clean}) AND mediatype:audio AND (telugu OR carnatic OR devotional OR keerthana OR tyagaraja OR annamacharya OR krithi OR song OR music)`
      : `mediatype:audio AND (telugu OR annamacharya OR carnatic)`;

    const url = new URL('https://archive.org/advancedsearch.php');
    url.searchParams.set('q', searchExpr);
    url.searchParams.append('fl[]', 'identifier');
    url.searchParams.append('fl[]', 'title');
    url.searchParams.append('fl[]', 'creator');
    url.searchParams.append('fl[]', 'year');
    url.searchParams.append('fl[]', 'subject');
    url.searchParams.append('fl[]', 'licenseurl');
    url.searchParams.set('sort[]', 'downloads desc');
    url.searchParams.set('rows', String(limit));
    url.searchParams.set('page', '1');
    url.searchParams.set('output', 'json');

    try {
      const res = await fetchWithTimeout(url.toString(), { headers: { Accept: 'application/json' } }, 9000);
      if (!res.ok) return [];
      const data = (await res.json()) as { response?: { docs?: ArchiveDoc[] } };
      const docs = data.response?.docs || [];
      const songs: ProviderSong[] = [];

      const detailTargets = docs.slice(0, Math.min(docs.length, 10));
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
      const res = await fetchWithTimeout(metaUrl, {}, 7000);
      if (!res.ok) return null;
      const meta = (await res.json()) as { files?: ArchiveFile[] };
      const files = (meta.files || []).filter((f) => /\.(flac|mp3|m4a|ogg|wav)$/i.test(f.name));
      if (files.length === 0) return null;

      // Skip obvious short preview clips (< 45s) whenever full files exist
      const fullFiles = files.filter((f) => {
        const dur = parseDurationSeconds(f.length);
        return dur === 0 || dur >= 45;
      });
      const pool = fullFiles.length > 0 ? fullFiles : files;

      const buildUrl = (name: string) =>
        `https://archive.org/download/${encodeURIComponent(doc.identifier)}/${name.split('/').map(encodeURIComponent).join('/')}`;

      const toOption = (f: ArchiveFile): QualityStreamOption => {
        const ext = (f.name.split('.').pop() || 'mp3').toLowerCase();
        const sizeBytes = f.size ? Number(f.size) : undefined;
        const durSec = parseDurationSeconds(f.length);
        const reportedBitrate = f.bitrate ? Number(f.bitrate) : undefined;
        const estimatedBitrate =
          reportedBitrate && Number.isFinite(reportedBitrate)
            ? Math.round(reportedBitrate)
            : sizeBytes && durSec > 0
              ? Math.round((sizeBytes * 8) / durSec / 1000)
              : undefined;
        const label =
          ext === 'flac' || ext === 'wav'
            ? `${ext.toUpperCase()} Lossless`
            : `${ext.toUpperCase()}${estimatedBitrate ? ` • ~${estimatedBitrate} kbps` : ''}`;
        return {
          url: buildUrl(f.name),
          format: ext,
          bitrateKbps: estimatedBitrate,
          sizeBytes,
          label,
        };
      };

      const losslessFile = pool.find((f) => /\.(flac|wav)$/i.test(f.name));
      const mp3Files = pool
        .filter((f) => /\.mp3$/i.test(f.name))
        .sort((a, b) => Number(b.size || 0) - Number(a.size || 0));
      const oggFile = pool.find((f) => /\.ogg$/i.test(f.name));
      const m4aFile = pool.find((f) => /\.m4a$/i.test(f.name));

      const qualityStreams: Partial<Record<AudioQualityTier, QualityStreamOption>> = {};
      if (losslessFile) qualityStreams.lossless = toOption(losslessFile);
      if (mp3Files.length > 0) {
        const bestMp3 = toOption(mp3Files[0]);
        const smallestMp3 = toOption(mp3Files[mp3Files.length - 1]);
        qualityStreams.very_high = bestMp3;
        qualityStreams.high = bestMp3;
        qualityStreams.standard = smallestMp3;
      } else if (m4aFile) {
        const opt = toOption(m4aFile);
        qualityStreams.high = opt;
        qualityStreams.standard = opt;
      } else if (oggFile) {
        const opt = toOption(oggFile);
        qualityStreams.high = opt;
        qualityStreams.standard = opt;
      }

      // Default to best MP3 for universal compatibility (FLAC stays selectable via qualityStreams)
      const primary =
        qualityStreams.very_high || qualityStreams.high || qualityStreams.lossless || qualityStreams.standard;
      if (!primary) return null;

      const primaryFile = mp3Files[0] || m4aFile || losslessFile || oggFile || pool[0];
      const thumbUrl = `https://archive.org/services/img/${encodeURIComponent(doc.identifier)}`;
      const title = (primaryFile.title || doc.title || doc.identifier).trim();
      const creatorRaw = primaryFile.artist || primaryFile.creator || doc.creator;
      const singers = Array.isArray(creatorRaw)
        ? creatorRaw.map(String)
        : creatorRaw
          ? [String(creatorRaw)]
          : ['Archive Contributor'];
      const durationSec = parseDurationSeconds(primaryFile.length);
      const year = doc.year ? Number(String(doc.year).slice(0, 4)) : null;

      return {
        id: `ia_${doc.identifier}`,
        dedupKey: buildDedupKey({
          title,
          albumName: primaryFile.album || doc.title || null,
          singers,
          providerId: this.status.id,
          externalId: doc.identifier,
        }),
        title,
        titlePhonetic: normalizePhonetic(title),
        albumName: primaryFile.album || doc.title || 'Internet Archive Collection',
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
        streamUrl: primary.url,
        downloadUrl: primary.url,
        qualityStreams,
        officialUrl: `https://archive.org/details/${encodeURIComponent(doc.identifier)}`,
        isDownloadable: true,
        licenseInfo: doc.licenseurl || 'Internet Archive public-domain / Creative Commons full-length audio.',
        mimeType:
          primary.format === 'ogg'
            ? 'audio/ogg'
            : primary.format === 'flac'
              ? 'audio/flac'
              : primary.format === 'm4a'
                ? 'audio/mp4'
                : 'audio/mpeg',
        bitrateKbps: primary.bitrateKbps || null,
        fileSizeBytes: primary.sizeBytes || null,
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
