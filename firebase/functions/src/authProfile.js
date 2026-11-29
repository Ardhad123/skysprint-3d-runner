import { HttpsError, assertString, requireAuth, enforceRateLimit } from './validators.js';

const USERNAME_RE = /^[a-zA-Z0-9_]{3,18}$/;

export function createAuthProfileHandlers(db) {
  return {
    async initPlayerProfile(data, ctx) {
      const auth = requireAuth(ctx);
      const uid = auth.uid;

      return db.runTransaction(async (tx) => {
        const userPath = `users/${uid}`;
        const userSnap = await tx.get(userPath);
        const walletSnap = await tx.get(`wallets/${uid}`);
        const invSnap = await tx.get(`inventories/${uid}`);
        const upgSnap = await tx.get(`upgrades/${uid}`);

        if (userSnap.exists) {
          const profile = userSnap.data;
          if (profile.banned) {
            throw new HttpsError('permission-denied', 'Account is suspended.');
          }
          return {
            profile,
            wallet: walletSnap.data || { coins: 0, gems: 0, eventTokens: 0 },
            inventory: invSnap.data || { ownedSkins: ['sky_runner'], equippedSkin: 'sky_runner', utilities: {}, entitlements: { noAds: false } },
            upgrades: upgSnap.data || { coin_magnet: 0, shield_duration: 0, score_multiplier: 0, powerup_duration: 0 }
          };
        }

        const defaultName = `Runner_${uid.slice(0, 6)}`;
        const profile = {
          uid,
          username: defaultName,
          usernameLower: defaultName.toLowerCase(),
          avatar: 'sky_runner',
          playerLevel: 1,
          xp: 0,
          completedLevels: 0,
          highestScore: 0,
          stats: { totalRuns: 0, totalDistance: 0, totalCoinsCollected: 0 },
          achievements: {},
          registrationTimestamp: db.nowMs(),
          seasonProgress: { currentSeason: 'season_1', points: 0 },
          showcaseSlots: ['sky_runner'],
          banned: false
        };
        const wallet = { coins: 100, gems: 10, eventTokens: 0, eventTokenExpiryIso: null, updatedAt: db.nowMs() };
        const inventory = {
          ownedSkins: ['sky_runner'],
          equippedSkin: 'sky_runner',
          utilities: { shield: 1, coin_magnet: 1, score_booster: 0, revive_token: 0, double_coins: 0, temporary_boost: 0 },
          entitlements: { noAds: false }
        };
        const upgrades = { coin_magnet: 0, shield_duration: 0, score_multiplier: 0, powerup_duration: 0 };

        tx.set(userPath, profile);
        tx.set(`wallets/${uid}`, wallet);
        tx.set(`inventories/${uid}`, inventory);
        tx.set(`upgrades/${uid}`, upgrades);
        tx.set(`usernames/${profile.usernameLower}`, { uid });
        return { profile, wallet, inventory, upgrades };
      });
    },

    async getPlayerProfile(_data, ctx) {
      const { uid } = requireAuth(ctx);
      const snap = await db.get(`users/${uid}`);
      if (!snap.exists) {
        throw new HttpsError('not-found', 'Profile not initialized.');
      }
      return { profile: snap.data };
    },

    async updateProfileFields(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'updateProfile', 15);
      const allowed = {};
      if (data?.avatar !== undefined) {
        allowed.avatar = assertString(data.avatar, 'avatar', 2, 40);
      }
      if (Array.isArray(data?.showcaseSlots)) {
        allowed.showcaseSlots = data.showcaseSlots.slice(0, 3).map((s) => String(s).slice(0, 40));
      }
      return db.runTransaction(async (tx) => {
        const snap = await tx.get(`users/${uid}`);
        if (!snap.exists) throw new HttpsError('not-found', 'Profile not found.');
        const updated = { ...snap.data, ...allowed, updatedAt: db.nowMs() };
        tx.set(`users/${uid}`, updated);
        return { profile: updated };
      });
    },

    async changeUsername(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'changeUsername', 5);
      const username = assertString(data?.username, 'username', 3, 18);
      if (!USERNAME_RE.test(username)) {
        throw new HttpsError('invalid-argument', 'Username may contain letters, numbers, and underscores only.');
      }
      const lower = username.toLowerCase();

      return db.runTransaction(async (tx) => {
        const userSnap = await tx.get(`users/${uid}`);
        if (!userSnap.exists) throw new HttpsError('not-found', 'Profile not found.');
        const nameSnap = await tx.get(`usernames/${lower}`);
        if (nameSnap.exists && nameSnap.data.uid !== uid) {
          throw new HttpsError('already-exists', 'Username is already taken.');
        }
        const oldLower = userSnap.data.usernameLower;
        if (oldLower && oldLower !== lower) {
          tx.delete(`usernames/${oldLower}`);
        }
        const updated = { ...userSnap.data, username, usernameLower: lower, updatedAt: db.nowMs() };
        tx.set(`usernames/${lower}`, { uid });
        tx.set(`users/${uid}`, updated);
        return { profile: updated };
      });
    },

    async exportPlayerData(_data, ctx) {
      const { uid } = requireAuth(ctx);
      const [profile, wallet, inventory, upgrades, transactions] = await Promise.all([
        db.get(`users/${uid}`),
        db.get(`wallets/${uid}`),
        db.get(`inventories/${uid}`),
        db.get(`upgrades/${uid}`),
        db.listCollection(`wallets/${uid}/transactions`)
      ]);
      return {
        exportedAt: new Date(db.nowMs()).toISOString(),
        profile: profile.data || null,
        wallet: wallet.data || null,
        inventory: inventory.data || null,
        upgrades: upgrades.data || null,
        transactions
      };
    },

    async deletePlayerAccount(data, ctx) {
      const { uid } = requireAuth(ctx);
      if (data?.confirm !== true) {
        throw new HttpsError('invalid-argument', 'Explicit confirmation is required.');
      }
      await db.runTransaction(async (tx) => {
        const userSnap = await tx.get(`users/${uid}`);
        if (userSnap.exists && userSnap.data.usernameLower) {
          tx.delete(`usernames/${userSnap.data.usernameLower}`);
        }
        tx.delete(`users/${uid}`);
        tx.delete(`wallets/${uid}`);
        tx.delete(`inventories/${uid}`);
        tx.delete(`upgrades/${uid}`);
        tx.delete(`leaderboards/all_time/entries/${uid}`);
        tx.delete(`leaderboards/weekly/entries/${uid}`);
        tx.delete(`leaderboards/monthly/entries/${uid}`);
        tx.set(`deletedAccounts/${uid}`, { uid, deletedAt: db.nowMs() });
      });
      return { deleted: true, uid };
    }
  };
}
