-- ============================================================================
-- RAAGA — Production PostgreSQL / Supabase Database Schema
-- Primary personal Telugu music application schema with full relationships,
-- indexes, deduplication keys, audit timestamps, and Row Level Security (RLS).
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- ----------------------------------------------------------------------------
-- 1. USERS (Single personal account + optional admin flag; no public signup)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    username        TEXT NOT NULL UNIQUE,
    display_name    TEXT NOT NULL DEFAULT 'Listener',
    email           TEXT UNIQUE,
    password_hash   TEXT NOT NULL,
    avatar_url      TEXT,
    role            TEXT NOT NULL DEFAULT 'owner' CHECK (role IN ('owner', 'admin')),
    preferred_lang  TEXT NOT NULL DEFAULT 'en' CHECK (preferred_lang IN ('en', 'te', 'both')),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 2. MUSIC PROVIDERS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS music_providers (
    id                  TEXT PRIMARY KEY,              -- e.g. 'admin_local', 'internet_archive', 'itunes', 'jamendo', 'youtube_meta'
    display_name        TEXT NOT NULL,
    provider_type       TEXT NOT NULL CHECK (provider_type IN ('local', 'public_domain', 'licensed_api', 'preview_catalog', 'metadata_only')),
    is_enabled          BOOLEAN NOT NULL DEFAULT TRUE,
    requires_api_key    BOOLEAN NOT NULL DEFAULT FALSE,
    is_configured       BOOLEAN NOT NULL DEFAULT TRUE,
    allows_streaming    BOOLEAN NOT NULL DEFAULT FALSE,
    allows_download     BOOLEAN NOT NULL DEFAULT FALSE,
    allows_lyrics       BOOLEAN NOT NULL DEFAULT FALSE,
    attribution_text    TEXT,
    official_url        TEXT,
    config_json         JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 3. ARTISTS (Singers, Music Directors, Lyricists, Actors)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS artists (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name                TEXT NOT NULL,
    name_telugu         TEXT,
    normalized_key      TEXT NOT NULL UNIQUE,
    roles               TEXT[] NOT NULL DEFAULT ARRAY['singer'], -- singer, music_director, lyricist, actor
    image_url           TEXT,
    biography           TEXT,
    external_ids        JSONB NOT NULL DEFAULT '{}'::jsonb,
    popularity_score    INTEGER NOT NULL DEFAULT 0,
    is_favorite         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_artists_name_trgm ON artists USING GIN (name gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_artists_telugu_trgm ON artists USING GIN (COALESCE(name_telugu, '') gin_trgm_ops);

-- ----------------------------------------------------------------------------
-- 4. ALBUMS / MOVIE SOUNDTRACKS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS albums (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title               TEXT NOT NULL,
    title_telugu        TEXT,
    movie_name          TEXT,
    movie_name_telugu   TEXT,
    normalized_key      TEXT NOT NULL UNIQUE,
    release_year        INTEGER,
    release_date        DATE,
    artwork_url         TEXT,
    music_director      TEXT,
    music_director_id   UUID REFERENCES artists(id) ON DELETE SET NULL,
    language            TEXT NOT NULL DEFAULT 'Telugu',
    genre               TEXT,
    provider_id         TEXT REFERENCES music_providers(id) ON DELETE SET NULL,
    external_id         TEXT,
    official_url        TEXT,
    is_saved            BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_albums_year ON albums(release_year DESC);
CREATE INDEX IF NOT EXISTS idx_albums_title_trgm ON albums USING GIN (title gin_trgm_ops);

-- ----------------------------------------------------------------------------
-- 5. MUSIC CATEGORIES (Discover & Explore collections)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS music_categories (
    id              TEXT PRIMARY KEY,
    title           TEXT NOT NULL,
    title_telugu    TEXT,
    subtitle        TEXT,
    category_type   TEXT NOT NULL CHECK (category_type IN ('section', 'mood', 'decade', 'genre', 'editorial')),
    accent_color    TEXT DEFAULT '#E86A33',
    cover_url       TEXT,
    sort_order      INTEGER NOT NULL DEFAULT 0,
    search_query    TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 6. SONGS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS songs (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dedup_key           TEXT NOT NULL UNIQUE,          -- normalized(title + movie/album + primary_artist)
    title               TEXT NOT NULL,
    title_telugu        TEXT,
    title_phonetic      TEXT,
    movie_name          TEXT,
    movie_name_telugu   TEXT,
    album_id            UUID REFERENCES albums(id) ON DELETE SET NULL,
    album_name          TEXT,
    singers             TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    music_director      TEXT,
    lyricist            TEXT,
    actors              TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    duration_ms         INTEGER NOT NULL DEFAULT 0,
    release_year        INTEGER,
    language            TEXT NOT NULL DEFAULT 'Telugu',
    genre               TEXT,
    moods               TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    artwork_url         TEXT,
    provider_id         TEXT NOT NULL REFERENCES music_providers(id) ON DELETE RESTRICT,
    external_id         TEXT,
    playback_mode       TEXT NOT NULL CHECK (playback_mode IN ('full_stream', 'preview_30s', 'external_only', 'local_file')),
    stream_url          TEXT,
    download_url        TEXT,
    official_url        TEXT,
    is_downloadable     BOOLEAN NOT NULL DEFAULT FALSE,
    license_info        TEXT,
    mime_type           TEXT,
    bitrate_kbps        INTEGER,
    file_size_bytes     BIGINT,
    lyrics_text         TEXT,
    lyrics_telugu       TEXT,
    lyrics_translit     TEXT,
    lyrics_synced_lrc   TEXT,
    lyrics_source       TEXT,
    play_count          INTEGER NOT NULL DEFAULT 0,
    is_available        BOOLEAN NOT NULL DEFAULT TRUE,
    last_checked_at     TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_songs_provider ON songs(provider_id, external_id);
CREATE INDEX IF NOT EXISTS idx_songs_album ON songs(album_id);
CREATE INDEX IF NOT EXISTS idx_songs_year ON songs(release_year DESC);
CREATE INDEX IF NOT EXISTS idx_songs_play_count ON songs(play_count DESC);
CREATE INDEX IF NOT EXISTS idx_songs_title_trgm ON songs USING GIN (title gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_songs_phonetic_trgm ON songs USING GIN (COALESCE(title_phonetic, '') gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_songs_movie_trgm ON songs USING GIN (COALESCE(movie_name, '') gin_trgm_ops);

CREATE TABLE IF NOT EXISTS song_categories (
    song_id     UUID NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
    category_id TEXT NOT NULL REFERENCES music_categories(id) ON DELETE CASCADE,
    sort_order  INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (song_id, category_id)
);

CREATE TABLE IF NOT EXISTS song_artists (
    song_id     UUID NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
    artist_id   UUID NOT NULL REFERENCES artists(id) ON DELETE CASCADE,
    role        TEXT NOT NULL DEFAULT 'singer',
    PRIMARY KEY (song_id, artist_id, role)
);

-- ----------------------------------------------------------------------------
-- 7. PLAYLISTS & PLAYLIST SONGS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS playlists (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name            TEXT NOT NULL,
    description     TEXT,
    cover_url       TEXT,
    is_auto         BOOLEAN NOT NULL DEFAULT FALSE,
    auto_key        TEXT,                              -- 'recently_played', 'most_played', 'favorites', 'downloaded'
    sort_order      INTEGER NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, auto_key)
);

CREATE TABLE IF NOT EXISTS playlist_songs (
    playlist_id     UUID NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
    song_id         UUID NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
    position        INTEGER NOT NULL DEFAULT 0,
    added_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (playlist_id, song_id)
);

CREATE INDEX IF NOT EXISTS idx_playlist_songs_order ON playlist_songs(playlist_id, position);

-- ----------------------------------------------------------------------------
-- 8. FAVORITES (Liked Songs)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS favorites (
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    song_id     UUID NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, song_id)
);

-- ----------------------------------------------------------------------------
-- 9. LISTENING HISTORY
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS listening_history (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    song_id         UUID NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
    played_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    duration_played_ms INTEGER NOT NULL DEFAULT 0,
    completed       BOOLEAN NOT NULL DEFAULT FALSE,
    source_context  TEXT                               -- 'discover', 'search', 'playlist', 'radio', 'album', 'offline'
);

CREATE INDEX IF NOT EXISTS idx_history_user_time ON listening_history(user_id, played_at DESC);

-- ----------------------------------------------------------------------------
-- 10. SEARCH HISTORY
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS search_history (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    query       TEXT NOT NULL,
    result_count INTEGER NOT NULL DEFAULT 0,
    searched_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_search_history_time ON search_history(user_id, searched_at DESC);

-- ----------------------------------------------------------------------------
-- 11. DOWNLOADS (Authorized offline tracking)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS downloads (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    song_id         UUID NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
    status          TEXT NOT NULL CHECK (status IN ('queued', 'downloading', 'paused', 'completed', 'failed', 'cancelled')),
    progress        NUMERIC(5,2) NOT NULL DEFAULT 0,
    local_path      TEXT,
    file_size_bytes BIGINT NOT NULL DEFAULT 0,
    bytes_downloaded BIGINT NOT NULL DEFAULT 0,
    quality         TEXT NOT NULL DEFAULT 'high',
    error_message   TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, song_id)
);

-- ----------------------------------------------------------------------------
-- 12. APP SETTINGS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app_settings (
    user_id             UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    key                 TEXT NOT NULL,
    value_json          JSONB NOT NULL,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, key)
);

-- ----------------------------------------------------------------------------
-- 13. UPDATED_AT TRIGGER
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE tbl TEXT;
BEGIN
    FOR tbl IN SELECT unnest(ARRAY['users','music_providers','artists','albums','songs','playlists','downloads','app_settings'])
    LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated ON %I', tbl, tbl);
        EXECUTE format('CREATE TRIGGER trg_%I_updated BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at()', tbl, tbl);
    END LOOP;
END $$;

-- ----------------------------------------------------------------------------
-- 14. SUPABASE ROW LEVEL SECURITY (RLS)
-- ----------------------------------------------------------------------------
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE playlists ENABLE ROW LEVEL SECURITY;
ALTER TABLE playlist_songs ENABLE ROW LEVEL SECURITY;
ALTER TABLE favorites ENABLE ROW LEVEL SECURITY;
ALTER TABLE listening_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE search_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE downloads ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE songs ENABLE ROW LEVEL SECURITY;
ALTER TABLE artists ENABLE ROW LEVEL SECURITY;
ALTER TABLE albums ENABLE ROW LEVEL SECURITY;
ALTER TABLE music_providers ENABLE ROW LEVEL SECURITY;
ALTER TABLE music_categories ENABLE ROW LEVEL SECURITY;

-- Personal owner access policies
CREATE POLICY owner_users ON users FOR ALL USING (auth.uid() = id);
CREATE POLICY owner_playlists ON playlists FOR ALL USING (auth.uid() = user_id);
CREATE POLICY owner_playlist_songs ON playlist_songs FOR ALL USING (
    EXISTS (SELECT 1 FROM playlists p WHERE p.id = playlist_songs.playlist_id AND p.user_id = auth.uid())
);
CREATE POLICY owner_favorites ON favorites FOR ALL USING (auth.uid() = user_id);
CREATE POLICY owner_history ON listening_history FOR ALL USING (auth.uid() = user_id);
CREATE POLICY owner_search_history ON search_history FOR ALL USING (auth.uid() = user_id);
CREATE POLICY owner_downloads ON downloads FOR ALL USING (auth.uid() = user_id);
CREATE POLICY owner_settings ON app_settings FOR ALL USING (auth.uid() = user_id);

-- Catalog read access for authenticated owner; writes limited to admin role
CREATE POLICY read_songs ON songs FOR SELECT USING (auth.role() = 'authenticated');
CREATE POLICY admin_songs ON songs FOR ALL USING (
    EXISTS (SELECT 1 FROM users u WHERE u.id = auth.uid() AND u.role = 'admin')
);
CREATE POLICY read_artists ON artists FOR SELECT USING (auth.role() = 'authenticated');
CREATE POLICY read_albums ON albums FOR SELECT USING (auth.role() = 'authenticated');
CREATE POLICY read_providers ON music_providers FOR SELECT USING (auth.role() = 'authenticated');
CREATE POLICY read_categories ON music_categories FOR SELECT USING (auth.role() = 'authenticated');
