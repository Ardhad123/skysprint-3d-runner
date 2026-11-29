import { HttpsError, assertString, requireAuth, enforceRateLimit } from './validators.js';
import { applyLedgerTransaction } from './economy.js';

export function createRewardsHandlers(db) {
  return {
    async claimDailyReward(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'claimDaily', 10);
      const dayBucket = Math.floor(db.nowMs() / 86400000);
      const idempotencyKey = assertString(data?.idempotencyKey || `daily_${uid}_${dayBucket}`, 'idempotencyKey', 4, 128);

      return db.runTransaction(async (tx) => {
        const dailyPath = `dailyClaims/${uid}_${dayBucket}`;
        if ((await tx.get(dailyPath)).exists) {
          throw new HttpsError('already-exists', 'Daily reward already claimed today.');
        }
        const streakSnap = await tx.get(`dailyStreaks/${uid}`);
        const prevStreak = streakSnap.exists ? streakSnap.data : { streak: 0, lastDay: -1 };
        const nextStreak = prevStreak.lastDay === dayBucket - 1 ? Math.min(7, prevStreak.streak + 1) : 1;
        const coinReward = 100 + nextStreak * 50;

        const ledger = await applyLedgerTransaction(tx, db, {
          uid,
          currency: 'coins',
          signedAmount: coinReward,
          transactionType: 'daily_reward',
          referenceId: `day_${dayBucket}_streak_${nextStreak}`,
          idempotencyKey
        });
        tx.set(dailyPath, { uid, dayBucket, streak: nextStreak, claimedAt: db.nowMs() });
        tx.set(`dailyStreaks/${uid}`, { streak: nextStreak, lastDay: dayBucket });
        return { wallet: ledger.wallet, streak: nextStreak, reward: { currency: 'coins', amount: coinReward } };
      });
    },

    async claimMissionReward(data, ctx) {
      const { uid } = requireAuth(ctx);
      const missionId = assertString(data?.missionId, 'missionId', 1, 64);
      const idempotencyKey = assertString(data?.idempotencyKey || `mission_${uid}_${missionId}`, 'idempotencyKey', 4, 128);

      return db.runTransaction(async (tx) => {
        const mSnap = await tx.get(`missions/${missionId}`);
        if (!mSnap.exists) throw new HttpsError('not-found', 'Mission not found.');
        const mission = mSnap.data;

        const userSnap = await tx.get(`users/${uid}`);
        if (!userSnap.exists) throw new HttpsError('not-found', 'Player profile not found.');
        const profile = userSnap.data;

        const claimPath = `missionClaims/${uid}_${missionId}`;
        if ((await tx.get(claimPath)).exists) {
          throw new HttpsError('already-exists', 'Mission reward already claimed.');
        }

        // Server validates mission eligibility against authoritative stats
        let progress = 0;
        if (mission.metric === 'coinsCollected') progress = profile.stats?.totalCoinsCollected || 0;
        else if (mission.metric === 'levelsCompleted') progress = profile.completedLevels || 0;
        else if (mission.metric === 'scoreTotal') progress = profile.highestScore || 0;

        if (progress < Number(mission.target || 1)) {
          throw new HttpsError('failed-precondition', 'Mission target not reached yet.');
        }

        const ledger = await applyLedgerTransaction(tx, db, {
          uid,
          currency: mission.rewardCurrency || 'coins',
          signedAmount: Math.trunc(mission.rewardAmount || 100),
          transactionType: 'mission_reward',
          referenceId: missionId,
          idempotencyKey
        });
        tx.set(claimPath, { uid, missionId, claimedAt: db.nowMs() });
        return { wallet: ledger.wallet, missionId };
      });
    },

    async claimAchievementReward(data, ctx) {
      const { uid } = requireAuth(ctx);
      const achievementId = assertString(data?.achievementId, 'achievementId', 1, 64);
      const idempotencyKey = assertString(data?.idempotencyKey || `ach_${uid}_${achievementId}`, 'idempotencyKey', 4, 128);

      return db.runTransaction(async (tx) => {
        const aSnap = await tx.get(`achievements/${achievementId}`);
        if (!aSnap.exists) throw new HttpsError('not-found', 'Achievement not found.');
        const ach = aSnap.data;

        const userSnap = await tx.get(`users/${uid}`);
        if (!userSnap.exists) throw new HttpsError('not-found', 'Profile not found.');
        const profile = userSnap.data;

        if (profile.achievements?.[achievementId]?.claimed) {
          throw new HttpsError('already-exists', 'Achievement already claimed.');
        }

        const currentVal = ach.metric === 'completedLevels'
          ? Number(profile.completedLevels || 0)
          : Number(profile.stats?.[ach.metric] || 0);
        if (currentVal < Number(ach.target || 1)) {
          throw new HttpsError('failed-precondition', 'Achievement requirements not met.');
        }

        const ledger = await applyLedgerTransaction(tx, db, {
          uid,
          currency: ach.rewardCurrency || 'gems',
          signedAmount: Math.trunc(ach.rewardAmount || 10),
          transactionType: 'achievement_reward',
          referenceId: achievementId,
          idempotencyKey
        });

        const updatedProfile = structuredClone(profile);
        updatedProfile.achievements = updatedProfile.achievements || {};
        updatedProfile.achievements[achievementId] = { unlocked: true, claimed: true, claimedAt: db.nowMs() };
        tx.set(`users/${uid}`, updatedProfile);
        return { wallet: ledger.wallet, profile: updatedProfile };
      });
    },

    async claimEventReward(data, ctx) {
      const { uid } = requireAuth(ctx);
      const eventId = assertString(data?.eventId, 'eventId', 1, 64);
      const milestoneId = assertString(data?.milestoneId, 'milestoneId', 1, 64);
      const idempotencyKey = assertString(data?.idempotencyKey || `ev_${uid}_${eventId}_${milestoneId}`, 'idempotencyKey', 4, 128);

      return db.runTransaction(async (tx) => {
        const evSnap = await tx.get(`events/${eventId}`);
        if (!evSnap.exists) throw new HttpsError('not-found', 'Event not found.');
        const ev = evSnap.data;
        if (ev.publicationState !== 'published') {
          throw new HttpsError('failed-precondition', 'Event is not active.');
        }
        const now = db.nowMs();
        if (ev.endTimestamp && now > Date.parse(ev.endTimestamp)) {
          throw new HttpsError('failed-precondition', 'Event has expired.');
        }

        const partSnap = await tx.get(`events/${eventId}/participants/${uid}`);
        if (!partSnap.exists) {
          throw new HttpsError('failed-precondition', 'Join event before claiming rewards.');
        }
        const part = structuredClone(partSnap.data);
        if (part.claimedMilestones?.[milestoneId]) {
          throw new HttpsError('already-exists', 'Milestone already claimed.');
        }

        const milestone = (ev.rewards || []).find((r) => r.milestoneId === milestoneId);
        if (!milestone) throw new HttpsError('not-found', 'Milestone not found in event.');
        if (Number(part.score || 0) < Number(milestone.minScore || 0)) {
          throw new HttpsError('failed-precondition', 'Event score requirement not met.');
        }

        const ledger = await applyLedgerTransaction(tx, db, {
          uid,
          currency: milestone.currency || 'eventTokens',
          signedAmount: Math.trunc(milestone.amount || 50),
          transactionType: 'event_reward',
          referenceId: `${eventId}:${milestoneId}`,
          idempotencyKey
        });
        part.claimedMilestones = part.claimedMilestones || {};
        part.claimedMilestones[milestoneId] = true;
        tx.set(`events/${eventId}/participants/${uid}`, part);
        return { wallet: ledger.wallet, participant: part };
      });
    }
  };
}
