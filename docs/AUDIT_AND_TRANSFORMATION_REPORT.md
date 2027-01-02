# SWARAA — Complete Project Audit & Transformation Report

## 1. Project Discovered
- **Frontend**: Flutter 3.50.4 / Dart 3.14.4 (`app/lib/`, 27 Dart files, 14 screens + reusable design system, Android & Web targets)
- **Backend**: Node.js v26 + TypeScript + Express (`backend/src/`, 28 TS files, native `node:sqlite` + PostgreSQL/Supabase schema parity)
- **Integrations**: YouTube Data API v3 (Official IFrame Embed), Radio Browser (16 live HTTPS MP3 Telugu FM stations), Spotify OAuth 2.0 PKCE + Web Playback SDK, iTunes Search API (disabled by default to eliminate 30s previews), Internet Archive, Jamendo, MusicBrainz, opt-in LRCLIB, and Personal Admin Library.
- **Dependencies**: `npm audit --omit=dev` → **0 vulnerabilities**.

## 2. Problems Identified & Fixed

### Security Hardening (`P0`)
- Added [`security.ts`](../backend/src/middleware/security.ts) middleware applying `X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`, and disabling `X-Powered-By`.
- Fixed **reflected XSS** in `/api/spotify/callback` by HTML-escaping `error`, token exchange response bodies, and caught error text.
- Added **brute-force rate limiting** (`15 attempts / 15 min` per IP) on `POST /api/auth/login`.
- Added strict **URL protocol validation (`http:` / `https:` only)** in `POST /api/admin/songs` to block `javascript:` / unsafe URIs.
- Blocked system root paths (`C:\Windows`, `C:\Program Files`, `/etc`, `/bin`, `/usr`, `/system`) in `POST /api/admin/import-folder`.
- Added startup security warnings when default `TOKEN_SECRET` or `OWNER_PASSWORD` values are used.
- Confirmed zero personal keys (`SPOTIFY_CLIENT_ID`, `SPOTIFY_CLIENT_SECRET`, `YOUTUBE_API_KEY`, `.env`, `.db`) exist in Git or commit history.

### Performance & Reliability (`P1`)
- Added **6-hour in-memory TTL cache** on `GET /api/youtube/resolve` to protect YouTube Data API's 10,000 daily quota against duplicate queries.
- Enabled strong static caching (`maxAge: '7d'`, `etag: true`, `acceptRanges: true`) on `/uploads/*` for instant artwork/audio replay and range seeking.
- Added **graceful `SIGINT` / `SIGTERM` shutdown** flushing SQLite WAL cleanly before exit.
- Added automatic stream retry (3 attempts) + expired URL refresh hook in `audio_player_service.dart`, and integrity verification on downloads in `download_manager.dart`.

### UI/UX, Features & Accessibility (`P2`)
- **Upgraded `YouTubeEmbedScreen` into a full continuous queue player**: added `queue` support, **`◀ Prev`**, **`Next ▶`**, **`Shuffle`**, **`Like`**, **`Share`**, track index (`1 / N`), and an interactive **`Up Next` tracklist** right below the official player — wired from Discover, Explore, Search, Radio, Library, Artist, Album, Playlist, and Profile.
- **Added Quick Vibe Filter Strip** on Discover (`Trending`, `Melody`, `Mass Beats`, `Romantic`, `90s Hits`, `Devotional`, `Soundtracks`) in alternating Black & Light Yellow.
- **Added Search Clear button (`×`)** and accessible button tooltips across the player, search, and embed screens.
- **Harmonized entire app to Black & Light Yellow** (default light theme `#FFFBE6` / `#FFF3B8` + matte obsidian `#141411` + sunlit yellow `#F5C518` / `#FFE57F`).
- **Fixed classic FM Tuner Radio** (`radio_screen.dart`): digital MHz readout, interactive needle dial, `PREV` / `PLAY` / `NEXT`, 6 programmable memory presets, volume/mute, and 16 live 24/7 audio-only Telugu FM stations.
- Cleaned up analyzer `use_build_context_synchronously` and `prefer_const_constructors` infos in `radio_screen.dart` and `youtube_frame_stub.dart`.

## 3. Honest Limitations & Next Steps
- **Android APK / AAB compilation** requires installing **JDK 17 + Android Studio / Android SDK** (skipped per earlier preference); build steps are in `docs/BUILD_AND_INSTALL.md`.
- **`flutter test`** is blocked on this Windows PC by Smart App Control on `flutter_tester.exe` (not bypassed).
- **Spotify API**: OAuth PKCE works, but Spotify returns `403` unless the app owner account has Spotify Premium.
- **YouTube background/lock-screen audio**: Free YouTube pauses embedded videos when locked (native lock-screen audio works for local MP3/FLAC/M4A files, offline downloads, and all 16 live FM radio stations).
- **Production deployment**: Set strong random `TOKEN_SECRET` and `OWNER_PASSWORD` in `backend/.env`, restrict CORS origin to your deployed domain, and switch database to Supabase PostgreSQL via `database/postgresql_schema.sql`.
