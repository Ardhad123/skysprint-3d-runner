import { HttpsError, assertString, makeId, requireAuth, enforceRateLimit } from './validators.js';
import { applyLedgerTransaction } from './economy.js';

export const PLAY_PRODUCTS = {
  no_ads_permanent: { type: 'entitlement', entitlement: 'noAds' },
  gems_100: { type: 'gems', amount: 100 },
  gems_500: { type: 'gems', amount: 500 },
  gems_1200: { type: 'gems', amount: 1200 }
};

export function createMonetizationHandlers(db, playVerifier = null) {
  return {
    async verifyGooglePlayPurchase(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'verifyPlayPurchase', 10);
      const productId = assertString(data?.productId, 'productId', 1, 64);
      const purchaseToken = assertString(data?.purchaseToken, 'purchaseToken', 8, 512);
      const orderId = assertString(data?.orderId || purchaseToken.slice(0, 32), 'orderId', 4, 128);
      const idempotencyKey = assertString(data?.idempotencyKey || `iap_${orderId}`, 'idempotencyKey', 4, 128);

      const sku = PLAY_PRODUCTS[productId];
      if (!sku) throw new HttpsError('not-found', 'Unknown Google Play SKU.');

      if (!playVerifier) {
        throw new HttpsError(
          'failed-precondition',
          'Google Play Developer API verifier is not configured in this environment. Never trust unverified client purchases.'
        );
      }

      const verified = await playVerifier({ productId, purchaseToken, orderId });
      if (!verified || verified.purchaseState !== 0) {
        throw new HttpsError('permission-denied', 'Google Play purchase verification failed or purchase not completed.');
      }

      return db.runTransaction(async (tx) => {
        const receiptPath = `iapReceipts/${purchaseToken}`;
        const existingReceipt = await tx.get(receiptPath);
        if (existingReceipt.exists) {
          throw new HttpsError('already-exists', 'Purchase token has already been redeemed.');
        }

        const invPath = `inventories/${uid}`;
        const invSnap = await tx.get(invPath);
        const inv = invSnap.exists ? structuredClone(invSnap.data) : {
          ownedSkins: ['sky_runner'],
          equippedSkin: 'sky_runner',
          utilities: {},
          entitlements: { noAds: false }
        };

        let wallet = (await tx.get(`wallets/${uid}`)).data;
        if (sku.type === 'entitlement') {
          inv.entitlements = inv.entitlements || {};
          inv.entitlements[sku.entitlement] = true;
          tx.set(invPath, inv);
        } else if (sku.type === 'gems') {
          const ledger = await applyLedgerTransaction(tx, db, {
            uid,
            currency: 'gems',
            signedAmount: sku.amount,
            transactionType: 'iap_gem_pack',
            referenceId: `${productId}:${orderId}`,
            idempotencyKey
          });
          wallet = ledger.wallet;
        }

        tx.set(receiptPath, {
          purchaseToken,
          orderId,
          productId,
          uid,
          status: 'verified',
          verifiedAt: db.nowMs()
        });
        return { verified: true, productId, inventory: inv, wallet };
      });
    },

    async validateNoAdsEntitlement(_data, ctx) {
      const { uid } = requireAuth(ctx);
      const invSnap = await db.get(`inventories/${uid}`);
      const noAds = Boolean(invSnap.exists && invSnap.data.entitlements?.noAds);
      return {
        noAds,
        rewardedAdsRemainAvailable: true,
        inventory: invSnap.data || null
      };
    },

    async handlePlayRefundOrRevocation(data, ctx, requireAdminFn) {
      if (requireAdminFn) {
        await requireAdminFn(ctx, ['super_admin', 'admin']);
      }
      const purchaseToken = assertString(data?.purchaseToken, 'purchaseToken', 8, 512);
      const reason = String(data?.reason || 'refund_or_chargeback');

      return db.runTransaction(async (tx) => {
        const receiptPath = `iapReceipts/${purchaseToken}`;
        const recSnap = await tx.get(receiptPath);
        if (!recSnap.exists) throw new HttpsError('not-found', 'Receipt not found.');
        const rec = recSnap.data;
        if (rec.status === 'revoked') {
          return { alreadyRevoked: true };
        }
        const sku = PLAY_PRODUCTS[rec.productId];
        const uid = rec.uid;
        const invSnap = await tx.get(`inventories/${uid}`);
        const inv = invSnap.exists ? structuredClone(invSnap.data) : null;

        if (sku?.type === 'entitlement' && inv) {
          inv.entitlements = inv.entitlements || {};
          inv.entitlements[sku.entitlement] = false;
          tx.set(`inventories/${uid}`, inv);
        } else if (sku?.type === 'gems') {
          const wSnap = await tx.get(`wallets/${uid}`);
          const currentGems = Number(wSnap.data?.gems || 0);
          const clawback = Math.min(currentGems, sku.amount);
          if (clawback > 0) {
            await applyLedgerTransaction(tx, db, {
              uid,
              currency: 'gems',
              signedAmount: -clawback,
              transactionType: 'iap_refund_revocation',
              referenceId: rec.orderId,
              idempotencyKey: `revoke_${purchaseToken}`
            });
          }
        }
        tx.set(receiptPath, { ...rec, status: 'revoked', reason, revokedAt: db.nowMs() });
        tx.set(`adminAuditLogs/${makeId('aud')}`, {
          actorUid: ctx?.auth?.uid || 'system_rtdn',
          action: 'iap_revoked',
          target: receiptPath,
          details: { uid, productId: rec.productId, reason },
          timestamp: db.nowMs()
        });
        return { revoked: true, uid, productId: rec.productId };
      });
    }
  };
}
