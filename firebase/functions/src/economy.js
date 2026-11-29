import { HttpsError, assertString, makeId, requireAuth, enforceRateLimit } from './validators.js';

export const UPGRADE_DEFS = {
  coin_magnet: { maxTier: 6, prices: [150, 350, 750, 1500, 3000, 6000] },
  shield_duration: { maxTier: 6, prices: [200, 450, 900, 1800, 3500, 7000] },
  score_multiplier: { maxTier: 6, prices: [250, 600, 1200, 2400, 4800, 9500] },
  powerup_duration: { maxTier: 6, prices: [180, 400, 850, 1700, 3400, 6800] }
};

export const ALLOWED_CURRENCIES = new Set(['coins', 'gems', 'eventTokens']);

/**
 * Atomically applies a signed currency delta and writes an immutable transaction ledger record.
 * Enforces idempotency via wallets/{uid}/idempotency/{key}.
 */
export async function applyLedgerTransaction(tx, db, {
  uid,
  currency,
  signedAmount,
  transactionType,
  referenceId,
  idempotencyKey
}) {
  if (!ALLOWED_CURRENCIES.has(currency)) {
    throw new HttpsError('invalid-argument', `Unsupported currency: ${currency}`);
  }
  if (!Number.isInteger(signedAmount) || signedAmount === 0) {
    throw new HttpsError('invalid-argument', 'signedAmount must be a non-zero integer.');
  }
  const idemPath = `wallets/${uid}/idempotency/${idempotencyKey}`;
  const idemSnap = await tx.get(idemPath);
  if (idemSnap.exists) {
    return { duplicate: true, transactionId: idemSnap.data.transactionId, wallet: null };
  }

  const walletPath = `wallets/${uid}`;
  const walletSnap = await tx.get(walletPath);
  const wallet = walletSnap.exists
    ? { ...walletSnap.data }
    : { coins: 0, gems: 0, eventTokens: 0, eventTokenExpiryIso: null };

  const current = Number(wallet[currency] || 0);
  const next = current + signedAmount;
  if (next < 0) {
    throw new HttpsError('failed-precondition', `Insufficient ${currency} balance.`);
  }
  wallet[currency] = next;
  wallet.updatedAt = db.nowMs();

  const transactionId = makeId('tx');
  const txRecord = {
    transactionId,
    uid,
    currency,
    signedAmount,
    transactionType,
    referenceId,
    serverTimestamp: db.nowMs(),
    status: 'completed',
    idempotencyKey
  };

  tx.set(walletPath, wallet);
  tx.set(`wallets/${uid}/transactions/${transactionId}`, txRecord);
  tx.set(idemPath, { transactionId, serverTimestamp: db.nowMs() });
  return { duplicate: false, transactionId, wallet };
}

export function createEconomyHandlers(db) {
  return {
    async purchaseItem(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'purchaseItem', 20);
      const productId = assertString(data?.productId, 'productId', 1, 64);
      const idempotencyKey = assertString(data?.idempotencyKey, 'idempotencyKey', 4, 128);

      return db.runTransaction(async (tx) => {
        const prodSnap = await tx.get(`shopCatalog/${productId}`);
        if (!prodSnap.exists || prodSnap.data.available !== true) {
          throw new HttpsError('not-found', 'Product is unavailable.');
        }
        const prod = prodSnap.data;
        if (prod.expiresAt && db.nowMs() > Date.parse(prod.expiresAt)) {
          throw new HttpsError('failed-precondition', 'Product offer has expired.');
        }

        const invPath = `inventories/${uid}`;
        const invSnap = await tx.get(invPath);
        const inv = invSnap.exists ? structuredClone(invSnap.data) : {
          ownedSkins: ['sky_runner'],
          equippedSkin: 'sky_runner',
          utilities: { shield: 0, coin_magnet: 0, score_booster: 0, revive_token: 0, double_coins: 0, temporary_boost: 0 },
          entitlements: { noAds: false }
        };

        const ledgerRes = await applyLedgerTransaction(tx, db, {
          uid,
          currency: prod.currency,
          signedAmount: -Math.abs(Math.trunc(prod.price)),
          transactionType: 'shop_purchase',
          referenceId: productId,
          idempotencyKey
        });

        if (ledgerRes.duplicate) {
          const wSnap = await tx.get(`wallets/${uid}`);
          return { duplicate: true, wallet: wSnap.data, inventory: inv };
        }

        const grants = prod.grantType === 'bundle'
          ? (prod.grants || [])
          : [{ type: prod.grantType, id: prod.grantId, qty: prod.grantQty || 1 }];

        for (const g of grants) {
          if (g.type === 'skin') {
            if (!inv.ownedSkins.includes(g.id)) {
              inv.ownedSkins.push(g.id);
            }
          } else if (g.type === 'utility') {
            inv.utilities = inv.utilities || {};
            inv.utilities[g.id] = Number(inv.utilities[g.id] || 0) + Number(g.qty || 1);
          }
        }
        tx.set(invPath, inv);
        return { duplicate: false, transactionId: ledgerRes.transactionId, wallet: ledgerRes.wallet, inventory: inv };
      });
    },

    async upgradeItem(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'upgradeItem', 20);
      const upgradeId = assertString(data?.upgradeId, 'upgradeId', 1, 48);
      const idempotencyKey = assertString(data?.idempotencyKey, 'idempotencyKey', 4, 128);

      const def = UPGRADE_DEFS[upgradeId];
      if (!def) {
        throw new HttpsError('invalid-argument', 'Unknown upgradeId.');
      }

      return db.runTransaction(async (tx) => {
        const upgPath = `upgrades/${uid}`;
        const upgSnap = await tx.get(upgPath);
        const upgrades = upgSnap.exists
          ? { ...upgSnap.data }
          : { coin_magnet: 0, shield_duration: 0, score_multiplier: 0, powerup_duration: 0 };

        const currentTier = Number(upgrades[upgradeId] || 0);
        if (currentTier >= def.maxTier) {
          throw new HttpsError('failed-precondition', 'Upgrade already at maximum tier.');
        }

        const price = def.prices[currentTier];
        const ledgerRes = await applyLedgerTransaction(tx, db, {
          uid,
          currency: 'coins',
          signedAmount: -price,
          transactionType: 'upgrade_purchase',
          referenceId: `${upgradeId}_tier_${currentTier + 1}`,
          idempotencyKey
        });

        if (ledgerRes.duplicate) {
          const wSnap = await tx.get(`wallets/${uid}`);
          return { duplicate: true, wallet: wSnap.data, upgrades };
        }

        upgrades[upgradeId] = currentTier + 1;
        tx.set(upgPath, upgrades);
        return { duplicate: false, wallet: ledgerRes.wallet, upgrades };
      });
    },

    async equipSkin(data, ctx) {
      const { uid } = requireAuth(ctx);
      const skinId = assertString(data?.skinId, 'skinId', 1, 64);

      return db.runTransaction(async (tx) => {
        const invPath = `inventories/${uid}`;
        const invSnap = await tx.get(invPath);
        if (!invSnap.exists) {
          throw new HttpsError('not-found', 'Inventory not initialized.');
        }
        const inv = structuredClone(invSnap.data);
        if (!inv.ownedSkins.includes(skinId)) {
          throw new HttpsError('permission-denied', 'Skin is not owned.');
        }
        inv.equippedSkin = skinId;
        tx.set(invPath, inv);
        return { inventory: inv };
      });
    },

    async consumeUtility(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'consumeUtility', 30);
      const utilityId = assertString(data?.utilityId, 'utilityId', 1, 48);
      const idempotencyKey = assertString(data?.idempotencyKey, 'idempotencyKey', 4, 128);

      return db.runTransaction(async (tx) => {
        const idemPath = `wallets/${uid}/idempotency/${idempotencyKey}`;
        if ((await tx.get(idemPath)).exists) {
          const invSnap = await tx.get(`inventories/${uid}`);
          return { duplicate: true, inventory: invSnap.data };
        }
        const invPath = `inventories/${uid}`;
        const invSnap = await tx.get(invPath);
        if (!invSnap.exists) {
          throw new HttpsError('not-found', 'Inventory not initialized.');
        }
        const inv = structuredClone(invSnap.data);
        const cur = Number(inv.utilities?.[utilityId] || 0);
        if (cur <= 0) {
          throw new HttpsError('failed-precondition', `No ${utilityId} utilities remaining.`);
        }
        inv.utilities[utilityId] = cur - 1;
        tx.set(invPath, inv);
        tx.set(idemPath, { utilityId, serverTimestamp: db.nowMs() });
        return { duplicate: false, inventory: inv };
      });
    }
  };
}
