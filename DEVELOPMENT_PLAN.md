# Development Plan

| Phase | Scope | Key Deliverables |
|---|---|---|
| Phase 0 | Workspace Audit & Docs | Environment audit, `ARCHITECTURE.md`, `TASK_TRACKER.md`, `.env.example`, `.gitignore` |
| Phase 1 | Playable 3D Foundation | Godot 4.x portrait project, 3D character + running/jump/slide animations, 3-lane swipe controls, camera, coins, obstacles, Level 1, Win/Fail/Retry |
| Phase 2 | Gameplay Expansion | 9 reusable procedural track sections, deterministic seed + fairness validator, object pooling, difficulty bands (1..1001+), 4 game modes, pause, power-ups, synthesized SFX/music |
| Phase 3 | Firebase Integration | Auth/Google Sign-In boundary, Firestore Rules, indexes, Storage rules, Cloud Functions profile/sync |
| Phase 4 | 22 Application Pages | All 22 functional screens, bottom navigation, modals, transitions, loading/offline/error states |
| Phase 5 | Economy & Shop | 3 currencies, atomic ledger, idempotency, Shop categories, 4 Upgrades, 5 Skin rarities, 6 Utilities |
| Phase 6 | Global Leaderboards & Social | Online-only leaderboards (8 categories), pagination, rank lookup, tie-breaking, Friends, block/report |
| Phase 7 | LiveOps & Admin Dashboard | 17-module responsive Admin SPA, 5 RBAC roles, audit logs, event/shop/config publishing |
| Phase 8 | Monetization | AdMob (App Open, Interstitial w/ frequency cap, Rewarded), Play Billing verification, No Ads entitlement |
| Phase 9 | Security & Optimization | Security rules tests, anti-cheat tests, LOD/pooling/FPS settings, privacy export & account deletion |
| Phase 10 | Release Readiness | Production templates, Android build guide, testing report, release checklist, known limitations |
