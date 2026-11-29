# SkySprint 3D — Endless Runner Platform

An Android-first (Portrait 9:16) stylized 3D endless-runner game built in **Godot 4.x (GDScript)** backed by a server-authoritative **Firebase** platform (Authentication, Cloud Firestore, Cloud Functions, Storage, Remote Config, FCM, App Check), **Google AdMob** + **Google Play Billing** monetization, and a standalone responsive **Web Admin Dashboard** for LiveOps.

## Repository Structure

- `godot_project/` — Complete Godot 4.x 3D endless runner source code, procedural 3D character rig & animations, deterministic fair track generator, 22 UI screens, and Android plugin boundaries.
- `firebase/` — Firestore Security Rules, composite indexes, Storage rules, Remote Config template, initial catalog seeds, and Cloud Functions backend with Node.js unit/integration tests.
- `admin_dashboard/` — Responsive web admin SPA covering all 17 LiveOps, moderation, economy, config, and audit modules with role-based access control.
- `scripts/` — Static validation and automated test runner scripts.
- `docs/` — Legal & privacy policy templates.

## Quick Verification (Works Offline in This Workspace)

Run the automated backend, dashboard, and Godot project validation suites:

```bash
bash scripts/run_all_tests.sh
```

## Important Environment Note

See [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) and [ANDROID_BUILD.md](ANDROID_BUILD.md) for current host environment blockers (Godot 4.x engine binary, Android export templates, full Android SDK/Gradle, and live Firebase/Play credentials are not pre-installed in this offline ARM64 container). All integration boundaries, security rules, backend business logic, and full Godot 4.x sources are implemented and tested against deterministic local simulators.
