package com.anilcancakir.magic_location

/** Where the permission stands without asking anyone, named as Dart reads it. */
internal object PermissionStatus {
    const val PRECISE = "precise"
    const val APPROXIMATE = "approximate"
    const val ASKABLE = "askable"
    const val REFUSED_FOR_GOOD = "refusedForGood"

    /**
     * [rationale] is null when there is no activity to read it with. Then
     * nothing tells a last refusal from a first one, and asking is harmless.
     */
    fun of(
        fineGranted: Boolean,
        coarseGranted: Boolean,
        rationale: Boolean?,
        rationaleSeen: Boolean,
    ): String =
        when {
            fineGranted -> PRECISE
            coarseGranted -> APPROXIMATE
            rationale != null && PermissionAnswer.isForGood(rationale, rationaleSeen) -> REFUSED_FOR_GOOD
            else -> ASKABLE
        }
}
