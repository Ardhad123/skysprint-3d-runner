import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { createAuthProfileHandlers } from './src/authProfile.js';
import { createEconomyHandlers } from './src/economy.js';
import { createGameplayHandlers } from './src/gameplay.js';
import { createRewardsHandlers } from './src/rewards.js';
import { createLeaderboardHandlers } from './src/leaderboards.js';
import { createSocialHandlers } from './src/social.js';
import { createLiveOpsHandlers } from './src/liveOps.js';
import { createMonetizationHandlers } from './src/monetization.js';
import { createAdminHelpers } from './src/admin.js';
import { HttpsError } from './src/validators.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const initialCatalog = JSON.parse(
  fs.readFileSync(path.resolve(__dirname, '../config/initial_catalog.json'), 'utf8')
);

/**
 * Local staging HTTP Callable server (Firebase Functions Callable wire format)
 * for offline QA of Godot client + Admin Dashboard without fake production claims.
 */
export function createLocalStagingServer({ stateFile = null } = {}) {
  const docs = new Map();
  if (stateFile && fs.existsSync(stateFile)) {
    const saved = JSON.parse(fs.readFileSync(stateFile, 'utf8'));
    for (const [k, v] of Object.entries(saved)) docs.set(k, v);
  } else {
    for (const item of initialCatalog.shopCatalog) docs.set(`shopCatalog/${item.id}`, item);
    for (const m of initialCatalog.missions) docs.set(`missions/${m.missionId}`, m);
    for (const a of initialCatalog.achievements) docs.set(`achievements/${a.achievementId}`, a);
    for (const s of initialCatalog.skins) docs.set(`skinsCatalog/${s.id}`, s);
    docs.set('adminUsers/staging_super_admin', { uid: 'staging_super_admin', role: 'super_admin', active: true });
    docs.set('gameConfig/active', {
      configVersion: 1,
      maintenanceMode: false,
      maintenanceMessage: '',
      baseRunSpeed: 13.5,
      maxRunSpeed: 28.0,
      interstitialFrequency: 3,
      maxRevivesPerRun: 1
    });
  }

  const persist = () => {
    if (!stateFile) return;
    fs.writeFileSync(stateFile, JSON.stringify(Object.fromEntries(docs.entries()), null, 2));
  };

  const db = {
    nowMs: () => Date.now(),
    async get(p) {
      const v = docs.get(p);
      return { exists: v !== undefined, data: v !== undefined ? structuredClone(v) : undefined };
    },
    async set(p, data, opts) {
      if (opts?.merge && docs.has(p)) docs.set(p, { ...docs.get(p), ...structuredClone(data) });
      else docs.set(p, structuredClone(data));
      persist();
    },
    async delete(p) {
      docs.delete(p);
      persist();
    },
    async listCollection(colPath) {
      const prefix = colPath.endsWith('/') ? colPath : `${colPath}/`;
      const out = [];
      for (const [k, v] of docs.entries()) {
        if (k.startsWith(prefix) && !k.slice(prefix.length).includes('/')) out.push(structuredClone(v));
      }
      return out;
    },
    async runTransaction(fn) {
      const snap = new Map();
      for (const [k, v] of docs.entries()) snap.set(k, structuredClone(v));
      const ops = [];
      const tx = {
        async get(p) {
          const v = snap.get(p);
          return { exists: v !== undefined, data: v !== undefined ? structuredClone(v) : undefined };
        },
        set(p, d, opts) {
          const next = opts?.merge && snap.has(p) ? { ...snap.get(p), ...structuredClone(d) } : structuredClone(d);
          snap.set(p, next);
          ops.push(['set', p, next]);
        },
        delete(p) {
          snap.delete(p);
          ops.push(['delete', p]);
        }
      };
      const res = await fn(tx);
      for (const op of ops) {
        if (op[0] === 'set') docs.set(op[1], op[2]);
        else docs.delete(op[1]);
      }
      persist();
      return res;
    }
  };

  const admin = createAdminHelpers(db);
  const authProfile = createAuthProfileHandlers(db);
  const economy = createEconomyHandlers(db);
  const gameplay = createGameplayHandlers(db);
  const rewards = createRewardsHandlers(db);
  const leaderboards = createLeaderboardHandlers(db);
  const social = createSocialHandlers(db);
  const liveOps = createLiveOpsHandlers(db, admin.requireAdmin, admin.writeAuditLog);
  const monetization = createMonetizationHandlers(db, null);

  const routes = {
    ...authProfile,
    ...economy,
    ...gameplay,
    ...rewards,
    ...leaderboards,
    ...social,
    ...liveOps,
    ...monetization,
    ...admin.handlers,
    resetPeriodicLeaderboard: (d, c) => leaderboards.resetPeriodicLeaderboard(d, c, admin.requireAdmin),
    handlePlayRefundOrRevocation: (d, c) => monetization.handlePlayRefundOrRevocation(d, c, admin.requireAdmin)
  };

  const server = http.createServer(async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }
    if (req.method !== 'POST') {
      res.writeHead(405, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ error: { status: 'METHOD_NOT_ALLOWED', message: 'Use POST' } }));
      return;
    }
    const fnName = (req.url || '/').replace(/^\/+/, '').split('?')[0];
    const handler = routes[fnName];
    if (!handler) {
      res.writeHead(404, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ error: { status: 'NOT_FOUND', message: `Unknown function: ${fnName}` } }));
      return;
    }

    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    let body = {};
    try {
      body = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}');
    } catch {
      res.writeHead(400, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ error: { status: 'INVALID_JSON', message: 'Malformed JSON body' } }));
      return;
    }

    const authHeader = req.headers.authorization || '';
    const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
    // Staging token format: uid directly for local staging tests
    const ctx = token ? { auth: { uid: token } } : { auth: null };

    try {
      const result = await handler(body.data ?? body, ctx);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ result }));
    } catch (err) {
      const status = err instanceof HttpsError ? err.code : 'internal';
      const code = status === 'unauthenticated' ? 401 : status === 'permission-denied' ? 403 : status === 'not-found' ? 404 : 400;
      res.writeHead(code, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ error: { status, message: err.message } }));
    }
  });

  return { server, db };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const port = Number(process.env.PORT || 5001);
  const { server } = createLocalStagingServer();
  server.listen(port, '127.0.0.1', () => {
    console.log(`[STAGING_LOCAL] SkySprint 3D local Cloud Functions server listening on http://127.0.0.1:${port}`);
  });
}
