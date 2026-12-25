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
import androidx.core.location.LocationCompat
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

    /** The last search, which a `cancel` ends when it is still under way. */
    private var search: PositionSearch? = null

    /** Stops what [search] asked the platform last. */
    private var signal = CancellationSignal()

    /** Null where the device has no location service at all. */
    fun isOn(): Boolean? =
        if (context.packageManager.hasSystemFeature(PackageManager.FEATURE_LOCATION)) {
            LocationManagerCompat.isLocationEnabled(manager)
        } else {
            null
        }

    /** The position the device already knows that serves the read, or null. */
    fun lastFix(precise: Boolean): Map<String, Any>? =
        KnownPosition
            .of(providers().mapNotNull { positionOf(manager.getLastKnownLocation(it)) }, precise)
            ?.let(::describe)

    /**
     * Searches for one position. Answers null where none is found. [precise]
     * asks the provider for its best accuracy, which Android 12 and later take,
     * and with the precise permission goes on to GPS past a coarser answer.
     */
    fun fix(
        result: MethodChannel.Result,
        precise: Boolean,
    ) {
        cancel()

        val started =
            PositionSearch(
                providers = PositionSearch.providers(providers(), untilPrecise = precise && hasPrecise()),
                ask = { provider, found -> ask(provider, precise, found) },
                answer = { result.success(it?.let(::describe)) },
                fail = { result.error("error", it.message, null) },
            )
        search = started
        started.start()
    }

    /**
     * Stops the search and answers it with the position it holds, or null: a
     * cancelled signal calls nobody back. Does nothing once it has answered.
     */
    fun cancel() {
        search?.finish()
        search = null
        signal.cancel()
    }

    private fun ask(
        provider: String,
        precise: Boolean,
        found: (Position?) -> Unit,
    ) {
        signal = CancellationSignal()
        val executor = ContextCompat.getMainExecutor(context)

        if (precise && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val request = LocationRequest.Builder(0).setQuality(LocationRequest.QUALITY_HIGH_ACCURACY).build()
            manager.getCurrentLocation(provider, request, signal, executor) { found(positionOf(it)) }
        } else {
            LocationManagerCompat.getCurrentLocation(manager, provider, signal, executor) { found(positionOf(it)) }
        }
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

    /** Null without a position, and for one that does not say how accurate it is. */
    private fun positionOf(location: Location?): Position? =
        location?.takeIf { it.hasAccuracy() }?.let {
            Position(
                latitude = it.latitude,
                longitude = it.longitude,
                accuracy = it.accuracy.toDouble(),
                takenAtNanos = it.elapsedRealtimeNanos,
                isMocked = LocationCompat.isMock(it),
            )
        }

    private fun describe(position: Position): Map<String, Any> =
        mapOf(
            "latitude" to position.latitude,
            "longitude" to position.longitude,
            "accuracy" to position.accuracy,
            // A mock provider may stamp a position ahead of the clock.
            "age" to
                ((SystemClock.elapsedRealtimeNanos() - position.takenAtNanos) / NANOS_PER_MILLI).coerceAtLeast(0),
            "mocked" to position.isMocked,
        )

    private companion object {
        const val NANOS_PER_MILLI = 1_000_000L
    }
}
