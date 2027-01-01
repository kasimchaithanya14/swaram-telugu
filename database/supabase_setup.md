# Supabase / PostgreSQL Migration Guide for RAAGA

RAAGA's Node.js backend runs locally out-of-the-box using built-in SQLite (`node:sqlite`), while keeping full schema parity with PostgreSQL / Supabase in [`postgresql_schema.sql`](./postgresql_schema.sql).

## Deploying to Supabase

1. Create a new Supabase project at [supabase.com](https://supabase.com).
2. Open **SQL Editor** and execute `database/postgresql_schema.sql`.
3. Create Storage buckets (private):
   - `raaga-audio` (max file size 50 MB, MIME: `audio/mpeg`, `audio/mp4`, `audio/flac`, `audio/ogg`, `audio/wav`).
   - `raaga-artwork` (max file size 5 MB, MIME: `image/jpeg`, `image/png`, `image/webp`).
4. Disable public sign-ups under **Authentication → Settings** (RAAGA is a personal single-owner application).
5. Create your single owner account manually and set `role = 'admin'` in the `users` table.
6. Set `DATABASE_URL`, `SUPABASE_URL`, and `SUPABASE_SERVICE_ROLE_KEY` in `backend/.env`.

## Security Notes

- Never put `SUPABASE_SERVICE_ROLE_KEY` or provider API keys in the Flutter mobile app.
- Row Level Security (RLS) restricts playlists, favorites, history, downloads, and settings to the authenticated owner (`auth.uid()`).
- Catalog mutations (`songs`, `artists`, `albums`, `music_providers`) require `role = 'admin'`.
