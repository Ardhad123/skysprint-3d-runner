import crypto from 'node:crypto';

export class HttpsError extends Error {
  constructor(code, message, details = null) {
    super(message);
    this.code = code;
    this.details = details;
  }
}

export function requireAuth(ctx) {
  if (!ctx?.auth?.uid) {
    throw new HttpsError('unauthenticated', 'Authentication is required.');
  }
  return ctx.auth;
}

export function assertString(val, field, min = 1, max = 128) {
  if (typeof val !== 'string') {
    throw new HttpsError('invalid-argument', `${field} must be a string.`);
  }
  const trimmed = val.trim();
  if (trimmed.length < min || trimmed.length > max) {
    throw new HttpsError('invalid-argument', `${field} length must be ${min}-${max}.`);
  }
  return trimmed;
}

export function assertInt(val, field, min = 0, max = Number.MAX_SAFE_INTEGER) {
  if (!Number.isInteger(val) || val < min || val > max) {
    throw new HttpsError('invalid-argument', `${field} must be an integer between ${min} and ${max}.`);
  }
  return val;
}

export function assertNumber(val, field, min = 0, max = 1e12) {
  if (typeof val !== 'number' || !Number.isFinite(val) || val < min || val > max) {
    throw new HttpsError('invalid-argument', `${field} must be a finite number between ${min} and ${max}.`);
  }
  return val;
}

export function makeId(prefix = 'id') {
  return `${prefix}_${crypto.randomBytes(8).toString('hex')}`;
}

export async function enforceRateLimit(db, uid, action, limitPerMinute = 30) {
  const bucket = Math.floor(db.nowMs() / 60000);
  const key = `rateLimits/${uid}_${action}_${bucket}`;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(key);
    const count = snap.exists ? (snap.data.count || 0) : 0;
    if (count >= limitPerMinute) {
      throw new HttpsError('resource-exhausted', `Rate limit exceeded for ${action}.`);
    }
    tx.set(key, { uid, action, bucket, count: count + 1, updatedAt: db.nowMs() }, { merge: true });
  });
}

export function xpForNextLevel(level) {
  return Math.floor(100 * Math.pow(Math.max(1, level), 1.35));
}
