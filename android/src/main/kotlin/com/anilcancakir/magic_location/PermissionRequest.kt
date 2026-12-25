package com.anilcancakir.magic_location

import android.Manifest

/** Which permissions a read still has to ask the person for. */
internal object PermissionRequest {
    /**
     * Empty when there is nothing to ask. A precise read asks for both
     * together, which Android 12 and later require. With the approximate one
     * already granted that is the upgrade, offered only while [upgradeAsked]
     * is false.
     */
    fun of(
        precise: Boolean,
        coarseGranted: Boolean,
        fineGranted: Boolean,
        upgradeAsked: Boolean,
    ): List<String> {
        val both = listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)

        return when {
            !precise && coarseGranted -> emptyList()
            !precise -> listOf(Manifest.permission.ACCESS_COARSE_LOCATION)
            fineGranted -> emptyList()
            coarseGranted && upgradeAsked -> emptyList()
            else -> both
        }
    }
}
