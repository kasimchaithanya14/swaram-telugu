import crypto from 'node:crypto';
import { normalizePhonetic } from './transliteration';

export interface DedupCandidate {
  title: string;
  movieName?: string | null;
  albumName?: string | null;
  singers?: string[];
  durationMs?: number;
  providerId: string;
  externalId?: string | null;
}

/**
 * Computes a deterministic cross-provider deduplication key.
 * Strips parentheses like "(From 'Pushpa')" and normalizes Telugu transliteration.
 */
export function buildDedupKey(c: DedupCandidate): string {
  const titleNorm = normalizePhonetic(c.title).replace(/\s+/g, '');
  const contextNorm = normalizePhonetic(c.movieName || c.albumName || '').replace(/\s+/g, '');
  const singerNorm = normalizePhonetic((c.singers && c.singers[0]) || '').replace(/\s+/g, '');
  const base = `${titleNorm}|${contextNorm || singerNorm}`;
  if (!titleNorm && c.externalId) {
    return `${c.providerId}:${c.externalId}`;
  }
  return crypto.createHash('sha1').update(base).digest('hex').slice(0, 20);
}

/**
 * Ranks duplicate track entries when merging across providers.
 * Full authorized streams and local admin uploads always take precedence over
 * 30s previews or external-only metadata entries.
 */
export function playbackPriority(mode: string): number {
  switch (mode) {
    case 'local_file':
      return 4;
    case 'full_stream':
      return 3;
    case 'preview_30s':
      return 2;
    case 'external_only':
    default:
      return 1;
  }
}

export function deduplicateSongs<
  T extends {
    dedupKey: string;
    playbackMode: string;
    isDownloadable?: boolean;
    artworkUrl?: string | null;
    lyricsText?: string | null;
  },
>(songs: T[]): T[] {
  const map = new Map<string, T>();
  for (const song of songs) {
    const existing = map.get(song.dedupKey);
    if (!existing) {
      map.set(song.dedupKey, song);
      continue;
    }
    const existingScore =
      playbackPriority(existing.playbackMode) * 10 +
      (existing.isDownloadable ? 3 : 0) +
      (existing.artworkUrl ? 1 : 0);
    const incomingScore =
      playbackPriority(song.playbackMode) * 10 +
      (song.isDownloadable ? 3 : 0) +
      (song.artworkUrl ? 1 : 0);
    if (incomingScore > existingScore) {
      map.set(song.dedupKey, {
        ...existing,
        ...song,
        artworkUrl: song.artworkUrl || existing.artworkUrl,
        lyricsText: song.lyricsText || existing.lyricsText,
      });
    } else {
      map.set(song.dedupKey, {
        ...existing,
        artworkUrl: existing.artworkUrl || song.artworkUrl,
        lyricsText: existing.lyricsText || song.lyricsText,
      });
    }
  }
  return Array.from(map.values());
}
