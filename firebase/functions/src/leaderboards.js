import { HttpsError, assertInt, assertString, requireAuth } from './validators.js';

const VALID_BOARDS = new Set([
  'all_time', 'weekly', 'monthly', 'highest_score', 'most_levels', 'highest_xp', 'event', 'friends'
]);

function sortEntries(entries) {
  return [...entries].sort((a, b) => {
    if (b.value !== a.value) return b.value - a.value;
    // Tie-breaking rule: earlier achievement timestamp wins
    return (a.achievedAt || 0) - (b.achievedAt || 0);
  });
}

export function createLeaderboardHandlers(db) {
  return {
    async retrieveGlobalRanks(data, ctx) {
      const { uid } = requireAuth(ctx);
      const category = assertString(data?.category || 'all_time', 'category', 2, 32);
      if (!VALID_BOARDS.has(category)) {
        throw new HttpsError('invalid-argument', 'Unknown leaderboard category.');
      }
      const page = assertInt(data?.page ?? 0, 'page', 0, 1000);
      const pageSize = assertInt(data?.pageSize ?? 25, 'pageSize', 1, 100);

      let raw = [];
      if (category === 'friends') {
        const friendsList = await db.listCollection(`friends/${uid}/list`);
        const friendUids = new Set([uid, ...friendsList.map((f) => f.uid)]);
        const allEntries = await db.listCollection('leaderboards/all_time/entries');
        raw = allEntries.filter((e) => friendUids.has(e.uid));
      } else if (category === 'event') {
        const activeEventId = data?.eventId || 'current';
        raw = await db.listCollection(`leaderboards/event_${activeEventId}/entries`);
      } else {
        raw = await db.listCollection(`leaderboards/${category}/entries`);
      }

      const sorted = sortEntries(raw);
      const offset = page * pageSize;
      const sliced = sorted.slice(offset, offset + pageSize).map((item, idx) => ({
        ...item,
        rank: offset + idx + 1
      }));

      return {
        category,
        page,
        pageSize,
        totalEntries: sorted.length,
        entries: sliced
      };
    },

    async retrievePlayerRank(data, ctx) {
      const { uid } = requireAuth(ctx);
      const category = assertString(data?.category || 'all_time', 'category', 2, 32);
      if (!VALID_BOARDS.has(category)) {
        throw new HttpsError('invalid-argument', 'Unknown leaderboard category.');
      }
      const boardKey = category === 'friends' ? 'all_time' : category;
      const raw = await db.listCollection(`leaderboards/${boardKey}/entries`);
      const sorted = sortEntries(raw);
      const idx = sorted.findIndex((e) => e.uid === uid);
      if (idx === -1) {
        return { category, rank: null, value: 0, totalEntries: sorted.length };
      }
      return {
        category,
        rank: idx + 1,
        value: sorted[idx].value,
        totalEntries: sorted.length
      };
    },

    async resetPeriodicLeaderboard(data, ctx, requireAdminFn) {
      await requireAdminFn(ctx, ['super_admin', 'admin']);
      const category = assertString(data?.category, 'category', 2, 32);
      if (!['weekly', 'monthly'].includes(category)) {
        throw new HttpsError('invalid-argument', 'Only weekly or monthly leaderboards can be reset.');
      }
      const archiveId = `${category}_${db.nowMs()}`;
      const existing = await db.listCollection(`leaderboards/${category}/entries`);
      const sorted = sortEntries(existing).slice(0, 100);
      await db.set(`leaderboardArchives/${archiveId}`, {
        category,
        archivedAt: db.nowMs(),
        topEntries: sorted
      });
      for (const e of existing) {
        await db.delete(`leaderboards/${category}/entries/${e.uid}`);
      }
      await db.set(`leaderboardMetadata/${category}`, {
        lastResetAt: db.nowMs(),
        lastArchiveId: archiveId
      });
      return { reset: true, archiveId, archivedCount: existing.length };
    }
  };
}
