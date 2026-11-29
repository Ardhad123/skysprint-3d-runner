# Firebase Setup Guide

## 1. Staging & Production Projects

Create two separate Firebase projects:
- `skysprint3d-staging` (for QA, Emulator testing, and development)
- `skysprint3d-prod` (for Google Play production release)

Enable the following Firebase services in both projects:
1. **Firebase Authentication**: Enable **Google** sign-in provider and configure Android SHA-1 / SHA-256 fingerprints + Web Client ID.
2. **Cloud Firestore**: Native mode.
3. **Firebase Cloud Functions (Node.js 20, Blaze plan)**.
4. **Firebase Storage**.
5. **Firebase Remote Config**.
6. **Firebase Cloud Messaging (FCM)**.
7. **Firebase App Check**: Play Integrity provider on Android, reCAPTCHA Enterprise on Web Admin Dashboard.

## 2. Deployment Commands

```bash
cd firebase/functions && npm install
cd ..
firebase use staging
firebase deploy --only firestore:rules,firestore:indexes,storage:rules,functions,hosting
```

## 3. Initial Catalog Seeding

Seed `shopCatalog`, `skinsCatalog`, `missions`, and `achievements` from `firebase/config/initial_catalog.json` via Admin SDK script or Admin Dashboard, and add the initial `super_admin` document at `adminUsers/{your_admin_uid}` with `{ "uid": "...", "role": "super_admin", "active": true }`.

## 4. Client Runtime Configuration

Copy `godot_project/config/firebase_runtime.example.json` to `godot_project/config/firebase_runtime.json` (or provide via CI build step) with your non-secret client Firebase config and `functionsBaseUrl`. Never commit service-account JSONs or OAuth client secrets.
