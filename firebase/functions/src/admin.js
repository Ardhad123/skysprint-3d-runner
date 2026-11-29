import { HttpsError, assertString, makeId, requireAuth } from './validators.js';
import { applyLedgerTransaction } from './economy.js';

export const ADMIN_ROLES = new Set([
  'super_admin',
  'admin',
  'event_manager',
  'content_manager',
  'read_only_analyst'
]);

export function createAdminHelpers(db) {
  async function requireAdmin(ctx, allowedRoles = [...ADMIN_ROLES]) {
    const { uid } = requireAuth(ctx);
    const snap = await db.get(`adminUsers/${uid}`);
    if (!snap.exists || snap.data.active !== true) {
      throw new HttpsError('permission-denied', 'Admin privileges required.');
    }
    const role = snap.data.role;
    if (!allowedRoles.includes(role)) {
      throw new HttpsError('permission-denied', `Role '${role}' is not authorized for this action.`);
    }
    return { uid, role };
  }

  async function writeAuditLog(actorUid, action, target, details = {}) {
    const logId = makeId('aud');
    await db.set(`adminAuditLogs/${logId}`, {
      logId,
      actorUid,
      action,
      target,
      details,
      timestamp: db.nowMs()
    });
    return logId;
  }

  const handlers = {
    async getAdminDashboardSnapshot(_data, ctx) {
      const admin = await requireAdmin(ctx);
      const [users, events, missions, shopCatalog, skins, announcements, reports, tickets, auditLogs, cfg, admins] = await Promise.all([
        db.listCollection('users'),
        db.listCollection('events'),
        db.listCollection('missions'),
        db.listCollection('shopCatalog'),
        db.listCollection('skinsCatalog'),
        db.listCollection('announcements'),
        db.listCollection('playerReports'),
        db.listCollection('supportTickets'),
        db.listCollection('adminAuditLogs'),
        db.get('gameConfig/active'),
        db.listCollection('adminUsers')
      ]);

      return {
        actor: admin,
        overview: {
          totalPlayers: users.length,
          publishedEvents: events.filter((e) => e.publicationState === 'published').length,
          openReports: reports.filter((r) => r.status === 'open').length,
          openTickets: tickets.filter((t) => t.status === 'open').length
        },
        users: users.slice(0, 100),
        events,
        missions,
        shopCatalog,
        skins,
        announcements,
        reports,
        tickets,
        auditLogs: auditLogs.sort((a, b) => (b.timestamp || 0) - (a.timestamp || 0)).slice(0, 100),
        gameConfig: cfg.exists ? cfg.data : {},
        admins
      };
    },

    async moderatePlayer(data, ctx) {
      const admin = await requireAdmin(ctx, ['super_admin', 'admin']);
      const targetUid = assertString(data?.targetUid, 'targetUid', 2, 64);
      const action = assertString(data?.action, 'action', 2, 32);

      if (action === 'ban' || action === 'unban') {
        const userSnap = await db.get(`users/${targetUid}`);
        if (!userSnap.exists) throw new HttpsError('not-found', 'Player not found.');
        await db.set(`users/${targetUid}`, { ...userSnap.data, banned: action === 'ban', updatedAt: db.nowMs() });
        await writeAuditLog(admin.uid, `player_${action}`, `users/${targetUid}`, { reason: data?.reason || '' });
        return { ok: true, banned: action === 'ban' };
      }

      if (action === 'grant_currency') {
        const currency = assertString(data?.currency, 'currency', 3, 16);
        const amount = Math.trunc(Number(data?.amount || 0));
        const reason = assertString(data?.reason || 'admin_compensation', 'reason', 2, 120);
        const res = await db.runTransaction((tx) => applyLedgerTransaction(tx, db, {
          uid: targetUid,
          currency,
          signedAmount: amount,
          transactionType: 'admin_grant',
          referenceId: reason,
          idempotencyKey: `adm_${admin.uid}_${targetUid}_${db.nowMs()}`
        }));
        await writeAuditLog(admin.uid, 'grant_currency', `wallets/${targetUid}`, { currency, amount, reason });
        return { ok: true, wallet: res.wallet };
      }

      throw new HttpsError('invalid-argument', 'Unknown moderation action.');
    },

    async manageAdminRole(data, ctx) {
      const admin = await requireAdmin(ctx, ['super_admin']);
      const targetUid = assertString(data?.targetUid, 'targetUid', 2, 64);
      const role = assertString(data?.role, 'role', 3, 32);
      const active = data?.active !== false;
      if (!ADMIN_ROLES.has(role)) throw new HttpsError('invalid-argument', 'Invalid admin role.');

      await db.set(`adminUsers/${targetUid}`, {
        uid: targetUid,
        role,
        active,
        updatedAt: db.nowMs(),
        updatedBy: admin.uid
      });
      await writeAuditLog(admin.uid, 'manageAdminRole', `adminUsers/${targetUid}`, { role, active });
      return { uid: targetUid, role, active };
    }
  };

  return { requireAdmin, writeAuditLog, handlers };
}
