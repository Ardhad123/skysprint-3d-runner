# Testing Report

## Automated Checks Executed in Workspace

Command executed:
```bash
bash scripts/run_all_tests.sh
```

### 1. Firebase Cloud Functions & Security Logic (`node --test firebase/functions/test/backend.test.mjs`)
- **Result**: 5 / 5 passed (0 failed, 0 skipped).
- **Verified**:
  - Profile initialization, case-insensitive unique username enforcement, data export, and permanent account deletion.
  - Gameplay plausibility anti-cheat rejection (implausible speed/coins/score) and duplicate session rejection.
  - Atomic wallet ledger transactions, idempotency replay protection, unowned skin equip rejection, and coin-based upgrade tiers.
  - Online leaderboards tie-breaking (`achievedAt` ascending), pagination, and player rank lookup.
  - LiveOps event publication, automatic expiry, admin RBAC privilege escalation rejection, Google Play purchase verification, duplicate token rejection, and refund revocation.
- **Scope Limitation**: Executed against the in-memory transactional Firestore simulator (`createMemoryFirestore`), not live Firebase Emulator Suite or production Cloud Firestore.

### 2. Admin Dashboard RBAC & Secret Hygiene (`node --test admin_dashboard/test/dashboard.test.mjs`)
- **Result**: 2 / 2 passed (0 failed, 0 skipped).
- **Verified**: All 17 modules registered, 5 RBAC role permission checks, zero service-account keys or private keys in client dashboard files.

### 3. Godot 4.x Static Integrity & Fairness (`python3 scripts/validate_godot_project.py`)
- **Result**: PASSED.
- **Verified**: `project.godot` autoload targets, main scene, all `res://` script/scene/icon paths, all 22 screens, all 10 `CharacterRigBuilder` animations, and `TrackSection._spawn_fair_row` passability invariant.

## Tests Pending External Tooling / Hardware
- Godot 4.x runtime playtest & FPS profiling (30/60 FPS) on physical Android devices (blocked: Godot 4.x engine binary not installed in container).
- Android Debug APK & Signed Release AAB export & install verification (blocked: Godot export templates & Android SDK/Gradle unavailable).
- Live Firebase Emulator / Production Firestore Rules & Play Billing / AdMob device tests (blocked: offline container & missing credentials).
