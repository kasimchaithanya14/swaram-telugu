import { Request, Response, NextFunction } from 'express';

/**
 * Lightweight security headers middleware (zero extra dependencies).
 * Hardens API responses and embedded player HTML against MIME sniffing,
 * clickjacking, and referrer leakage.
 */
export function securityHeaders(_req: Request, res: Response, next: NextFunction): void {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'SAMEORIGIN');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('X-XSS-Protection', '0');
  res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
  next();
}

interface RateEntry {
  count: number;
  resetAt: number;
}

/**
 * Simple sliding-window in-memory rate limiter for auth / expensive endpoints.
 */
export function createRateLimiter(windowMs: number, maxRequests: number) {
  const buckets = new Map<string, RateEntry>();

  // Periodically prune expired buckets to avoid memory growth
  const prune = setInterval(() => {
    const now = Date.now();
    for (const [k, v] of buckets) {
      if (now >= v.resetAt) buckets.delete(k);
    }
  }, Math.max(windowMs, 60_000));
  prune.unref?.();

  return (req: Request, res: Response, next: NextFunction): void => {
    const ip = req.ip || req.socket.remoteAddress || 'unknown';
    const now = Date.now();
    const existing = buckets.get(ip);
    if (!existing || now >= existing.resetAt) {
      buckets.set(ip, { count: 1, resetAt: now + windowMs });
      next();
      return;
    }
    existing.count++;
    if (existing.count > maxRequests) {
      const retrySec = Math.ceil((existing.resetAt - now) / 1000);
      res.setHeader('Retry-After', String(retrySec));
      res.status(429).json({ error: `Too many requests. Please try again in ${retrySec}s.` });
      return;
    }
    next();
  };
}

export function escapeHtml(raw: string): string {
  return raw
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function isSafeHttpUrl(raw: unknown): boolean {
  if (raw === null || raw === undefined || raw === '') return true;
  if (typeof raw !== 'string') return false;
  try {
    const u = new URL(raw.trim());
    return u.protocol === 'https:' || u.protocol === 'http:';
  } catch {
    return false;
  }
}
