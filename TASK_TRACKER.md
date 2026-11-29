# Task Tracker

| ID | Task | Priority | Dependencies | Status | Files | Test Evidence | Blockers |
|---|---|---|---|---|---|---|---|
| P0-1 | Workspace & toolchain audit | P0 | None | DONE | `README.md`, `KNOWN_LIMITATIONS.md` | Audited workspace, Java 21, Node 20, Python 3.13, Android build-tools | Godot 4.x, export templates, Gradle, network missing |
| P0-2 | Architecture, dev plan & env template | P0 | P0-1 | DONE | `ARCHITECTURE.md`, `DEVELOPMENT_PLAN.md`, `.env.example`, `.gitignore` | Reviewed schema & security boundaries | None |
| P1-1 | Godot 4.x portrait project & playable Level 1 | P0 | P0-2 | DONE (Source) | `godot_project/project.godot`, `PlayerController.gd`, `FollowCamera.gd`, `LevelSession.gd`, `CharacterRigBuilder.gd` | `scripts/validate_godot_project.py` PASSED | Cannot export/run APK without Godot 4.x binary |
| P2-1 | Procedural track generator, fairness & power-ups | P0 | P1-1 | DONE (Source) | `TrackGenerator.gd`, `TrackSection.gd`, `Obstacle.gd`, `Collectible.gd`, `AudioManager.gd` | `scripts/validate_godot_project.py` PASSED | Runtime device FPS profiling pending |
| P3-1 | Firebase rules, schema & Cloud Functions core | P0 | P0-2 | DONE (Source + Tests) | `firebase/firestore.rules`, `firestore.indexes.json`, `storage.rules`, `firebase/functions/*` | `backend.test.mjs` 5/5 PASSED (in-memory simulator) | Live Firebase deployment requires network + credentials |
| P4-1 | 22 Application Pages & Bottom Nav | P1 | P1-1 | DONE (Source) | `godot_project/scripts/ui/*.gd`, `AppRoot.tscn`, `Gameplay.tscn` | `scripts/validate_godot_project.py` PASSED | Runtime UI click-through pending Godot 4.x |
| P5-1 | 3-Currency Economy, Shop, Upgrades, Skins, Utilities | P0 | P3-1 | DONE (Source + Tests) | `firebase/functions/src/economy.js`, `rewards.js`, `EconomyClient.gd` | `backend.test.mjs` PASSED | None |
| P6-1 | Online Leaderboards & Friends | P1 | P3-1 | DONE (Source + Tests) | `firebase/functions/src/leaderboards.js`, `social.js`, `LeaderboardsScreen.gd`, `FriendsScreen.gd` | `backend.test.mjs` PASSED | None |
| P7-1 | Responsive 17-Module Admin Dashboard | P1 | P3-1 | DONE (Source + Tests) | `admin_dashboard/index.html`, `app.js`, `rbac.js`, `styles.css` | `dashboard.test.mjs` 2/2 PASSED | Live Firebase Hosting deploy requires network |
| P8-1 | AdMob & Google Play Billing boundaries | P1 | P5-1 | DONE (Boundary + Tests) | `monetization.js`, `MonetizationClient.gd`, `SkySprintPlatformPlugin.kt` | `backend.test.mjs` PASSED (mock verifier) | Real `.aar` build & Play/AdMob IDs |
| P9-1 | Privacy, Account Deletion, Security & Optimization | P0 | P3-1..P8-1 | DONE (Source + Tests) | `docs/privacy_and_terms.md`, `authProfile.js`, `AccountSettingsScreen.gd`, `PrivacySupportScreen.gd` | `backend.test.mjs` PASSED | Device profiling pending |
| P10-1 | Release Checklist, Android Build Guide & Testing Report | P1 | All | DONE | `ANDROID_BUILD.md`, `TESTING.md`, `RELEASE_CHECKLIST.md`, `KNOWN_LIMITATIONS.md` | `scripts/run_all_tests.sh` PASSED | Signed AAB requires external build host |
