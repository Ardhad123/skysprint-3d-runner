import { HttpsError, assertString, makeId, requireAuth } from './validators.js';

export function createLiveOpsHandlers(db, requireAdminFn, writeAuditFn) {
  return {
    async getLiveContent(_data, ctx) {
      const uid = ctx?.auth?.uid || null;
      const now = db.nowMs();

      const [eventsRaw, missionsRaw, achievementsRaw, shopRaw, skinsRaw, announcementsRaw, cfgSnap] = await Promise.all([
        db.listCollection('events'),
        db.listCollection('missions'),
        db.listCollection('achievements'),
        db.listCollection('shopCatalog'),
        db.listCollection('skinsCatalog'),
        db.listCollection('announcements'),
        db.get('gameConfig/active')
      ]);

      // Enforce automatic event expiry without requiring manual admin intervention
      const activeEvents = eventsRaw.filter((ev) => {
        if (ev.publicationState !== 'published') return false;
        const startOk = !ev.startTimestamp || now >= Date.parse(ev.startTimestamp);
        const endOk = !ev.endTimestamp || now <= Date.parse(ev.endTimestamp);
        return startOk && endOk;
      });

      const activeAnnouncements = announcementsRaw.filter((a) => a.active === true);
      const availableShop = shopRaw.filter((s) => s.available === true && (!s.expiresAt || now <= Date.parse(s.expiresAt)));

      let userProfile = null;
      if (uid) {
        const uSnap = await db.get(`users/${uid}`);
        userProfile = uSnap.data || null;
      }

      const missions = missionsRaw.map((m) => {
        let progress = 0;
        if (userProfile) {
          if (m.metric === 'coinsCollected') progress = userProfile.stats?.totalCoinsCollected || 0;
          else if (m.metric === 'levelsCompleted') progress = userProfile.completedLevels || 0;
          else if (m.metric === 'scoreTotal') progress = userProfile.highestScore || 0;
        }
        return { ...m, progress };
      });

      const achievements = achievementsRaw.map((a) => {
        const currentVal = userProfile
          ? (a.metric === 'completedLevels' ? Number(userProfile.completedLevels || 0) : Number(userProfile.stats?.[a.metric] || 0))
          : 0;
        const unlocked = currentVal >= Number(a.target || 1);
        const claimed = Boolean(userProfile?.achievements?.[a.achievementId]?.claimed);
        return { ...a, unlocked, claimed };
      });

      return {
        remoteConfig: cfgSnap.exists ? cfgSnap.data : null,
        events: activeEvents,
        missions,
        achievements,
        shopCatalog: availableShop,
        skins: skinsRaw.length > 0 ? skinsRaw : undefined,
        announcements: activeAnnouncements
      };
    },

    async joinEvent(data, ctx) {
      const { uid } = requireAuth(ctx);
      const eventId = assertString(data?.eventId, 'eventId', 1, 64);
      const evSnap = await db.get(`events/${eventId}`);
      if (!evSnap.exists || evSnap.data.publicationState !== 'published') {
        throw new HttpsError('failed-precondition', 'Event is not published.');
      }
      const now = db.nowMs();
      if (evSnap.data.endTimestamp && now > Date.parse(evSnap.data.endTimestamp)) {
        throw new HttpsError('failed-precondition', 'Event has expired.');
      }
      const partPath = `events/${eventId}/participants/${uid}`;
      const existing = await db.get(partPath);
      if (!existing.exists) {
        await db.set(partPath, { uid, eventId, score: 0, joinedAt: now, claimedMilestones: {} });
      }
      return { joined: true, eventId };
    },

    async submitEventScore(data, ctx) {
      const { uid } = requireAuth(ctx);
      const eventId = assertString(data?.eventId, 'eventId', 1, 64);
      const score = Number(data?.score || 0);
      if (!Number.isFinite(score) || score < 0 || score > 50000000) {
        throw new HttpsError('invalid-argument', 'Invalid event score.');
      }
      const partPath = `events/${eventId}/participants/${uid}`;
      const partSnap = await db.get(partPath);
      if (!partSnap.exists) throw new HttpsError('failed-precondition', 'Join event first.');

      const best = Math.max(Number(partSnap.data.score || 0), Math.trunc(score));
      await db.set(partPath, { ...partSnap.data, score: best, updatedAt: db.nowMs() });
      const userSnap = await db.get(`users/${uid}`);
      await db.set(`leaderboards/event_${eventId}/entries/${uid}`, {
        uid,
        username: userSnap.data?.username || uid,
        value: best,
        achievedAt: db.nowMs()
      });
      return { eventId, bestScore: best };
    },

    async publishEvent(data, ctx) {
      const admin = await requireAdminFn(ctx, ['super_admin', 'admin', 'event_manager']);
      const eventId = assertString(data?.eventId || makeId('ev'), 'eventId', 2, 64);
      const name = assertString(data?.name, 'name', 3, 100);
      const description = assertString(data?.description || '', 'description', 0, 500);
      const publicationState = data?.publicationState || 'published';
      if (!['draft', 'scheduled', 'published', 'paused', 'expired', 'archived'].includes(publicationState)) {
        throw new HttpsError('invalid-argument', 'Invalid publicationState.');
      }
      const payload = {
        eventId,
        name,
        description,
        bannerUrl: String(data?.bannerUrl || ''),
        type: String(data?.type || 'Seasonal'),
        startTimestamp: String(data?.startTimestamp || new Date(db.nowMs()).toISOString()),
        endTimestamp: String(data?.endTimestamp || new Date(db.nowMs() + 7 * 86400000).toISOString()),
        timezonePolicy: String(data?.timezonePolicy || 'UTC'),
        eligibility: data?.eligibility || { minLevel: 1 },
        missions: Array.isArray(data?.missions) ? data.missions : [],
        rewards: Array.isArray(data?.rewards) ? data.rewards : [],
        rankingRules: data?.rankingRules || { mode: 'highest_score' },
        publicationState,
        schemaVersion: Number(data?.schemaVersion || 1),
        updatedAt: db.nowMs(),
        updatedBy: admin.uid
      };
      await db.set(`events/${eventId}`, payload);
      await writeAuditFn(admin.uid, 'publishEvent', `events/${eventId}`, { publicationState });
      return { event: payload };
    },

    async publishShopRotation(data, ctx) {
      const admin = await requireAdminFn(ctx, ['super_admin', 'admin', 'content_manager']);
      const items = Array.isArray(data?.items) ? data.items : [];
      if (items.length === 0) throw new HttpsError('invalid-argument', 'Shop rotation must include items.');
      for (const item of items) {
        const pid = assertString(item.id, 'item.id', 1, 64);
        await db.set(`shopCatalog/${pid}`, { ...item, available: item.available !== false, updatedAt: db.nowMs() });
      }
      const rotId = makeId('rot');
      await db.set(`shopRotations/${rotId}`, { rotationId: rotId, itemIds: items.map((i) => i.id), publishedAt: db.nowMs(), publishedBy: admin.uid });
      await writeAuditFn(admin.uid, 'publishShopRotation', `shopRotations/${rotId}`, { count: items.length });
      return { rotationId: rotId, count: items.length };
    },

    async publishGameConfig(data, ctx) {
      const admin = await requireAdminFn(ctx, ['super_admin', 'admin']);
      const curSnap = await db.get('gameConfig/active');
      const nextVersion = (curSnap.exists ? Number(curSnap.data.configVersion || 1) : 0) + 1;
      const cfg = {
        ...(curSnap.exists ? curSnap.data : {}),
        ...data,
        configVersion: nextVersion,
        updatedAt: db.nowMs(),
        updatedBy: admin.uid
      };
      await db.set('gameConfig/active', cfg);
      await db.set(`gameConfig/v_${nextVersion}`, cfg);
      await writeAuditFn(admin.uid, 'publishGameConfig', 'gameConfig/active', { configVersion: nextVersion });
      return { config: cfg };
    },

    async sendAnnouncement(data, ctx) {
      const admin = await requireAdminFn(ctx, ['super_admin', 'admin', 'event_manager', 'content_manager']);
      const title = assertString(data?.title, 'title', 2, 120);
      const body = assertString(data?.body, 'body', 2, 1000);
      const announcementId = makeId('ann');
      const doc = {
        announcementId,
        title,
        body,
        active: data?.active !== false,
        createdAt: new Date(db.nowMs()).toISOString(),
        createdBy: admin.uid
      };
      await db.set(`announcements/${announcementId}`, doc);
      await writeAuditFn(admin.uid, 'sendAnnouncement', `announcements/${announcementId}`, { title });
      return { announcement: doc };
    }
  };
}
