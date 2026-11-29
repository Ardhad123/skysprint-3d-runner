import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onCall, HttpsError as FirebaseHttpsError } from 'firebase-functions/v2/https';

import { createAuthProfileHandlers } from './src/authProfile.js';
import { createEconomyHandlers } from './src/economy.js';
import { createGameplayHandlers } from './src/gameplay.js';
import { createRewardsHandlers } from './src/rewards.js';
import { createLeaderboardHandlers } from './src/leaderboards.js';
import { createSocialHandlers } from './src/social.js';
import { createLiveOpsHandlers } from './src/liveOps.js';
import { createMonetizationHandlers } from './src/monetization.js';
import { createPlayApiVerifier } from './src/playApiVerifier.js';
import { createAdminHelpers } from './src/admin.js';
import { HttpsError } from './src/validators.js';

initializeApp();
const firestore = getFirestore();

function makeFirestoreAdapter(fs) {
  return {
    nowMs: () => Date.now(),
    async get(path) {
      const snap = await fs.doc(path).get();
      return { exists: snap.exists, data: snap.data() };
    },
    async set(path, data, opts) {
      await fs.doc(path).set(data, opts || {});
    },
    async delete(path) {
      await fs.doc(path).delete();
    },
    async listCollection(colPath) {
      const snap = await fs.collection(colPath).get();
      return snap.docs.map((d) => d.data());
    },
    async runTransaction(fn) {
      return fs.runTransaction(async (tx) => {
        const txAdapter = {
          async get(path) {
            const snap = await tx.get(fs.doc(path));
            return { exists: snap.exists, data: snap.data() };
          },
          set(path, data, opts) {
            tx.set(fs.doc(path), data, opts || {});
          },
          delete(path) {
            tx.delete(fs.doc(path));
          }
        };
        return fn(txAdapter);
      });
    }
  };
}

const db = makeFirestoreAdapter(firestore);
const adminTools = createAdminHelpers(db);
const authProfile = createAuthProfileHandlers(db);
const economy = createEconomyHandlers(db);
const gameplay = createGameplayHandlers(db);
const rewards = createRewardsHandlers(db);
const leaderboards = createLeaderboardHandlers(db);
const social = createSocialHandlers(db);
const liveOps = createLiveOpsHandlers(db, adminTools.requireAdmin, adminTools.writeAuditLog);
const playVerifier = createPlayApiVerifier(process.env.GOOGLE_PLAY_PACKAGE_NAME);
const monetization = createMonetizationHandlers(db, playVerifier);

function wrap(handler) {
  return onCall({ cors: true }, async (req) => {
    try {
      return await handler(req.data || {}, { auth: req.auth || null });
    } catch (err) {
      if (err instanceof HttpsError) {
        throw new FirebaseHttpsError(err.code, err.message, err.details);
      }
      throw err;
    }
  });
}

export const initPlayerProfile = wrap(authProfile.initPlayerProfile);
export const getPlayerProfile = wrap(authProfile.getPlayerProfile);
export const updateProfileFields = wrap(authProfile.updateProfileFields);
export const changeUsername = wrap(authProfile.changeUsername);
export const exportPlayerData = wrap(authProfile.exportPlayerData);
export const deletePlayerAccount = wrap(authProfile.deletePlayerAccount);

export const startGameplaySession = wrap(gameplay.startGameplaySession);
export const submitGameplayResult = wrap(gameplay.submitGameplayResult);

export const purchaseItem = wrap(economy.purchaseItem);
export const upgradeItem = wrap(economy.upgradeItem);
export const equipSkin = wrap(economy.equipSkin);
export const consumeUtility = wrap(economy.consumeUtility);

export const claimDailyReward = wrap(rewards.claimDailyReward);
export const claimMissionReward = wrap(rewards.claimMissionReward);
export const claimAchievementReward = wrap(rewards.claimAchievementReward);
export const claimEventReward = wrap(rewards.claimEventReward);

export const retrieveGlobalRanks = wrap(leaderboards.retrieveGlobalRanks);
export const retrievePlayerRank = wrap(leaderboards.retrievePlayerRank);
export const resetPeriodicLeaderboard = wrap((d, c) => leaderboards.resetPeriodicLeaderboard(d, c, adminTools.requireAdmin));

export const sendFriendRequest = wrap(social.sendFriendRequest);
export const respondFriendRequest = wrap(social.respondFriendRequest);
export const getFriendsOverview = wrap(social.getFriendsOverview);
export const removeFriend = wrap(social.removeFriend);
export const blockUser = wrap(social.blockUser);
export const reportUser = wrap(social.reportUser);
export const submitSupportTicket = wrap(social.submitSupportTicket);

export const getLiveContent = wrap(liveOps.getLiveContent);
export const joinEvent = wrap(liveOps.joinEvent);
export const submitEventScore = wrap(liveOps.submitEventScore);
export const publishEvent = wrap(liveOps.publishEvent);
export const publishShopRotation = wrap(liveOps.publishShopRotation);
export const publishGameConfig = wrap(liveOps.publishGameConfig);
export const sendAnnouncement = wrap(liveOps.sendAnnouncement);

export const verifyGooglePlayPurchase = wrap(monetization.verifyGooglePlayPurchase);
export const validateNoAdsEntitlement = wrap(monetization.validateNoAdsEntitlement);
export const handlePlayRefundOrRevocation = wrap((d, c) => monetization.handlePlayRefundOrRevocation(d, c, adminTools.requireAdmin));

export const getAdminDashboardSnapshot = wrap(adminTools.handlers.getAdminDashboardSnapshot);
export const moderatePlayer = wrap(adminTools.handlers.moderatePlayer);
export const manageAdminRole = wrap(adminTools.handlers.manageAdminRole);
