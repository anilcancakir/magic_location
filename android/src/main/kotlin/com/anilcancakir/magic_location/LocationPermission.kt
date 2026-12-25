package com.anilcancakir.magic_location

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * The approximate location permission: answers `authorize` and `openSettings`.
 *
 * It asks for `ACCESS_COARSE_LOCATION` alone, so the system offers no precise
 * location and nothing in the background.
 */
internal class LocationPermission(
    private val context: Context,
) : PluginRegistry.RequestPermissionsResultListener {
    private var binding: ActivityPluginBinding? = null

    /** Who waits for the dialogue on screen. They share the one answer. */
    private val waiting = mutableListOf<MethodChannel.Result>()

    private val preferences by lazy {
        context.getSharedPreferences("magic_location", Context.MODE_PRIVATE)
    }

    fun authorize(result: MethodChannel.Result) {
        if (!isDeclared()) {
            result.error(
                "permission_not_declared",
                "Add <uses-permission android:name=\"${Manifest.permission.ACCESS_COARSE_LOCATION}\"/> to the " +
                    "app's AndroidManifest.xml.",
                null,
            )
            return
        }

        if (isGranted()) {
            forgetRationale()
            result.success(PermissionAnswer.GRANTED)
            return
        }

        val activity = binding?.activity
        if (activity == null) {
            result.error("no_activity", "The permission dialogue needs an activity.", null)
            return
        }

        noteRationale(activity)
        waiting.add(result)
        if (waiting.size > 1) return

        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION),
            REQUEST_CODE,
        )
    }

    /** Opens the app's page in the settings, and answers whether it did. */
    fun openSettings(): Boolean {
        val activity = binding?.activity ?: return false
        val page =
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", context.packageName, null),
            )

        return try {
            activity.startActivity(page)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    fun attach(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    /**
     * Lets an activity go that a configuration change recreates. The dialogue
     * stays up and the new activity gets its result, so whoever waits still does.
     */
    fun detachForConfigChange() {
        binding?.removeRequestPermissionsResultListener(this)
        binding = null
    }

    /** Lets the activity go for good. No result can arrive any more. */
    fun detach() {
        detachForConfigChange()
        settle { it.error("interrupted", "The activity went away before an answer.", null) }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE) return false

        // An empty result is an interrupted request: nobody answered it.
        if (grantResults.isEmpty()) {
            settle { it.error("interrupted", "The permission request was interrupted.", null) }
            return true
        }

        val activity = binding?.activity
        val rationale = activity != null && noteRationale(activity)
        val answer =
            PermissionAnswer.of(
                granted = isGranted(),
                rationale = rationale,
                rationaleSeen = isRationaleSeen(),
            )
        if (answer == PermissionAnswer.GRANTED) forgetRationale()

        settle { it.success(answer) }

        return true
    }

    /** Answers everyone who waits, once. */
    private fun settle(answer: (MethodChannel.Result) -> Unit) {
        val answered = waiting.toList()
        waiting.clear()
        answered.forEach(answer)
    }

    private fun isGranted(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun isDeclared(): Boolean =
        context.packageManager
            .getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
            .requestedPermissions
            ?.contains(Manifest.permission.ACCESS_COARSE_LOCATION) == true

    /** Whether the rationale is due now, remembered for later when it is. */
    private fun noteRationale(activity: Activity): Boolean {
        val rationale =
            ActivityCompat.shouldShowRequestPermissionRationale(
                activity,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            )
        // Kept as the time of this installation: a backup restores the
        // preferences to a new device or a reinstalled app, where nobody was
        // asked.
        if (rationale) preferences.edit().putLong(RATIONALE_IN_INSTALLATION, installedAt()).apply()

        return rationale
    }

    private fun isRationaleSeen(): Boolean =
        preferences.getLong(RATIONALE_IN_INSTALLATION, 0) == installedAt()

    /** A permission that was granted and then reset by the system starts over. */
    private fun forgetRationale() {
        if (preferences.contains(RATIONALE_IN_INSTALLATION)) {
            preferences.edit().remove(RATIONALE_IN_INSTALLATION).apply()
        }
    }

    private fun installedAt(): Long =
        context.packageManager.getPackageInfo(context.packageName, 0).firstInstallTime

    private companion object {
        /** Any number other plugins are unlikely to use, within 16 bits. */
        const val REQUEST_CODE = 0x6D6C

        const val RATIONALE_IN_INSTALLATION = "rationale_in_installation"
    }
}
