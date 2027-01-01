# RAAGA — Personal Telugu Music Streaming Application

A completely original, cinematic personal Telugu music streaming & offline listening application built with **Flutter (Dart)** and a **Node.js + TypeScript** API server backed by zero-config **SQLite** (with full **PostgreSQL / Supabase** production schema & RLS policies).

> Name is configurable via `--dart-define=RAAGA_APP_NAME=...`, `backend/.env`, or directly inside **Settings → Branding & Server**.

## Highlights

- **Original Cinematic UI/UX**: Deep midnight black (`#07060B`), velvet burgundy/wine-red gradients, warm saffron-orange accents (`#FF7A3D`), royal amethyst highlights, rounded artwork cards, animated waveform visualizer, dynamic artwork-driven player palette, floating glass capsule bottom dock (Discover, Explore, Radio, My Music, Profile), floating mini-player, full Telugu Unicode typography (`Noto Sans Telugu`), Dark (default) & Light themes.
- **Authorized Online Music Discovery (Zero Fake Streams)**:
  - **iTunes Search API** (no key required): real Telugu movie songs metadata, high-res artwork, licensed 30-second previews, and official Apple Music link.
  - **Internet Archive Audio** (no key required): real full-length public-domain / Creative Commons Telugu, Carnatic & devotional audio with authorized offline downloads.
  - **MusicBrainz** (no key required): open metadata enrichment.
  - **Jamendo API** (optional `JAMENDO_CLIENT_ID`): Creative Commons full streaming & track-licensed downloads.
  - **YouTube Data API v3** (optional `YOUTUBE_API_KEY`): video/metadata discovery **only** — never extracts audio, opens officially in YouTube.
  - **Personal Admin Library**: upload your own authorized audio files & artwork or manage licensed streaming URLs.
- **Telugu + English Transliteration Search**: searching `Butta Bomma` or `బుట్ట బొమ్మ` matches the same track across song, movie, singer, music director, lyricist, album, and actor fields.
- **Advanced Background Audio Player**: `just_audio` + `audio_service` + `audio_session` with lock-screen controls, notification controls, Bluetooth/headset controls, phone-call interruption handling, gapless queue, shuffle, repeat one/all, seek, volume, and auto-resume from last position.
- **Offline Download Manager**: authorized-only downloads with HTTP Range pause/resume, cancel, retry, progress, storage usage, deletion, and offline playback.
- **Personal Library & Playlists**: Liked Songs, Downloaded Songs, Recently Played, Most Played, unlimited custom playlists with drag-to-reorder, create/rename/delete/play/shuffle.
- **Personal Radio**: seed continuous playback by song, singer, music director, movie, genre, or playlist with clear `Local` vs `Provider` recommendation labels.
- **Protected Admin Console**: single-owner scrypt + HMAC-SHA256 authenticated upload & management console with broken-stream availability checker.

## Repository Layout

```
swaram telugu/
├── app/                   # Flutter app (Android primary, iOS & Web ready)
├── backend/               # Node.js + TypeScript API server (node:sqlite + Express)
├── database/              # PostgreSQL / Supabase schema & RLS setup guide
└── docs/                  # Architecture, API integrations, build & test docs
```

## Quick Start

### 1. Start the Backend Server

```powershell
cd backend
Copy-Item .env.example .env
npm install
npm run dev
```

API runs at `http://localhost:4000` (health check: `GET /health`).

### 2. Run Backend Tests

```powershell
cd backend
npm test
```

### 3. Run the Flutter App

```powershell
cd app
D:\flutter\bin\flutter.bat pub get
D:\flutter\bin\flutter.bat run
```

See [`docs/BUILD_AND_INSTALL.md`](./docs/BUILD_AND_INSTALL.md) for Android APK / App Bundle build steps (requires JDK 17 + Android SDK / Android Studio).
