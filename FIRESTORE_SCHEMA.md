# Firestore Database Schema

All collections avoid unbounded arrays and enforce server-authoritative writes.

- `users/{uid}` — Profile (`uid`, `username`, `usernameLower`, `avatar`, `playerLevel`, `xp`, `completedLevels`, `highestScore`, `stats`, `achievements`, `registrationTimestamp`, `seasonProgress`, `showcaseSlots`, `banned`).
- `usernames/{usernameLower}` — Uniqueness index `{ uid }` updated atomically during `changeUsername`.
- `wallets/{uid}` — Balances `{ coins, gems, eventTokens, eventTokenExpiryIso, updatedAt }`.
- `wallets/{uid}/transactions/{transactionId}` — Immutable ledger `{ transactionId, uid, currency, signedAmount, transactionType, referenceId, serverTimestamp, status, idempotencyKey }`.
- `wallets/{uid}/idempotency/{idempotencyKey}` — Replay-protection markers.
- `inventories/{uid}` — `{ ownedSkins[], equippedSkin, utilities: { shield, coin_magnet, score_booster, revive_token, double_coins, temporary_boost }, entitlements: { noAds } }`.
- `upgrades/{uid}` — `{ coin_magnet, shield_duration, score_multiplier, powerup_duration }` (tier ints 0–6).
- `sessions/{sessionId}` — Server-issued run tokens `{ sessionId, uid, levelNumber, gameMode, levelSeed, startedAt, submitted }`.
- `friends/{uid}/list/{friendUid}` & `friends/{uid}/requests/{fromUid}` — Social graph & requests.
- `blocks/{uid}_{targetUid}`, `playerReports/{reportId}`, `supportTickets/{ticketId}` — Safety & support.
- `leaderboards/{category}/entries/{uid}` — `{ uid, username, value, achievedAt, updatedAt }` for `all_time`, `weekly`, `monthly`, `highest_score`, `most_levels`, `highest_xp`, `event_{eventId}`.
- `leaderboardMetadata/{category}` & `leaderboardArchives/{archiveId}` — Reset metadata and top-100 seasonal snapshots.
- `events/{eventId}` & `events/{eventId}/participants/{uid}` — LiveOps events and per-player milestone claims.
- `missions/{missionId}`, `achievements/{achievementId}`, `shopCatalog/{productId}`, `shopRotations/{rotationId}`, `skinsCatalog/{skinId}`, `announcements/{announcementId}`, `gameConfig/{active|v_N}`.
- `iapReceipts/{purchaseToken}` — Google Play purchase verification & revocation records.
- `adminUsers/{uid}` & `adminAuditLogs/{logId}` — RBAC roles and immutable audit trail.
- `cheatAuditLogs/{logId}` — Plausibility-check rejection records.
