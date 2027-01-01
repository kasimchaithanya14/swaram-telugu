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

## Connecting Your Own Spotify Account (Full-Length Main Telugu Songs)

SWARAA includes an official **Spotify Web API + OAuth 2.0 + Web Playback SDK / Spotify Connect** integration (`backend/src/providers/spotify.ts`, `backend/src/routes/spotify.ts`).

1. Go to [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard) and click **Create App**.
2. Add this exact **Redirect URI**:
   ```
   http://127.0.0.1:4000/api/spotify/callback
   ```
3. Copy your **Client ID** and **Client Secret** into `backend/.env`:
   ```env
   SPOTIFY_CLIENT_ID=your_client_id
   SPOTIFY_CLIENT_SECRET=your_client_secret
   SPOTIFY_REDIRECT_URI=http://127.0.0.1:4000/api/spotify/callback
   ```
4. Restart the backend (`npm run dev`), open **Settings → Connect Spotify Account**, and click **Connect Spotify**.
   - **Spotify Premium**: unlocks full-length streaming via the official Spotify Web Playback SDK & Spotify Connect.
   - **Spotify Free**: syncs catalog search, playlists, liked songs, and **Open Official** links.
   - Offline MP3 downloading is prohibited by Spotify DRM/Terms.

## Adding Other Credentials

Set keys only in `backend/.env` (never inside the Flutter app):

```env
JAMENDO_CLIENT_ID=your_key_here
YOUTUBE_API_KEY=your_key_here
ENABLE_LRCLIB_LYRICS=false
```

Restart the backend server; `/api/discover/providers` and **Settings → Connected Music Sources** automatically reflect active status.

## Spotify & Commercial Streaming Licensing Note

Spotify, YouTube Music, JioSaavn, Gaana, and Apple Music full-length catalogs require official commercial licensing/SDK subscriptions and restrict in-app redistribution or offline caching. RAAGA integrates **discovery + official deep-linking** cleanly without attempting to bypass DRM or subscription walls.
