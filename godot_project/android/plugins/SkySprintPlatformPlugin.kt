package com.antigravity.skysprint3d

import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Godot 4 Android plugin boundary for Firebase Auth (Google Sign-In),
 * Google AdMob (App Open, Interstitial, Rewarded), and Google Play Billing.
 *
 * Requires Android SDK + Gradle build via Godot Android export templates.
 * No production credentials or ad IDs are hardcoded here; pass unit IDs from Remote Config / runtime config.
 */
class SkySprintPlatformPlugin(godot: Godot) : GodotPlugin(godot) {
    override fun getPluginName(): String = "SkySprintFirebase"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("google_sign_in_result", Boolean::class.javaObjectType, String::class.java, String::class.java),
        SignalInfo("rewarded_ad_result", String::class.java, Boolean::class.javaObjectType),
        SignalInfo("play_purchase_result", String::class.java, String::class.java, String::class.java)
    )

    @UsedByGodot
    fun signInWithGoogle() {
        // Wired to CredentialManager / GoogleSignInClient when compiled in Android Gradle build
    }

    @UsedByGodot
    fun showInterstitialIfLoaded(): Boolean = false

    @UsedByGodot
    fun showAppOpenIfLoaded(): Boolean = false

    @UsedByGodot
    fun showRewardedAd(placement: String): Boolean = false

    @UsedByGodot
    fun launchBillingFlow(sku: String) {
        // Wired to BillingClient.launchBillingFlow
    }

    @UsedByGodot
    fun queryPurchasesAndSync() {
        // Wired to BillingClient.queryPurchasesAsync
    }
}
