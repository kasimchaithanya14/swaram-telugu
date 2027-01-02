import { Router } from 'express';
import { getDb, nowIso } from '../db/database';
import { requireAuth, signToken, verifyPassword } from '../middleware/auth';
import { createRateLimiter } from '../middleware/security';

const router = Router();
const loginLimiter = createRateLimiter(15 * 60_000, 15);

// Personal single-owner login (no public registration endpoint, rate-limited against brute force)
router.post('/login', loginLimiter, (req, res) => {
  const username = String(req.body?.username || '').trim();
  const password = String(req.body?.password || '');
  if (!username || !password) {
    res.status(400).json({ error: 'Username and password are required' });
    return;
  }

  const db = getDb();
  const user = db
    .prepare(
      `SELECT id, username, display_name, password_hash, avatar_url, role, preferred_lang
       FROM users WHERE username = ?`
    )
    .get(username) as Record<string, unknown> | undefined;

  if (!user || !verifyPassword(password, String(user.password_hash))) {
    res.status(401).json({ error: 'Invalid credentials' });
    return;
  }

  const token = signToken({
    userId: String(user.id),
    username: String(user.username),
    role: String(user.role) as 'owner' | 'admin',
  });

  res.json({
    token,
    user: {
      id: user.id,
      username: user.username,
      displayName: user.display_name,
      avatarUrl: user.avatar_url,
      role: user.role,
      preferredLang: user.preferred_lang,
    },
  });
});

router.get('/me', requireAuth, (req, res) => {
  const db = getDb();
  const user = db
    .prepare(
      `SELECT id, username, display_name, avatar_url, role, preferred_lang, created_at
       FROM users WHERE id = ?`
    )
    .get(req.user!.userId) as Record<string, unknown> | undefined;
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }
  res.json({
    id: user.id,
    username: user.username,
    displayName: user.display_name,
    avatarUrl: user.avatar_url,
    role: user.role,
    preferredLang: user.preferred_lang,
    createdAt: user.created_at,
  });
});

router.patch('/me', requireAuth, (req, res) => {
  const db = getDb();
  const displayName = req.body?.displayName ? String(req.body.displayName).trim() : null;
  const preferredLang = req.body?.preferredLang ? String(req.body.preferredLang) : null;
  const avatarUrl = req.body?.avatarUrl !== undefined ? String(req.body.avatarUrl || '') : null;

  db.prepare(
    `UPDATE users
     SET display_name = COALESCE(?, display_name),
         preferred_lang = COALESCE(?, preferred_lang),
         avatar_url = COALESCE(?, avatar_url),
         updated_at = ?
     WHERE id = ?`
  ).run(displayName, preferredLang, avatarUrl, nowIso(), req.user!.userId);

  res.json({ ok: true });
});

export default router;
