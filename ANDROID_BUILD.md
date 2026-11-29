# Android Build & Export Instructions

## Prerequisites (External to This Offline Container)
1. **Godot Engine 4.3+ stable** (standard editor/headless CLI) + **Godot Android Export Templates** matching the exact Godot version.
2. **Android SDK** (API 34 platform + Build Tools 34.x), **OpenJDK 17 or 21**, and **Gradle** (managed via Godot Android Build Template).
3. Android signing keystores:
   - Debug keystore (`debug.keystore`) for debug APKs.
   - Production upload keystore (stored in CI secrets, never committed) for Play Store AAB.
4. Compiled native Android plugin `.aar` from `godot_project/android/plugins/SkySprintPlatformPlugin.kt` linking Firebase Auth, Play Services Auth, Google Mobile Ads, and Play Billing v7.

## Export Commands (On Machine With Godot 4.x + Android SDK Installed)

1. Install Android Build Template inside Godot (`Project -> Install Android Build Template`).
2. Export Debug APK:
   ```bash
   godot4 --headless --path godot_project --export-debug "Android" export/skysprint3d-debug.apk
   ```
3. Export Signed Release AAB (with `ANDROID_KEYSTORE_*` env vars configured):
   ```bash
   godot4 --headless --path godot_project --export-release "Android Release AAB" export/skysprint3d-release.aab
   ```

## Current Workspace Blocker
This ARM64 Linux container has `openjdk 21`, `aapt2`, `zipalign`, `apksigner`, `android.jar`, and `r8.jar`, but lacks the **Godot 4.x binary**, **Godot Android export templates**, **Gradle**, and **network access**; therefore compiled `.apk`/`.aab` binaries cannot be exported inside this container.
