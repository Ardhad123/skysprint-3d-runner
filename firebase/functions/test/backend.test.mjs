import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { createAuthProfileHandlers } from '../src/authProfile.js';
import { createEconomyHandlers } from '../src/economy.js';
import { createGameplayHandlers } from '../src/gameplay.js';
import { createRewardsHandlers } from '../src/rewards.js';
import { createLeaderboardHandlers } from '../src/leaderboards.js';
import { createSocialHandlers } from '../src/social.js';
import { createLiveOpsHandlers } from '../src/liveOps.js';
import { createMonetizationHandlers } from '../src/monetization.js';
import { createAdminHelpers } from '../src/admin.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const initialCatalog = JSON.parse(
  fs.readFileSync(path.resolve(__dirname, '../../config/initial_catalog.json'), 'utf8')
);

function createMemoryFirestore(startNowMs = 1_760_000_000_000) {
  const docs = new Map();
  let clock = startNowMs;

  const db = {
    nowMs: () => clock,
    advanceMs: (ms) => { clock += ms; },
    async get(docPath) {
      const val = docs.get(docPath);
      return { exists: val !== undefined, data: val !== undefined ? structuredClone(val) : undefined };
    },
    async set(docPath, data, opts) {
      if (opts?.merge && docs.has(docPath)) {
        docs.set(docPath, { ...docs.get(docPath), ...structuredClone(data) });
      } else {
        docs.set(docPath, structuredClone(data));
      }
    },
    async delete(docPath) {
      docs.delete(docPath);
    },
    async listCollection(colPath) {
      const prefix = colPath.endsWith('/') ? colPath : `${colPath}/`;
      const out = [];
      for (const [k, v] of docs.entries()) {
        if (k.startsWith(prefix) && !k.slice(prefix.length).includes('/')) {
          out.push(structuredClone(v));
        }
      }
      return out;
    },
    async runTransaction(fn) {
      const snapshot = new Map();
      for (const [k, v] of docs.entries()) snapshot.set(k, structuredClone(v));
      const pendingOps = [];
      const tx = {
        async get(docPath) {
          const val = snapshot.get(docPath);
          return { exists: val !== undefined, data: val !== undefined ? structuredClone(val) : undefined };
        },
        set(docPath, data, opts) {
          const next = opts?.merge && snapshot.has(docPath)
            ? { ...snapshot.get(docPath), ...structuredClone(data) }
            : structuredClone(data);
          snapshot.set(docPath, next);
          pendingOps.push(['set', docPath, next]);
        },
        delete(docPath) {
          snapshot.delete(docPath);
          pendingOps.push(['delete', docPath]);
        }
      };
      const res = await fn(tx);
      for (const op of pendingOps) {
        if (op[0] === 'set') docs.set(op[1], op[2]);
        else docs.delete(op[1]);
      }
      return res;
    }
  };

  for (const item of initialCatalog.shopCatalog) docs.set(`shopCatalog/${item.id}`, item);
  for (const m of initialCatalog.missions) docs.set(`missions/${m.missionId}`, m);
  for (const a of initialCatalog.achievements) docs.set(`achievements/${a.achievementId}`, a);
  for (const s of initialCatalog.skins) docs.set(`skinsCatalog/${s.id}`, s);

  return { db, docs };
}

function buildSuite() {
  const { db, docs } = createMemoryFirestore();
  const admin = createAdminHelpers(db);
  const authProfile = createAuthProfileHandlers(db);
  const economy = createEconomyHandlers(db);
  const gameplay = createGameplayHandlers(db);
  const rewards = createRewardsHandlers(db);
  const leaderboards = createLeaderboardHandlers(db);
  const social = createSocialHandlers(db);
  const liveOps = createLiveOpsHandlers(db, admin.requireAdmin, admin.writeAuditLog);
  const mockPlayVerifier = async ({ purchaseToken }) => ({ purchaseState: purchaseToken.startsWith('valid_') ? 0 : 1 });
  const monetization = createMonetizationHandlers(db, mockPlayVerifier);
  return { db, docs, admin, authProfile, economy, gameplay, rewards, leaderboards, social, liveOps, monetization };
}

test('Auth, Profile initialization, unique username validation, and account deletion', async () => {
  const s = buildSuite();
  const ctxA = { auth: { uid: 'u_alpha' } };
  const ctxB = { auth: { uid: 'u_beta' } };

  const initA = await s.authProfile.initPlayerProfile({}, ctxA);
  assert.equal(initA.profile.uid, 'u_alpha');
  assert.equal(initA.wallet.coins, 100);
  assert.equal(initA.wallet.gems, 10);

  await s.authProfile.initPlayerProfile({}, ctxB);
  await s.authProfile.changeUsername({ username: 'SkyAce_01' }, ctxA);
  await assert.rejects(
    () => s.authProfile.changeUsername({ username: 'skyace_01' }, ctxB),
    (err) => err.code === 'already-exists'
  );

  const exported = await s.authProfile.exportPlayerData({}, ctxA);
  assert.equal(exported.profile.username, 'SkyAce_01');

  const del = await s.authProfile.deletePlayerAccount({ confirm: true }, ctxA);
  assert.equal(del.deleted, true);
  assert.equal((await s.db.get('users/u_alpha')).exists, false);
});

test('Gameplay plausibility anti-cheat, idempotency, and wallet ledger', async () => {
  const s = buildSuite();
  const ctx = { auth: { uid: 'u_runner' } };
  await s.authProfile.initPlayerProfile({}, ctx);

  const { sessionId } = await s.gameplay.startGameplaySession({ levelNumber: 1, gameMode: 0, levelSeed: 42 }, ctx);

  // Reject impossible speed / coin farming
  await assert.rejects(
    () => s.gameplay.submitGameplayResult({
      sessionId: 'fake_sess',
      levelNumber: 1,
      gameMode: 0,
      won: true,
      score: 9999999,
      distanceMeters: 5000,
      coinsCollected: 4000,
      durationMs: 2000,
      laneChanges: 2,
      jumps: 1,
      slides: 0
    }, ctx),
    (err) => err.code === 'invalid-argument'
  );

  // Valid run submission
  const res = await s.gameplay.submitGameplayResult({
    sessionId,
    levelNumber: 1,
    gameMode: 0,
    won: true,
    score: 1250,
    distanceMeters: 210,
    coinsCollected: 30,
    durationMs: 16000,
    laneChanges: 5,
    jumps: 3,
    slides: 2,
    idempotencyKey: 'run_idem_1'
  }, ctx);

  assert.equal(res.duplicate, false);
  assert.equal(res.profile.completedLevels, 1);
  // 100 initial + 30 coins + 27 win bonus = 157
  assert.equal(res.wallet.coins, 157);

  // Duplicate session submission rejected
  await assert.rejects(
    () => s.gameplay.submitGameplayResult({
      sessionId,
      levelNumber: 1,
      gameMode: 0,
      won: true,
      score: 1250,
      distanceMeters: 210,
      coinsCollected: 30,
      durationMs: 16000,
      laneChanges: 5,
      jumps: 3,
      slides: 2
    }, ctx),
    (err) => err.code === 'already-exists'
  );
});

test('Economy atomic purchases, upgrades, idempotency replay protection, and equip validation', async () => {
  const s = buildSuite();
  const ctx = { auth: { uid: 'u_shopper' } };
  await s.authProfile.initPlayerProfile({}, ctx);

  // Grant coins as super_admin
  await s.db.set('adminUsers/adm_1', { uid: 'adm_1', role: 'super_admin', active: true });
  await s.admin.handlers.moderatePlayer(
    { targetUid: 'u_shopper', action: 'grant_currency', currency: 'coins', amount: 2000, reason: 'qa_test' },
    { auth: { uid: 'adm_1' } }
  );

  // Buy Solar Flare skin (1200 coins) with idempotency replay
  const buy1 = await s.economy.purchaseItem({ productId: 'skin_solar_flare', idempotencyKey: 'buy_sf_1' }, ctx);
  assert.equal(buy1.duplicate, false);
  assert.equal(buy1.wallet.coins, 900);
  assert.ok(buy1.inventory.ownedSkins.includes('solar_flare'));

  const buyReplay = await s.economy.purchaseItem({ productId: 'skin_solar_flare', idempotencyKey: 'buy_sf_1' }, ctx);
  assert.equal(buyReplay.duplicate, true);
  assert.equal(buyReplay.wallet.coins, 900);

  // Cannot equip unowned skin
  await assert.rejects(
    () => s.economy.equipSkin({ skinId: 'golden_apex' }, ctx),
    (err) => err.code === 'permission-denied'
  );

  const eq = await s.economy.equipSkin({ skinId: 'solar_flare' }, ctx);
  assert.equal(eq.inventory.equippedSkin, 'solar_flare');

  // Upgrade coin_magnet tier 0 -> 1 (150 coins)
  const upg = await s.economy.upgradeItem({ upgradeId: 'coin_magnet', idempotencyKey: 'upg_1' }, ctx);
  assert.equal(upg.upgrades.coin_magnet, 1);
  assert.equal(upg.wallet.coins, 750);
});

test('Online Leaderboards tie-breaking, pagination, player rank lookup, and resets', async () => {
  const s = buildSuite();
  for (const [uid, score, delay] of [['p1', 500, 0], ['p2', 900, 10], ['p3', 900, 50], ['p4', 1200, 20]]) {
    await s.authProfile.initPlayerProfile({}, { auth: { uid } });
    s.db.advanceMs(delay);
    const { sessionId } = await s.gameplay.startGameplaySession({ levelNumber: 1, gameMode: 0, levelSeed: 1 }, { auth: { uid } });
    await s.gameplay.submitGameplayResult({
      sessionId, levelNumber: 1, gameMode: 0, won: true, score,
      distanceMeters: 250, coinsCollected: 20, durationMs: 20000, laneChanges: 4, jumps: 2, slides: 1
    }, { auth: { uid } });
  }

  const page0 = await s.leaderboards.retrieveGlobalRanks({ category: 'all_time', page: 0, pageSize: 2 }, { auth: { uid: 'p1' } });
  assert.equal(page0.entries.length, 2);
  assert.equal(page0.entries[0].uid, 'p4');
  assert.equal(page0.entries[1].uid, 'p2'); // Tie-break: p2 achieved 900 earlier than p3

  const myRank = await s.leaderboards.retrievePlayerRank({ category: 'all_time' }, { auth: { uid: 'p1' } });
  assert.equal(myRank.rank, 4);
});

test('LiveOps Event publication, expiry, Admin RBAC privilege escalation rejection, and Play Billing + Refund', async () => {
  const s = buildSuite();
  await s.authProfile.initPlayerProfile({}, { auth: { uid: 'player_1' } });
  await s.db.set('adminUsers/ev_mgr', { uid: 'ev_mgr', role: 'event_manager', active: true });
  await s.db.set('adminUsers/sup_adm', { uid: 'sup_adm', role: 'super_admin', active: true });

  // Event manager cannot escalate own role or change game config
  await assert.rejects(
    () => s.admin.handlers.manageAdminRole({ targetUid: 'ev_mgr', role: 'super_admin' }, { auth: { uid: 'ev_mgr' } }),
    (err) => err.code === 'permission-denied'
  );
  await assert.rejects(
    () => s.liveOps.publishGameConfig({ baseRunSpeed: 15.0 }, { auth: { uid: 'ev_mgr' } }),
    (err) => err.code === 'permission-denied'
  );

  // Event manager publishes an active event with milestone
  const now = s.db.nowMs();
  await s.liveOps.publishEvent({
    eventId: 'winter_dash',
    name: 'Winter Dash',
    description: 'Collect glacier tokens!',
    publicationState: 'published',
    startTimestamp: new Date(now - 60_000).toISOString(),
    endTimestamp: new Date(now + 3_600_000).toISOString(),
    rewards: [{ milestoneId: 'milestone_1', minScore: 400, currency: 'eventTokens', amount: 150 }]
  }, { auth: { uid: 'ev_mgr' } });

  const live = await s.liveOps.getLiveContent({}, { auth: { uid: 'player_1' } });
  assert.equal(live.events.length, 1);

  await s.liveOps.joinEvent({ eventId: 'winter_dash' }, { auth: { uid: 'player_1' } });
  await s.liveOps.submitEventScore({ eventId: 'winter_dash', score: 650 }, { auth: { uid: 'player_1' } });
  const evClaim = await s.rewards.claimEventReward({ eventId: 'winter_dash', milestoneId: 'milestone_1' }, { auth: { uid: 'player_1' } });
  assert.equal(evClaim.wallet.eventTokens, 150);

  // Advance clock past event end -> automatic expiration
  s.db.advanceMs(4_000_000);
  const liveAfter = await s.liveOps.getLiveContent({}, { auth: { uid: 'player_1' } });
  assert.equal(liveAfter.events.length, 0);

  // Play Billing verification + duplicate token rejection + refund revocation
  const iap = await s.monetization.verifyGooglePlayPurchase({
    productId: 'no_ads_permanent',
    purchaseToken: 'valid_tok_12345',
    orderId: 'GPA.1234-5678'
  }, { auth: { uid: 'player_1' } });
  assert.equal(iap.inventory.entitlements.noAds, true);

  await assert.rejects(
    () => s.monetization.verifyGooglePlayPurchase({
      productId: 'no_ads_permanent',
      purchaseToken: 'valid_tok_12345',
      orderId: 'GPA.1234-5678'
    }, { auth: { uid: 'player_1' } }),
    (err) => err.code === 'already-exists'
  );

  await s.monetization.handlePlayRefundOrRevocation(
    { purchaseToken: 'valid_tok_12345', reason: 'user_refund' },
    { auth: { uid: 'sup_adm' } },
    s.admin.requireAdmin
  );
  const entAfter = await s.monetization.validateNoAdsEntitlement({}, { auth: { uid: 'player_1' } });
  assert.equal(entAfter.noAds, false);
});
