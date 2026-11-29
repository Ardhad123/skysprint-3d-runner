# System Architecture — SkySprint 3D

## 1. High-Level Topology

```
+-----------------------------------+       HTTPS / Callable Functions / REST
|  Android Client (Godot 4.x 9:16)  | -----------------------------------------+
|  - 3D Runner & Procedural Track   |                                          |
|  - 22 Screens + Bottom Nav        |       Firestore Read-Only / Listeners    v
|  - Offline Session Queue          | <--------------------------------+  +-----------------------------+
|  - AdMob & Play Billing Bridge    |                                  |  |   Firebase Platform         |
+-----------------------------------+                                  +--|   - Auth (Google Sign-In)   |
                                                                       |  |   - Cloud Firestore         |
+-----------------------------------+       Callable Functions + Auth  |  |   - Cloud Functions (Node)  |
|  Admin Dashboard (Responsive Web) | ----------------------------------->|   - Remote Config / Storage |
|  - 17 LiveOps & Config Modules    |       Role-Verified Reads        |  |   - FCM & App Check         |
|  - RBAC (5 Roles) & Audit Logs    | <--------------------------------+  +-----------------------------+
+-----------------------------------+
```

## 2. Trust & Authority Boundaries

1. **Client-Untrusted Economy**: The Godot client never writes directly to `wallets/{uid}`, `inventories/{uid}`, `upgrades/{uid}`, or `leaderboards/*`. All currency credits/debits, item purchases, upgrade tiers, skin equips, utility consumption, and reward claims execute inside atomic Firestore transactions in Cloud Functions.
2. **Gameplay Result Validation**:
   - Client requests a signed/server-tracked `sessionId` via `startGameplaySession` (or queues an offline session marked `pending_validation` locally, never showing unconfirmed rewards as finalized).
   - Client records run telemetry (`durationMs`, `distance`, `coinsCollected`, `powerupsUsed`, `laneChanges`, `jumps`, `slides`, `levelSeed`, `levelNumber`).
   - `submitGameplayResult` verifies session ownership, minimum plausible duration, max coin density per meter, max score rate given active multipliers, duplicate submission prevention (`idempotencyKey`), and per-user rate limits.
3. **LiveOps Without APK Updates**:
   - Events, missions, shop rotations, supported skin definitions (palette/material/attachment variants supported by `SkinApplier.gd`), difficulty bands, and feature flags are published via Admin Dashboard -> Cloud Functions (`publishEvent`, `publishShopRotation`, `publishGameConfig`) -> versioned Firestore documents + Remote Config.
   - Clients never download or execute remote code; remote updates strictly parameterize supported client templates and asset references.
4. **Online-Only Competitive Surfaces**:
   - Global Leaderboards, Friends, Purchases, Events, and Currency Transactions explicitly require active online authentication and show loading/offline/error states when disconnected. Local scores never populate global rankings.

## 3. Environment Separation

- **Staging** (`APP_ENV=staging`): Uses Firebase Emulator Suite / staging project ID, AdMob test IDs, relaxed rate limits for QA, and `debug.keystore`.
- **Production** (`APP_ENV=production`): Uses production Firebase project with App Check enforced, Play Integrity / Android Publisher API verification, production AdMob IDs from CI secrets, and release upload keystore.
