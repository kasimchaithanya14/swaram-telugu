import path from 'node:path';
import dotenv from 'dotenv';

dotenv.config();

const rootDir = path.resolve(__dirname, '..');

export const config = {
  appName: process.env.APP_NAME || 'SWARAA',
  port: Number(process.env.PORT || 4000),
  host: process.env.HOST || '0.0.0.0',
  publicBaseUrl: (process.env.PUBLIC_BASE_URL || `http://localhost:${process.env.PORT || 4000}`).replace(/\/+$/, ''),
  ownerUsername: process.env.OWNER_USERNAME || 'swaraa_owner',
  ownerDisplayName: process.env.OWNER_DISPLAY_NAME || 'SWARAA Listener',
  ownerPassword: process.env.OWNER_PASSWORD || 'raaga-personal-2027',
  tokenSecret: process.env.TOKEN_SECRET || 'raaga-dev-secret-change-in-production-2027',
  sqliteDbPath: path.resolve(rootDir, process.env.SQLITE_DB_PATH || './data/raaga.db'),
  uploadDir: path.resolve(rootDir, process.env.UPLOAD_DIR || './data/uploads'),
  jamendoClientId: process.env.JAMENDO_CLIENT_ID || '',
  youtubeApiKey: process.env.YOUTUBE_API_KEY || '',
  spotifyClientId: process.env.SPOTIFY_CLIENT_ID || '',
  spotifyClientSecret: process.env.SPOTIFY_CLIENT_SECRET || '',
  spotifyRedirectUri:
    process.env.SPOTIFY_REDIRECT_URI ||
    `http://127.0.0.1:${process.env.PORT || 4000}/api/spotify/callback`,
  musicBrainzUserAgent:
    process.env.MUSICBRAINZ_USER_AGENT || 'RAAGA-Personal-Music-App/1.0 (https://localhost/raaga)',
  enableLrclibLyrics: String(process.env.ENABLE_LRCLIB_LYRICS || 'false').toLowerCase() === 'true',
  isPostgresConfigured: Boolean(process.env.DATABASE_URL),
};
