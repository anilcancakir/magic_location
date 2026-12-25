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
 * The location permission: answers `authorize`, `status` and `openSettings`.
 *
 * It asks for `ACCESS_COARSE_LOCATION` alone, so the system offers no precise
 * location, unless the read is a precise one and the app declares
 * `ACCESS_FINE_LOCATION` itself. Never anything in the background.
 *
 * "Granted" means the approximate location at least: a person who turns the
 * precise one down still has an answer.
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

    fun authorize(
        result: MethodChannel.Result,
        precise: Boolean,
    ) {
        val undeclared =
            listOfNotNull(
                Manifest.permission.ACCESS_COARSE_LOCATION,
                Manifest.permission.ACCESS_FINE_LOCATION.takeIf { precise },
            ).firstOrNull { !isDeclared(it) }
        if (undeclared != null) {
            result.error(
                "permission_not_declared",
                "Add <uses-permission android:name=\"$undeclared\"/> to the app's AndroidManifest.xml. " +
                    "If it is there, an android:maxSdkVersion below this Android version drops it, " +
                    "which another package's manifest can add: put tools:remove=\"android:maxSdkVersion\" on it.",
                null,
            )
            return
        }

        val coarseGranted = isGranted(Manifest.permission.ACCESS_COARSE_LOCATION)
        val wanted =
            PermissionRequest.of(
                precise = precise,
                coarseGranted = coarseGranted,
                fineGranted = isGranted(Manifest.permission.ACCESS_FINE_LOCATION),
                upgradeAsked = isUpgradeAsked(),
            )
        if (wanted.isEmpty()) {
            forgetRationale()
            result.success(PermissionAnswer.GRANTED)
            return
        }

        val activity = binding?.activity
        if (activity == null) {
            // Without one the upgrade cannot be offered, but the approximate
            // location is there to read.
            if (coarseGranted) {
                result.success(PermissionAnswer.GRANTED)
            } else {
                result.error("no_activity", "The permission dialogue needs an activity.", null)
            }
            return
        }

        noteRationale(activity)
        waiting.add(result)
        if (waiting.size > 1) return

        ActivityCompat.requestPermissions(activity, wanted.toTypedArray(), REQUEST_CODE)
    }

    /**
     * Where the permission stands, without asking.
     *
     * It never stamps the rationale: a grant in the settings that the system
     * resets later would then read as a last refusal. A grant it sees clears an
     * old stamp for the same reason.
     */
    fun status(): String {
        val fineGranted = isGranted(Manifest.permission.ACCESS_FINE_LOCATION)
        val coarseGranted = isGranted(Manifest.permission.ACCESS_COARSE_LOCATION)
        if (fineGranted || coarseGranted) forgetRationale()

        return PermissionStatus.of(
            fineGranted = fineGranted,
            coarseGranted = coarseGranted,
            rationale = binding?.activity?.let(::isRationaleDue),
            rationaleSeen = isRationaleSeen(),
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

        val granted = isGranted(Manifest.permission.ACCESS_COARSE_LOCATION)
        // An empty result is an interrupted request: nobody answered it. With
        // the approximate location granted before, it is still an answer.
        if (grantResults.isEmpty() && !granted) {
            settle { it.error("interrupted", "The permission request was interrupted.", null) }
            return true
        }

        // The person was offered the precise location and chose what to share,
        // so a later precise read does not offer it again. A refusal of both is
        // not that choice: they may grant the approximate one later.
        if (grantResults.isNotEmpty() && granted && Manifest.permission.ACCESS_FINE_LOCATION in permissions) {
            noteUpgradeAsked()
        }

        val activity = binding?.activity
        val rationale = activity != null && noteRationale(activity)
        val answer =
            PermissionAnswer.of(
                granted = granted,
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

    private fun isGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    private fun isDeclared(permission: String): Boolean =
        context.packageManager
            .getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
            .requestedPermissions
            ?.contains(permission) == true

    /** Whether the rationale is due now, remembered for later when it is. */
    private fun noteRationale(activity: Activity): Boolean {
        val rationale = isRationaleDue(activity)
        // Kept as the time of this installation: a backup restores the
        // preferences to a new device or a reinstalled app, where nobody was
        // asked.
        if (rationale) preferences.edit().putLong(RATIONALE_IN_INSTALLATION, installedAt()).apply()

        return rationale
    }

    private fun isRationaleDue(activity: Activity): Boolean =
        ActivityCompat.shouldShowRequestPermissionRationale(
            activity,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        )

    private fun isRationaleSeen(): Boolean =
        preferences.getLong(RATIONALE_IN_INSTALLATION, 0) == installedAt()

    /** A permission that was granted and then reset by the system starts over. */
    private fun forgetRationale() {
        if (preferences.contains(RATIONALE_IN_INSTALLATION)) {
            preferences.edit().remove(RATIONALE_IN_INSTALLATION).apply()
        }
    }

    private fun isUpgradeAsked(): Boolean = preferences.getLong(UPGRADE_IN_INSTALLATION, 0) == installedAt()

    /** Stamped like the rationale, so that a restored backup starts over. */
    private fun noteUpgradeAsked() {
        preferences.edit().putLong(UPGRADE_IN_INSTALLATION, installedAt()).apply()
    }

    private fun installedAt(): Long =
        context.packageManager.getPackageInfo(context.packageName, 0).firstInstallTime

    private companion object {
        /** Any number other plugins are unlikely to use, within 16 bits. */
        const val REQUEST_CODE = 0x6D6C

        const val RATIONALE_IN_INSTALLATION = "rationale_in_installation"

        const val UPGRADE_IN_INSTALLATION = "upgrade_in_installation"
    }
}
