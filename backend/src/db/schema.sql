-- RAAGA Local SQLite Schema (parity with database/postgresql_schema.sql)

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL DEFAULT 'Listener',
  email TEXT UNIQUE,
  password_hash TEXT NOT NULL,
  avatar_url TEXT,
  role TEXT NOT NULL DEFAULT 'owner' CHECK (role IN ('owner', 'admin')),
  preferred_lang TEXT NOT NULL DEFAULT 'en',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS music_providers (
  id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  provider_type TEXT NOT NULL,
  is_enabled INTEGER NOT NULL DEFAULT 1,
  requires_api_key INTEGER NOT NULL DEFAULT 0,
  is_configured INTEGER NOT NULL DEFAULT 1,
  allows_streaming INTEGER NOT NULL DEFAULT 0,
  allows_download INTEGER NOT NULL DEFAULT 0,
  allows_lyrics INTEGER NOT NULL DEFAULT 0,
  attribution_text TEXT,
  official_url TEXT,
  config_json TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS artists (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  name_telugu TEXT,
  normalized_key TEXT NOT NULL UNIQUE,
  roles_json TEXT NOT NULL DEFAULT '["singer"]',
  image_url TEXT,
  biography TEXT,
  external_ids_json TEXT NOT NULL DEFAULT '{}',
  popularity_score INTEGER NOT NULL DEFAULT 0,
  is_favorite INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS albums (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  title_telugu TEXT,
  movie_name TEXT,
  movie_name_telugu TEXT,
  normalized_key TEXT NOT NULL UNIQUE,
  release_year INTEGER,
  release_date TEXT,
  artwork_url TEXT,
  music_director TEXT,
  music_director_id TEXT REFERENCES artists(id) ON DELETE SET NULL,
  language TEXT NOT NULL DEFAULT 'Telugu',
  genre TEXT,
  provider_id TEXT REFERENCES music_providers(id) ON DELETE SET NULL,
  external_id TEXT,
  official_url TEXT,
  is_saved INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS music_categories (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  title_telugu TEXT,
  subtitle TEXT,
  category_type TEXT NOT NULL,
  accent_color TEXT NOT NULL DEFAULT '#E86A33',
  cover_url TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  search_query TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS songs (
  id TEXT PRIMARY KEY,
  dedup_key TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  title_telugu TEXT,
  title_phonetic TEXT,
  movie_name TEXT,
  movie_name_telugu TEXT,
  album_id TEXT REFERENCES albums(id) ON DELETE SET NULL,
  album_name TEXT,
  singers_json TEXT NOT NULL DEFAULT '[]',
  music_director TEXT,
  lyricist TEXT,
  actors_json TEXT NOT NULL DEFAULT '[]',
  duration_ms INTEGER NOT NULL DEFAULT 0,
  release_year INTEGER,
  language TEXT NOT NULL DEFAULT 'Telugu',
  genre TEXT,
  moods_json TEXT NOT NULL DEFAULT '[]',
  artwork_url TEXT,
  provider_id TEXT NOT NULL REFERENCES music_providers(id),
  external_id TEXT,
  playback_mode TEXT NOT NULL CHECK (playback_mode IN ('full_stream', 'preview_30s', 'external_only', 'local_file')),
  stream_url TEXT,
  download_url TEXT,
  official_url TEXT,
  quality_urls_json TEXT NOT NULL DEFAULT '{}',
  is_downloadable INTEGER NOT NULL DEFAULT 0,
  license_info TEXT,
  mime_type TEXT,
  bitrate_kbps INTEGER,
  file_size_bytes INTEGER,
  lyrics_text TEXT,
  lyrics_telugu TEXT,
  lyrics_translit TEXT,
  lyrics_synced_lrc TEXT,
  lyrics_source TEXT,
  play_count INTEGER NOT NULL DEFAULT 0,
  is_available INTEGER NOT NULL DEFAULT 1,
  last_checked_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_songs_provider ON songs(provider_id, external_id);
CREATE INDEX IF NOT EXISTS idx_songs_album ON songs(album_id);
CREATE INDEX IF NOT EXISTS idx_songs_year ON songs(release_year DESC);
CREATE INDEX IF NOT EXISTS idx_songs_play_count ON songs(play_count DESC);

CREATE TABLE IF NOT EXISTS song_categories (
  song_id TEXT NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
  category_id TEXT NOT NULL REFERENCES music_categories(id) ON DELETE CASCADE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (song_id, category_id)
);

CREATE TABLE IF NOT EXISTS playlists (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  cover_url TEXT,
  is_auto INTEGER NOT NULL DEFAULT 0,
  auto_key TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE(user_id, auto_key)
);

CREATE TABLE IF NOT EXISTS playlist_songs (
  playlist_id TEXT NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
  song_id TEXT NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
  position INTEGER NOT NULL DEFAULT 0,
  added_at TEXT NOT NULL,
  PRIMARY KEY (playlist_id, song_id)
);

CREATE TABLE IF NOT EXISTS favorites (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  song_id TEXT NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL,
  PRIMARY KEY (user_id, song_id)
);

CREATE TABLE IF NOT EXISTS listening_history (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  song_id TEXT NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
  played_at TEXT NOT NULL,
  duration_played_ms INTEGER NOT NULL DEFAULT 0,
  completed INTEGER NOT NULL DEFAULT 0,
  source_context TEXT
);

CREATE INDEX IF NOT EXISTS idx_history_user_time ON listening_history(user_id, played_at DESC);

CREATE TABLE IF NOT EXISTS search_history (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  query TEXT NOT NULL,
  result_count INTEGER NOT NULL DEFAULT 0,
  searched_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS downloads (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  song_id TEXT NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
  status TEXT NOT NULL,
  progress REAL NOT NULL DEFAULT 0,
  local_path TEXT,
  file_size_bytes INTEGER NOT NULL DEFAULT 0,
  bytes_downloaded INTEGER NOT NULL DEFAULT 0,
  quality TEXT NOT NULL DEFAULT 'high',
  error_message TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE(user_id, song_id)
);

CREATE TABLE IF NOT EXISTS app_settings (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  key TEXT NOT NULL,
  value_json TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (user_id, key)
);
