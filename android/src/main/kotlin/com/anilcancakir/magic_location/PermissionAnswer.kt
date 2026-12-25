package com.anilcancakir.magic_location

/**
 * What a permission request came to, named as Dart reads it.
 *
 * Android has no "refused for good". The rationale is due after a first refusal
 * and no longer after the last one, but it is also not due when nobody was
 * asked, or when the dialogue was closed without an answer. So a refusal is
 * for good only when the rationale was due once on this installation
 * ([rationaleSeen]) and is not any more.
 */
internal object PermissionAnswer {
    const val GRANTED = "granted"
    const val REFUSED = "refused"
    const val REFUSED_FOR_GOOD = "refusedForGood"

    fun of(
        granted: Boolean,
        rationale: Boolean,
        rationaleSeen: Boolean,
    ): String =
        when {
            granted -> GRANTED
            isForGood(rationale, rationaleSeen) -> REFUSED_FOR_GOOD
            else -> REFUSED
        }

    /** Whether a permission that is not granted was refused for the last time. */
    fun isForGood(
        rationale: Boolean,
        rationaleSeen: Boolean,
    ): Boolean = rationaleSeen && !rationale
}
