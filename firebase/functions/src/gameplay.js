import { HttpsError, assertInt, assertNumber, assertString, makeId, requireAuth, enforceRateLimit, xpForNextLevel } from './validators.js';
import { applyLedgerTransaction } from './economy.js';

const MAX_PLAUSIBLE_SPEED_MPS = 42.0; // Base max speed 28 * 1.45 boost headroom
const MAX_COINS_PER_METER = 1.6;
const MAX_SCORE_PER_SECOND = 1200;

export function createGameplayHandlers(db) {
  return {
    async startGameplaySession(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'startSession', 30);
      const levelNumber = assertInt(data?.levelNumber ?? 1, 'levelNumber', 1, 100000);
      const gameMode = assertInt(data?.gameMode ?? 0, 'gameMode', 0, 3);
      const levelSeed = assertInt(data?.levelSeed ?? 1, 'levelSeed', -2147483648, 2147483647);
      const eventId = data?.eventId ? String(data.eventId).slice(0, 64) : '';

      const sessionId = makeId('sess');
      await db.set(`sessions/${sessionId}`, {
        sessionId,
        uid,
        levelNumber,
        gameMode,
        eventId,
        levelSeed,
        startedAt: db.nowMs(),
        submitted: false
      });
      return { sessionId };
    },

    async submitGameplayResult(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'submitRun', 20);

      const sessionId = assertString(data?.sessionId, 'sessionId', 3, 96);
      const idempotencyKey = assertString(data?.idempotencyKey || `run_${sessionId}`, 'idempotencyKey', 4, 128);
      const levelNumber = assertInt(data?.levelNumber ?? 1, 'levelNumber', 1, 100000);
      const gameMode = assertInt(data?.gameMode ?? 0, 'gameMode', 0, 3);
      const won = Boolean(data?.won);
      const score = assertInt(data?.score ?? 0, 'score', 0, 50000000);
      const distanceMeters = assertNumber(data?.distanceMeters ?? 0, 'distanceMeters', 0, 500000);
      const coinsCollected = assertInt(data?.coinsCollected ?? 0, 'coinsCollected', 0, 50000);
      const durationMs = assertInt(data?.durationMs ?? 0, 'durationMs', 1000, 3600000);
      const laneChanges = assertInt(data?.laneChanges ?? 0, 'laneChanges', 0, 20000);
      const jumps = assertInt(data?.jumps ?? 0, 'jumps', 0, 10000);
      const slides = assertInt(data?.slides ?? 0, 'slides', 0, 10000);
      const revivesUsed = assertInt(data?.revivesUsed ?? 0, 'revivesUsed', 0, 1);

      // Server-side anti-cheat plausibility validation
      const durationSec = durationMs / 1000;
      const impliedSpeed = distanceMeters / durationSec;
      const maxAllowedCoins = Math.ceil(distanceMeters * MAX_COINS_PER_METER) + 30;
      const maxAllowedScore = Math.ceil(durationSec * MAX_SCORE_PER_SECOND) + coinsCollected * 25 + 500;

      const flags = [];
      if (impliedSpeed > MAX_PLAUSIBLE_SPEED_MPS) flags.push('IMPLAUSIBLE_SPEED');
      if (coinsCollected > maxAllowedCoins) flags.push('IMPLAUSIBLE_COINS');
      if (score > maxAllowedScore) flags.push('IMPLAUSIBLE_SCORE');
      if (won && distanceMeters < 80) flags.push('IMPLAUSIBLE_EARLY_WIN');
      if (laneChanges + jumps + slides === 0 && distanceMeters > 120) flags.push('ZERO_INPUT_ANOMALY');

      if (flags.length > 0) {
        await db.set(`cheatAuditLogs/${makeId('cheat')}`, {
          uid,
          sessionId,
          flags,
          score,
          distanceMeters,
          coinsCollected,
          durationMs,
          timestamp: db.nowMs()
        });
        throw new HttpsError('invalid-argument', `Gameplay result failed server plausibility validation: ${flags.join(', ')}`);
      }

      return db.runTransaction(async (tx) => {
        const userPath = `users/${uid}`;
        const userSnap = await tx.get(userPath);
        if (!userSnap.exists) throw new HttpsError('not-found', 'Player profile not found.');

        // If online session exists, verify ownership and prevent duplicate submission
        const sessSnap = await tx.get(`sessions/${sessionId}`);
        if (sessSnap.exists) {
          if (sessSnap.data.uid !== uid) throw new HttpsError('permission-denied', 'Session owner mismatch.');
          if (sessSnap.data.submitted) throw new HttpsError('already-exists', 'Session already submitted.');
          tx.set(`sessions/${sessionId}`, { ...sessSnap.data, submitted: true, submittedAt: db.nowMs() });
        }

        const bonusCoins = won ? (25 + Math.min(200, levelNumber * 2)) : 0;
        const totalCoinsEarned = coinsCollected + bonusCoins;
        const xpEarned = Math.floor(distanceMeters * 0.25) + (won ? 40 : 10);

        let wallet = (await tx.get(`wallets/${uid}`)).data;
        if (totalCoinsEarned > 0) {
          const ledger = await applyLedgerTransaction(tx, db, {
            uid,
            currency: 'coins',
            signedAmount: totalCoinsEarned,
            transactionType: won ? 'level_complete_reward' : 'run_coins',
            referenceId: `lv_${levelNumber}_${sessionId}`,
            idempotencyKey
          });
          if (ledger.duplicate) {
            return { duplicate: true, profile: userSnap.data, wallet };
          }
          wallet = ledger.wallet;
        }

        const profile = structuredClone(userSnap.data);
        profile.xp = Number(profile.xp || 0) + xpEarned;
        while (profile.xp >= xpForNextLevel(profile.playerLevel)) {
          profile.xp -= xpForNextLevel(profile.playerLevel);
          profile.playerLevel += 1;
        }
        if (won && gameMode === 0) {
          profile.completedLevels = Math.max(Number(profile.completedLevels || 0), levelNumber);
        }
        profile.highestScore = Math.max(Number(profile.highestScore || 0), score);
        profile.stats = profile.stats || { totalRuns: 0, totalDistance: 0, totalCoinsCollected: 0 };
        profile.stats.totalRuns += 1;
        profile.stats.totalDistance += Math.round(distanceMeters);
        profile.stats.totalCoinsCollected += coinsCollected;
        tx.set(userPath, profile);

        // Update online leaderboard categories authoritatively
        const now = db.nowMs();
        const lbBoards = [
          ['all_time', profile.highestScore],
          ['weekly', score],
          ['monthly', score],
          ['highest_score', profile.highestScore],
          ['most_levels', profile.completedLevels],
          ['highest_xp', profile.xp + profile.playerLevel * 1000]
        ];
        for (const [board, val] of lbBoards) {
          const lbPath = `leaderboards/${board}/entries/${uid}`;
          const prevSnap = await tx.get(lbPath);
          const prevVal = prevSnap.exists ? Number(prevSnap.data.value || 0) : 0;
          if (val >= prevVal) {
            tx.set(lbPath, {
              uid,
              username: profile.username,
              value: val,
              achievedAt: prevSnap.exists && val === prevVal ? prevSnap.data.achievedAt : now,
              updatedAt: now
            });
          }
        }

        return {
          duplicate: false,
          profile,
          wallet,
          rewards: { coinsEarned: totalCoinsEarned, xpEarned, revivesUsed }
        };
      });
    }
  };
}
