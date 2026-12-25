package com.anilcancakir.magic_location

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.location.LocationRequest
import android.os.Build
import android.os.CancellationSignal
import android.os.SystemClock
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import io.flutter.plugin.common.MethodChannel

/**
 * One position through the platform's own `LocationManager`: answers `isOn`,
 * `lastFix`, `fix` and `cancel`. No Google Play services.
 *
 * Call it only once the permission is granted.
 */
internal class CurrentLocation(
    private val context: Context,
) {
    private val manager by lazy {
        context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    }

    /** The one search under way. */
    private var search: Search? = null

    /** Null where the device has no location service at all. */
    fun isOn(): Boolean? =
        if (context.packageManager.hasSystemFeature(PackageManager.FEATURE_LOCATION)) {
            LocationManagerCompat.isLocationEnabled(manager)
        } else {
            null
        }

    /** The youngest position the device already knows, or null. */
    fun lastFix(): Map<String, Any>? =
        providers()
            .mapNotNull { manager.getLastKnownLocation(it) }
            .filter { it.hasAccuracy() }
            .maxByOrNull { it.elapsedRealtimeNanos }
            ?.let(::describe)

    /**
     * Searches for one position. Answers null where none is found. [precise]
     * asks the provider for its best accuracy, which Android 12 and later take.
     */
    fun fix(
        result: MethodChannel.Result,
        precise: Boolean,
    ) {
        cancel()

        val provider = providers().firstOrNull()
        if (provider == null) {
            result.success(null)
            return
        }

        val started = Search(result, CancellationSignal())
        search = started
        val executor = ContextCompat.getMainExecutor(context)
        val found = { location: Location? ->
            // A search that was cancelled has answered already.
            if (search === started) {
                search = null
                result.success(location?.takeIf { it.hasAccuracy() }?.let(::describe))
            }
        }

        if (precise && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val request = LocationRequest.Builder(0).setQuality(LocationRequest.QUALITY_HIGH_ACCURACY).build()
            manager.getCurrentLocation(provider, request, started.signal, executor) { found(it) }
        } else {
            LocationManagerCompat.getCurrentLocation(manager, provider, started.signal, executor) { found(it) }
        }
    }

    /**
     * Stops the search and answers it with null: a cancelled signal calls
     * nobody back.
     */
    fun cancel() {
        val running = search ?: return
        search = null
        running.signal.cancel()
        running.result.success(null)
    }

    /** The enabled providers the granted permission may read, best first. */
    private fun providers(): List<String> {
        val wanted = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) wanted.add(LocationManager.FUSED_PROVIDER)
        wanted.add(LocationManager.NETWORK_PROVIDER)
        // GPS takes the approximate permission from Android 12 on; before it,
        // only the precise one, which the app may hold for its own reasons.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S || hasPrecise()) {
            wanted.add(LocationManager.GPS_PROVIDER)
        }

        return wanted.filter { manager.isProviderEnabled(it) }
    }

    private fun hasPrecise(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun describe(location: Location): Map<String, Any> =
        mapOf(
            "latitude" to location.latitude,
            "longitude" to location.longitude,
            "accuracy" to location.accuracy.toDouble(),
            "age" to (SystemClock.elapsedRealtimeNanos() - location.elapsedRealtimeNanos) / NANOS_PER_MILLI,
        )

    private class Search(
        val result: MethodChannel.Result,
        val signal: CancellationSignal,
    )

    private companion object {
        const val NANOS_PER_MILLI = 1_000_000L
    }
}
