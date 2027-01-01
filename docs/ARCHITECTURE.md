# RAAGA Architecture & Design Specification

## 1. Technology Reasoning

| Layer | Choice | Reasoning |
| --- | --- | --- |
| Mobile Frontend | **Flutter 3.50+ (Dart)** | Native compilation for Android (and future iOS & Web), superior custom shaders/gradients/animations for cinematic UI, mature background audio ecosystem (`just_audio` + `audio_service`). |
| Audio Engine | `just_audio` + `audio_service` + `audio_session` | Foreground media service, lock-screen & notification controls, Bluetooth/headset buttons, audio focus / phone-call interruptions, gapless queues, local file + HTTPS streaming. |
| Local Persistence | `sqflite` + `shared_preferences` | Stores offline downloaded track metadata, local file paths, and playback resume checkpoints without internet access (with graceful Web fallback). |
| Backend API | **Node.js + TypeScript + Express** | Keeps all provider API credentials strictly server-side, handles cross-provider search aggregation, Telugu transliteration, deduplication, admin uploads, and auth. |
| Runtime Database | **Built-in `node:sqlite`** | Zero-config local SQLite in Node 22+/26+ with no native C++ build toolchain needed on Windows. |
| Production Database | **PostgreSQL / Supabase** | Full schema parity provided in `database/postgresql_schema.sql` with `pg_trgm` fuzzy search, triggers, and Row Level Security (RLS). |

## 2. Original Visual Design Language

RAAGA does **not** copy Spotify, Apple Music, or YouTube Music:
- **Canvas**: Deep midnight obsidian (`#07060B`) with radial velvet burgundy / wine-red atmospheric lighting (`#3E0C20` / `#6B1432`).
- **Accents**: Warm saffron-orange (`#FF7A3D`) primary energy + amber glow (`#FFA552`) + royal amethyst (`#9B5DE5`) secondary highlights.
- **Light Theme**: "Ivory Dawn" warm cream (`#FBF5EF`) with deep wine ink (`#1E0D16`) and burnt saffron (`#D6511A`).
- **Typography**: `Sora` display headers + `Plus Jakarta Sans` body + `Noto Sans Telugu` for balanced Telugu Unicode script rendering.
- **Navigation**: Floating blurred glass capsule dock (5 tabs: Discover, Explore, Radio, My Music, Profile) with an animated glowing saffron selection pill and a stacked floating mini-player directly above it.

## 3. Cross-Provider Deduplication Strategy

Every track from every provider passes through `backend/src/services/dedup.ts`:
1. Normalizes title (handles Telugu Unicode → Latin phonetics, removes parenthetical tags like `(From "Pushpa")`, folds vowel/consonant spelling variants such as `aa`/`a`, `ee`/`i`, `bh`/`b`).
2. Combines normalized title + movie/album (or primary singer) into a SHA-1 `dedup_key`.
3. Keeps the highest playback priority entry: `local_file` (4) > `full_stream` (3) > `preview_30s` (2) > `external_only` (1), while preserving the richest artwork and lyrics fields.
