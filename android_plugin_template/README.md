# Native Android Plugin Build Instructions (Optional for AdMob/Billing/Google Sign-In)

1. Download `godot-lib.4.3.stable.template_release.aar` from Godot 4.3 releases into `android_plugin_template/libs/`.
2. Copy `SkySprintPlatformPlugin.kt` to `android_plugin_template/src/main/java/com/antigravity/skysprint3d/SkySprintPlatformPlugin.kt`.
3. Run `./gradlew assembleRelease` to produce `build/outputs/aar/SkySprintPlatformBridge-release.aar`.
4. Copy the `.aar` and `SkySprintPlatformBridge.gdap` into `godot_project/android/plugins/` and enable the plugin in `godot_project/export_presets.cfg` when doing a Gradle Android build (`gradle_build/use_gradle_build=true`).
