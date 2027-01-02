import { Router } from 'express';
import { config } from '../config';
import { escapeHtml } from '../middleware/security';
import { YouTubeMetadataProvider } from '../providers/youtube';

const router = Router();
const ytProvider = new YouTubeMetadataProvider();
const VIDEO_ID_RE = /^[a-zA-Z0-9_-]{11}$/;

// In-memory TTL cache to preserve YouTube Data API daily quota (100 units per search!)
const resolveCache = new Map<string, { at: number; payload: Record<string, unknown> }>();
const CACHE_TTL_MS = 6 * 60 * 60_000; // 6 hours

router.get('/status', (_req, res) => {
  res.json({
    configured: Boolean(config.youtubeApiKey),
    embedMode: 'official_iframe',
    cachedResolves: resolveCache.size,
  });
});

/**
 * Resolves a song query (e.g., "Butta Bomma Ala Vaikunthapurramuloo") to an official
 * embeddable YouTube videoId for full-length playback inside SWARAA's official IFrame player.
 * Uses a 6-hour in-memory cache so repeated taps never waste API quota.
 */
router.get('/resolve', async (req, res) => {
  const q = String(req.query.q || '').trim();
  if (!q) {
    res.status(400).json({ error: 'Query parameter "q" is required.' });
    return;
  }
  const cacheKey = q.toLowerCase();
  const cached = resolveCache.get(cacheKey);
  if (cached && Date.now() - cached.at < CACHE_TTL_MS) {
    res.json({ ...cached.payload, cached: true });
    return;
  }
  if (!config.youtubeApiKey) {
    res.status(400).json({
      error: 'YOUTUBE_API_KEY is not configured in backend/.env yet.',
      setupUrl: 'https://console.cloud.google.com/apis/library/youtube.googleapis.com',
    });
    return;
  }
  const results = await ytProvider.search(q, { limit: 3 });
  if (results.length === 0) {
    res.status(404).json({ error: 'No embeddable official YouTube track found.' });
    return;
  }
  const top = results[0];
  const payload = {
    videoId: top.externalId,
    title: top.title,
    channel: top.singers[0] || 'YouTube',
    artworkUrl: top.artworkUrl,
    officialUrl: top.officialUrl,
    embedUrl: `https://www.youtube.com/embed/${top.externalId}?autoplay=1&rel=0&modestbranding=1`,
    playerPageUrl: `${config.publicBaseUrl}/api/youtube/embed?v=${encodeURIComponent(top.externalId || '')}&title=${encodeURIComponent(top.title)}&artist=${encodeURIComponent(top.singers[0] || '')}`,
  };
  resolveCache.set(cacheKey, { at: Date.now(), payload });
  res.json({ ...payload, cached: false });
});

/**
 * Cinematic standalone SWARAA official YouTube Embedded Player page.
 * Works on both web popups and Android WebViews while preserving YouTube's official IFrame player.
 */
router.get('/embed', (req, res) => {
  const videoId = String(req.query.v || '').trim();
  if (!VIDEO_ID_RE.test(videoId)) {
    res.status(400).send('Invalid YouTube video ID.');
    return;
  }
  const title = escapeHtml(String(req.query.title || 'SWARAA Track'));
  const artist = escapeHtml(String(req.query.artist || 'Official YouTube Embed'));
  const appName = escapeHtml(config.appName);

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>${title} — ${appName}</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      min-height: 100vh;
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      color: #11110E;
      background: linear-gradient(180deg, #FFF3B8 0%, #FFFBE6 55%, #FFFDF2 100%);
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      padding: 20px;
    }
    .shell {
      width: 100%;
      max-width: 920px;
      background: #141411;
      color: #FFFBE8;
      border: 1px solid rgba(255, 229, 127, 0.28);
      border-radius: 26px;
      padding: 20px;
      box-shadow: 0 24px 60px rgba(17, 17, 14, 0.28);
    }
    .top {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 14px;
      gap: 12px;
    }
    .brand {
      display: flex;
      align-items: center;
      gap: 10px;
      font-weight: 800;
      letter-spacing: 2px;
      font-size: 13px;
      color: #FFA552;
    }
    .dot {
      width: 10px; height: 10px; border-radius: 50%;
      background: linear-gradient(135deg, #FF8C42, #E03E52);
      box-shadow: 0 0 12px #FF7A3D;
    }
    .badge {
      font-size: 11px; font-weight: 700;
      color: #38C98F;
      background: rgba(56, 201, 143, 0.16);
      border: 1px solid rgba(56, 201, 143, 0.45);
      border-radius: 999px;
      padding: 4px 10px;
    }
    .frame-wrap {
      position: relative;
      width: 100%;
      padding-bottom: 56.25%;
      border-radius: 18px;
      overflow: hidden;
      background: #000;
    }
    iframe {
      position: absolute; inset: 0;
      width: 100%; height: 100%; border: 0;
    }
    .meta {
      margin-top: 16px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
    }
    h1 { font-size: 20px; font-weight: 700; }
    p { font-size: 13px; color: #C4A7B3; margin-top: 4px; }
    .actions { display: flex; gap: 10px; }
    a.btn {
      text-decoration: none;
      font-size: 13px; font-weight: 700;
      padding: 10px 16px; border-radius: 14px;
      border: 1px solid rgba(253, 232, 220, 0.18);
      color: #FAF3ED;
    }
    a.btn.primary {
      background: linear-gradient(135deg, #FF8C42, #E03E52);
      border: 0;
    }
  </style>
</head>
<body>
  <div class="shell">
    <div class="top">
      <div class="brand"><span class="dot"></span>${appName}</div>
      <div class="badge">Official YouTube Embed • Full Song</div>
    </div>
    <div class="frame-wrap">
      <iframe
        src="https://www.youtube.com/embed/${videoId}?autoplay=1&rel=0&modestbranding=1"
        title="${title}"
        allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
        allowfullscreen>
      </iframe>
    </div>
    <div class="meta">
      <div>
        <h1>${title}</h1>
        <p>${artist}</p>
      </div>
      <div class="actions">
        <a class="btn" href="https://www.youtube.com/watch?v=${videoId}" target="_blank" rel="noopener">Open on YouTube</a>
        <a class="btn primary" href="/">Back to ${appName}</a>
      </div>
    </div>
  </div>
</body>
</html>`);
});

export default router;
