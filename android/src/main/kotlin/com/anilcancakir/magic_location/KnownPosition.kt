package com.anilcancakir.magic_location

/** Which of the positions the device already knows serves a read. */
internal object KnownPosition {
    /**
     * The youngest one. For a [precise] read the youngest that is good enough:
     * a younger coarse one must not hide it.
     */
    fun of(
        positions: List<Position>,
        precise: Boolean,
    ): Position? =
        positions
            .filter { !precise || it.isPrecise }
            .maxByOrNull { it.takenAtNanos }
}
