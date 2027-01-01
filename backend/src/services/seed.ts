import crypto from 'node:crypto';
import { config } from '../config';
import { getDb, nowIso } from '../db/database';
import { hashPassword } from '../middleware/auth';
import { providerRegistry } from '../providers/registry';

export const DISCOVER_CATEGORIES = [
  { id: 'trending', title: 'Trending Telugu Songs', titleTe: 'ట్రెండింగ్ తెలుగు పాటలు', type: 'section', accent: '#E86A33', query: 'latest telugu hit songs', order: 1 },
  { id: 'latest', title: 'Latest Telugu Releases', titleTe: 'కొత్త తెలుగు విడుదలలు', type: 'section', accent: '#C84B31', query: 'new telugu movie songs 2025', order: 2 },
  { id: 'popular_albums', title: 'Popular Telugu Albums', titleTe: 'ప్రముఖ తెలుగు ఆల్బమ్స్', type: 'section', accent: '#8E244D', query: 'telugu soundtrack album', order: 3 },
  { id: 'evergreen', title: 'Evergreen Telugu Classics', titleTe: 'ఎవర్‌గ్రీన్ తెలుగు క్లాసిక్స్', type: 'section', accent: '#A64B2A', query: 'SP Balasubrahmanyam telugu classic', order: 4 },
  { id: 'hits_90s', title: '90s Telugu Hits', titleTe: '90ల తెలుగు హిట్స్', type: 'decade', accent: '#7B2CBF', query: '90s telugu melody songs', order: 5 },
  { id: 'romantic', title: 'Romantic Telugu Songs', titleTe: 'రొమాంటిక్ తెలుగు పాటలు', type: 'mood', accent: '#C02942', query: 'romantic telugu love songs', order: 6 },
  { id: 'melody', title: 'Melody Collection', titleTe: 'మెలోడీ కలెక్షన్', type: 'mood', accent: '#9B36B5', query: 'telugu melody sid sriram', order: 7 },
  { id: 'mass_beats', title: 'Mass Beats', titleTe: 'మాస్ బీట్స్', type: 'mood', accent: '#F26419', query: 'telugu mass dance songs dsp', order: 8 },
  { id: 'folk', title: 'Telugu Folk Songs', titleTe: 'తెలుగు జానపద గీతాలు', type: 'genre', accent: '#D97706', query: 'telugu folk janapada songs', order: 9 },
  { id: 'devotional', title: 'Telugu Devotional Songs', titleTe: 'తెలుగు భక్తి గీతాలు', type: 'genre', accent: '#E09F3E', query: 'telugu devotional annamacharya', order: 10 },
  { id: 'sad', title: 'Sad and Emotional Songs', titleTe: 'బాధాకరమైన & ఎమోషనల్ పాటలు', type: 'mood', accent: '#5A189A', query: 'telugu sad melody songs', order: 11 },
  { id: 'love_failure', title: 'Love Failure Songs', titleTe: 'లవ్ ఫెయిల్యూర్ పాటలు', type: 'mood', accent: '#6F1D3A', query: 'telugu breakup love songs', order: 12 },
  { id: 'instrumental', title: 'Instrumental Music', titleTe: 'ఇన్స్ట్రుమెంటల్ సంగీతం', type: 'genre', accent: '#3D5A80', query: 'carnatic flute veena instrumental', order: 13 },
  { id: 'top_singers', title: 'Top Telugu Singers', titleTe: 'ప్రముఖ తెలుగు గాయకులు', type: 'editorial', accent: '#B5179E', query: 'SP Balasubrahmanyam Chithra telugu', order: 14 },
  { id: 'music_directors', title: 'Popular Music Directors', titleTe: 'ప్రముఖ సంగీత దర్శకులు', type: 'editorial', accent: '#DC2F02', query: 'MM Keeravani Ilaiyaraaja telugu', order: 15 },
  { id: 'soundtracks', title: 'Popular Telugu Movie Soundtracks', titleTe: 'ప్రముఖ సినిమా సౌండ్‌ట్రాక్స్', type: 'section', accent: '#9D0208', query: 'Baahubali Sita Ramam Pushpa telugu', order: 16 },
  { id: 'decade_2000s', title: '2000s Golden Era', titleTe: '2000ల స్వర్ణయుగం', type: 'decade', accent: '#E85D04', query: 'Mani Sharma telugu songs', order: 17 },
  { id: 'decade_2010s', title: '2010s Blockbusters', titleTe: '2010ల బ్లాక్‌బస్టర్స్', type: 'decade', accent: '#7209B7', query: 'Devi Sri Prasad telugu hits', order: 18 },
];

export const FEATURED_ARTISTS = [
  { name: 'S. P. Balasubrahmanyam', nameTe: 'ఎస్. పి. బాలసుబ్రహ్మణ్యం', roles: ['singer'], bio: 'Legendary playback singer whose golden voice defined decades of Telugu cinema.', score: 100 },
  { name: 'K. S. Chithra', nameTe: 'కె. ఎస్. చిత్ర', roles: ['singer'], bio: 'Celebrated melodist revered across South Indian cinema.', score: 96 },
  { name: 'Sid Sriram', nameTe: 'సిద్ శ్రీరామ్', roles: ['singer'], bio: 'Soulful modern voice behind iconic contemporary Telugu love ballads.', score: 94 },
  { name: 'Shreya Ghoshal', nameTe: 'శ్రేయా ఘోషాల్', roles: ['singer'], bio: 'Acclaimed playback singer known for expressive Telugu melodies.', score: 93 },
  { name: 'M. M. Keeravani', nameTe: 'ఎం. ఎం. కీరవాణి', roles: ['music_director'], bio: 'Academy Award-winning Telugu composer of grand cinematic scores.', score: 99 },
  { name: 'Devi Sri Prasad', nameTe: 'దేవి శ్రీ ప్రసాద్', roles: ['music_director', 'singer'], bio: 'High-energy chartbuster composer known as Rockstar DSP.', score: 95 },
  { name: 'S. Thaman', nameTe: 'ఎస్. తమన్', roles: ['music_director'], bio: 'Modern hitmaker powering Telugu mass anthems and melodies.', score: 92 },
  { name: 'Ilaiyaraaja', nameTe: 'ఇళయరాజా', roles: ['music_director'], bio: 'Maestro whose timeless Telugu compositions remain evergreen.', score: 98 },
  { name: 'Mani Sharma', nameTe: 'మణి శర్మ', roles: ['music_director'], bio: 'Melody Brahma celebrated for unforgettable 2000s Telugu soundtracks.', score: 91 },
  { name: 'Anurag Kulkarni', nameTe: 'అనురాగ్ కులకర్ణి', roles: ['singer'], bio: 'Versatile contemporary Telugu playback singer.', score: 88 },
  { name: 'Sunitha Upadrashta', nameTe: 'సునీత ఉపద్రష్ట', roles: ['singer'], bio: 'Iconic Telugu singer admired for her warmth and clarity.', score: 89 },
  { name: 'Sirivennela Seetharama Sastry', nameTe: 'సిరివెన్నెల సీతారామ శాస్త్రి', roles: ['lyricist'], bio: 'Poetic giant who elevated Telugu film lyrics into literature.', score: 97 },
];

export const DEFAULT_SETTINGS: Record<string, unknown> = {
  appName: config.appName,
  themeMode: 'light',
  language: 'en',
  audioQuality: 'very_high',
  downloadQuality: 'very_high',
  fullSongsOnly: false,
  gaplessPlayback: true,
  crossfadeSeconds: 0,
  autoResumePlayback: true,
  streamOnMobileData: true,
  downloadOnlyOnWifi: false,
  showTeluguTransliteration: false,
};

export function seedDatabase(): string {
  const db = getDb();
  const now = nowIso();

  // 1. Sync provider adapters
  providerRegistry.syncProvidersToDb();

  // 2. Ensure single personal owner account exists (migrates username if renamed in .env)
  let owner = db
    .prepare(`SELECT id FROM users WHERE username = ?`)
    .get(config.ownerUsername) as { id: string } | undefined;

  if (!owner) {
    const existingPrimary = db
      .prepare(`SELECT id FROM users ORDER BY created_at ASC LIMIT 1`)
      .get() as { id: string } | undefined;
    if (existingPrimary) {
      db.prepare(
        `UPDATE users SET username = ?, display_name = ?, preferred_lang = 'en', updated_at = ? WHERE id = ?`
      ).run(config.ownerUsername, config.ownerDisplayName, now, existingPrimary.id);
      owner = existingPrimary;
    } else {
      const ownerId = 'owner_swaram_001';
      db.prepare(
        `INSERT INTO users (id, username, display_name, password_hash, role, preferred_lang, created_at, updated_at)
         VALUES (?, ?, ?, ?, 'admin', 'en', ?, ?)`
      ).run(ownerId, config.ownerUsername, config.ownerDisplayName, hashPassword(config.ownerPassword), now, now);
      owner = { id: ownerId };
    }
  }

  // 3. Ensure automatic playlists exist
  const autoPlaylists = [
    { key: 'favorites', name: 'Liked Songs', desc: 'Tracks you loved in RAAGA', order: 1 },
    { key: 'recently_played', name: 'Recently Played', desc: 'Your latest listening sessions', order: 2 },
    { key: 'most_played', name: 'Most Played', desc: 'Your all-time top Telugu repeats', order: 3 },
    { key: 'downloaded', name: 'Downloaded Songs', desc: 'Authorized offline music saved locally', order: 4 },
  ];
  const plStmt = db.prepare(`
    INSERT INTO playlists (id, user_id, name, description, is_auto, auto_key, sort_order, created_at, updated_at)
    VALUES (?, ?, ?, ?, 1, ?, ?, ?, ?)
    ON CONFLICT(user_id, auto_key) DO NOTHING
  `);
  for (const pl of autoPlaylists) {
    plStmt.run(`auto_${pl.key}`, owner.id, pl.name, pl.desc, pl.key, pl.order, now, now);
  }

  // 4. Seed Discover & Explore categories
  const catStmt = db.prepare(`
    INSERT INTO music_categories (id, title, title_telugu, category_type, accent_color, sort_order, search_query, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      title = excluded.title,
      title_telugu = excluded.title_telugu,
      category_type = excluded.category_type,
      accent_color = excluded.accent_color,
      sort_order = excluded.sort_order,
      search_query = excluded.search_query
  `);
  for (const c of DISCOVER_CATEGORIES) {
    catStmt.run(c.id, c.title, c.titleTe, c.type, c.accent, c.order, c.query, now);
  }

  // 5. Seed prominent Telugu singers, music directors & lyricists metadata
  const artistStmt = db.prepare(`
    INSERT INTO artists (id, name, name_telugu, normalized_key, roles_json, biography, popularity_score, created_at, updated_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(normalized_key) DO NOTHING
  `);
  for (const a of FEATURED_ARTISTS) {
    const key = a.name.toLowerCase().replace(/[^a-z0-9]/g, '');
    const id = `art_${crypto.createHash('sha1').update(key).digest('hex').slice(0, 12)}`;
    artistStmt.run(id, a.name, a.nameTe, key, JSON.stringify(a.roles), a.bio, a.score, now, now);
  }

  // 6. Seed default settings if absent and keep brand/display language updated
  const setStmt = db.prepare(`
    INSERT INTO app_settings (user_id, key, value_json, updated_at)
    VALUES (?, ?, ?, ?)
    ON CONFLICT(user_id, key) DO NOTHING
  `);
  for (const [k, v] of Object.entries(DEFAULT_SETTINGS)) {
    setStmt.run(owner.id, k, JSON.stringify(v), now);
  }
  db.prepare(`UPDATE app_settings SET value_json = ?, updated_at = ? WHERE user_id = ? AND key = 'appName'`)
    .run(JSON.stringify(config.appName), now, owner.id);
  db.prepare(`UPDATE app_settings SET value_json = '"light"', updated_at = ? WHERE user_id = ? AND key = 'themeMode'`)
    .run(now, owner.id);
  db.prepare(`UPDATE app_settings SET value_json = '"en"', updated_at = ? WHERE user_id = ? AND key = 'language'`)
    .run(now, owner.id);
  db.prepare(`UPDATE app_settings SET value_json = 'false', updated_at = ? WHERE user_id = ? AND key = 'showTeluguTransliteration'`)
    .run(now, owner.id);
  db.prepare(`UPDATE playlists SET description = 'Tracks you loved in SWARAA', updated_at = ? WHERE user_id = ? AND auto_key = 'favorites'`)
    .run(now, owner.id);
  db.prepare(`UPDATE users SET display_name = ?, preferred_lang = 'en', updated_at = ? WHERE id = ?`)
    .run(config.ownerDisplayName, now, owner.id);

  return owner.id;
}

export function getOwnerUserId(): string {
  const db = getDb();
  const row = db.prepare(`SELECT id FROM users ORDER BY created_at ASC LIMIT 1`).get() as { id: string } | undefined;
  if (!row) {
    return seedDatabase();
  }
  return row.id;
}
