# Authorized Music Provider Integrations

RAAGA strictly respects copyright, DRM, and platform Terms of Service. **No fake streaming results are shown as real music.** Audio is never extracted from YouTube or bypassed from Spotify/Apple Music.

| Provider ID | Display Name | API Key Needed? | Playback Mode | Offline Downloads? | Notes |
| --- | --- | --- | --- | --- | --- |
| `admin_local` | Personal Library (Admin / Uploads) | No | `local_file` / `full_stream` | Yes (admin toggle) | Owner-uploaded audio files or authorized HTTPS streaming URLs. |
| `internet_archive` | Internet Archive (Public Domain / CC) | No | `full_stream` | Yes | Real full-length Telugu devotional, Annamacharya, Carnatic & classical recordings. |
| `itunes` | iTunes Catalog (30s Previews) | No | `preview_30s` | **No** | Real official Apple catalog metadata, 600×600 artwork, licensed 30s previews + "Open Official" Apple Music link. |
| `musicbrainz` | MusicBrainz Metadata | No | Metadata only | No | Open enrichment for composers, lyricists, albums, release years. |
| `jamendo` | Jamendo (Creative Commons) | **Yes** (`JAMENDO_CLIENT_ID`) | `full_stream` | Only if track sets `audiodownload_allowed=true` | Free developer key at [devportal.jamendo.com](https://devportal.jamendo.com/). |
| `youtube_meta` | YouTube Data API v3 | **Yes** (`YOUTUBE_API_KEY`) | `external_only` | **No** | Strictly video/metadata discovery; opens official YouTube URL externally. Never extracts audio. |
| `lrclib` | LRCLIB Lyrics (Optional) | Opt-in flag (`ENABLE_LRCLIB_LYRICS=true`) | Lyrics only | N/A | Disabled by default. Admin-provided lyrics always take priority. Copyrighted sites are never scraped. |

## Adding Credentials

Set keys only in `backend/.env` (never inside the Flutter app):

```env
JAMENDO_CLIENT_ID=your_key_here
YOUTUBE_API_KEY=your_key_here
ENABLE_LRCLIB_LYRICS=false
```

Restart the backend server; `/api/discover/providers` and **Settings → Connected Music Sources** automatically reflect active status.

## Spotify & Commercial Streaming Licensing Note

Spotify, YouTube Music, JioSaavn, Gaana, and Apple Music full-length catalogs require official commercial licensing/SDK subscriptions and restrict in-app redistribution or offline caching. RAAGA integrates **discovery + official deep-linking** cleanly without attempting to bypass DRM or subscription walls.
