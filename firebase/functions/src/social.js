import { HttpsError, assertString, makeId, requireAuth, enforceRateLimit } from './validators.js';

export function createSocialHandlers(db) {
  return {
    async sendFriendRequest(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'friendReq', 15);
      const targetUid = assertString(data?.targetUid, 'targetUid', 2, 64);
      if (targetUid === uid) throw new HttpsError('invalid-argument', 'Cannot add yourself.');

      const targetSnap = await db.get(`users/${targetUid}`);
      if (!targetSnap.exists) throw new HttpsError('not-found', 'Player UID not found.');

      const blockSnap = await db.get(`blocks/${targetUid}_${uid}`);
      if (blockSnap.exists) throw new HttpsError('permission-denied', 'Cannot send friend request to this user.');

      const senderSnap = await db.get(`users/${uid}`);
      await db.set(`friends/${targetUid}/requests/${uid}`, {
        fromUid: uid,
        fromUsername: senderSnap.data?.username || uid,
        createdAt: db.nowMs()
      });
      return { sent: true, targetUid };
    },

    async respondFriendRequest(data, ctx) {
      const { uid } = requireAuth(ctx);
      const fromUid = assertString(data?.fromUid, 'fromUid', 2, 64);
      const accept = Boolean(data?.accept);

      return db.runTransaction(async (tx) => {
        const reqPath = `friends/${uid}/requests/${fromUid}`;
        const reqSnap = await tx.get(reqPath);
        if (!reqSnap.exists) throw new HttpsError('not-found', 'Friend request not found.');
        tx.delete(reqPath);

        if (accept) {
          const meSnap = await tx.get(`users/${uid}`);
          const themSnap = await tx.get(`users/${fromUid}`);
          tx.set(`friends/${uid}/list/${fromUid}`, {
            uid: fromUid,
            username: themSnap.data?.username || fromUid,
            addedAt: db.nowMs()
          });
          tx.set(`friends/${fromUid}/list/${uid}`, {
            uid,
            username: meSnap.data?.username || uid,
            addedAt: db.nowMs()
          });
        }
        return { accepted: accept, fromUid };
      });
    },

    async getFriendsOverview(_data, ctx) {
      const { uid } = requireAuth(ctx);
      const [friendRefs, requests] = await Promise.all([
        db.listCollection(`friends/${uid}/list`),
        db.listCollection(`friends/${uid}/requests`)
      ]);
      const friends = [];
      for (const ref of friendRefs) {
        const p = await db.get(`users/${ref.uid}`);
        if (p.exists) {
          friends.push({
            uid: ref.uid,
            username: p.data.username,
            playerLevel: p.data.playerLevel,
            highestScore: p.data.highestScore,
            completedLevels: p.data.completedLevels
          });
        }
      }
      return { friends, requests };
    },

    async removeFriend(data, ctx) {
      const { uid } = requireAuth(ctx);
      const targetUid = assertString(data?.targetUid, 'targetUid', 2, 64);
      await db.delete(`friends/${uid}/list/${targetUid}`);
      await db.delete(`friends/${targetUid}/list/${uid}`);
      return { removed: true };
    },

    async blockUser(data, ctx) {
      const { uid } = requireAuth(ctx);
      const targetUid = assertString(data?.targetUid, 'targetUid', 2, 64);
      await db.set(`blocks/${uid}_${targetUid}`, { uid, targetUid, blockedAt: db.nowMs() });
      await db.delete(`friends/${uid}/list/${targetUid}`);
      await db.delete(`friends/${targetUid}/list/${uid}`);
      return { blocked: true };
    },

    async reportUser(data, ctx) {
      const { uid } = requireAuth(ctx);
      const targetUid = assertString(data?.targetUid, 'targetUid', 2, 64);
      const reason = assertString(data?.reason || 'abuse', 'reason', 2, 240);
      const reportId = makeId('rep');
      await db.set(`playerReports/${reportId}`, {
        reportId,
        reporterUid: uid,
        targetUid,
        reason,
        status: 'open',
        createdAt: db.nowMs()
      });
      return { reportId };
    },

    async submitSupportTicket(data, ctx) {
      const { uid } = requireAuth(ctx);
      await enforceRateLimit(db, uid, 'supportTicket', 5);
      const subject = assertString(data?.subject, 'subject', 3, 120);
      const message = assertString(data?.message, 'message', 5, 2000);
      const ticketId = makeId('tkt');
      await db.set(`supportTickets/${ticketId}`, {
        ticketId,
        uid,
        subject,
        message,
        status: 'open',
        createdAt: db.nowMs()
      });
      return { ticketId };
    }
  };
}
