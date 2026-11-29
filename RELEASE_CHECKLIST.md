# Release Checklist

- [ ] Install Godot 4.3+ and matching Android export templates on build host.
- [ ] Compile `SkySprintPlatformPlugin.kt` into `godot_project/android/plugins/SkySprintPlatformBridge.aar`.
- [ ] Provision separate `staging` and `production` Firebase projects (`FIREBASE_SETUP.md`).
- [ ] Configure `firebase/functions` Google Play Developer API service account secret in Cloud Secret Manager (never in repo).
- [ ] Deploy Firestore Rules, Storage Rules, Indexes, Cloud Functions, and Admin Dashboard Hosting.
- [ ] Seed `initial_catalog.json` and assign initial `super_admin` in `adminUsers/{uid}`.
- [ ] Configure production AdMob App ID & Unit IDs and verify frequency caps + No Ads entitlement.
- [ ] Configure Google Play Billing products (`no_ads_permanent`, `gems_100`, `gems_500`, `gems_1200`) and RTDN webhook.
- [ ] Generate/configure upload keystore in CI secrets (never commit `.jks`/`.keystore`).
- [ ] Export and test signed `skysprint3d-release.aab` on physical Android devices (low-end 30 FPS & high-end 60 FPS).
- [ ] Complete Play Store Data Safety & account deletion URL declaration matching `AccountSettingsScreen.gd`.
