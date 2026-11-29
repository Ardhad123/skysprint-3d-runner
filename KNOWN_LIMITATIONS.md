# Known Limitations & Environment Blockers

1. **No Godot 4.x Engine Binary or Android Export Templates**:
   - This Debian 13 (`aarch64`) container does not have `godot` / `godot4` or Android export templates installed. Consequently, `.apk` and `.aab` artifacts have not been compiled or executed at runtime in this environment.
2. **Offline Container / No Network Access**:
   - Outbound DNS/HTTPS requests time out in this sandbox, preventing `npm install` of `firebase-admin` / `firebase-functions`, downloading Godot binaries, or deploying to Firebase.
3. **Missing Credentials & Native SDKs**:
   - No Firebase project ID/API keys, Google OAuth Web Client ID, Google Play Developer API service account, AdMob production unit IDs, or release signing keystore exist in the workspace.
   - `godot_project/android/plugins/SkySprintPlatformPlugin.kt` defines the native Kotlin plugin boundary (`SkySprintFirebase` / `SkySprintAdMob` / `SkySprintBilling`), which must be compiled into an `.aar` using Android Gradle + Godot's `godot-lib.aar` when building the Android APK/AAB.
4. **In-Memory Backend Test Simulation**:
   - Cloud Functions tests execute real handler code against an in-memory transactional Firestore simulator (`backend.test.mjs`) rather than live Cloud Firestore.
