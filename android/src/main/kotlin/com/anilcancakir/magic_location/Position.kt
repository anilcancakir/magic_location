package com.anilcancakir.magic_location

/** A position the device gave, in degrees and meters. */
internal data class Position(
    val latitude: Double,
    val longitude: Double,
    val accuracy: Double,
    /** On the clock that counts from the start of the device. */
    val takenAtNanos: Long,
    /** Whether the device says that an app made it up. */
    val isMocked: Boolean = false,
) {
    /** Whether it is good enough to answer a precise read, as Dart has it. */
    val isPrecise: Boolean
        get() = accuracy <= PRECISE_METERS

    private companion object {
        const val PRECISE_METERS = 100.0
    }
}
