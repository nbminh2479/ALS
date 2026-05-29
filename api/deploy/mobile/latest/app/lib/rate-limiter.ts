/**
 * Simple in‑memory sliding‑window rate limiter.
 *
 * Each key (e.g. client IP or user ID) is allowed at most `maxRequests`
 * requests within `windowMs` milliseconds. When a request is blocked, the
 * cooldown remaining (in ms) is returned to the caller so the Flutter client
 * can display a countdown.
 */

interface TokenBucket {
  timestamps: number[];
}

export class RateLimiter {
  private readonly maxRequests: number;
  private readonly windowMs: number;
  private readonly buckets = new Map<string, TokenBucket>();

  constructor(maxRequests: number, windowMs: number) {
    this.maxRequests = maxRequests;
    this.windowMs = windowMs;
  }

  /**
   * Returns `{ allowed: true }` if the request is permitted, otherwise
   * `{ allowed: false, retryAfterMs }`.
   */
  check(key: string): { allowed: true } | { allowed: false; retryAfterMs: number } {
    const now = Date.now();
    let bucket = this.buckets.get(key);

    if (!bucket) {
      bucket = { timestamps: [] };
      this.buckets.set(key, bucket);
    }

    // Evict timestamps outside the current window.
    bucket.timestamps = bucket.timestamps.filter((t) => now - t < this.windowMs);

    if (bucket.timestamps.length >= this.maxRequests) {
      const oldest = bucket.timestamps[0]!;
      const retryAfterMs = this.windowMs - (now - oldest);
      return { allowed: false, retryAfterMs: Math.max(retryAfterMs, 0) };
    }

    bucket.timestamps.push(now);
    return { allowed: true };
  }

  /** Applies an additional cooldown penalty (e.g. after toxic content). */
  penalise(key: string, cooldownMs: number): void {
    const bucket = this.buckets.get(key) ?? { timestamps: [] };
    const future = Date.now() + cooldownMs;
    // Fill the bucket with future timestamps so that subsequent calls are blocked.
    for (let i = 0; i < this.maxRequests; i++) {
      bucket.timestamps.push(future);
    }
    this.buckets.set(key, bucket);
  }
}

// ─── Pre‑built instances ────────────────────────────────────────────────────────
/** Navigate: max 10 req / 60 s per client */
export const navigateRateLimiter = new RateLimiter(10, 60_000);

/** Comment: max 5 req / 60 s per client (stricter to avoid spam) */
export const commentRateLimiter = new RateLimiter(5, 60_000);

/** Toxic‑content cooldown penalty: 30 seconds */
export const TOXIC_COOLDOWN_MS = 30_000;
