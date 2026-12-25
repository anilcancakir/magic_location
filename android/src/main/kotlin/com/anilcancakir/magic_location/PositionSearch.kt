package com.anilcancakir.magic_location

import android.location.LocationManager

/**
 * One search, which asks [providers] in turn until one gives a position within
 * the precise radius, and otherwise answers the most accurate one it was given.
 *
 * It answers exactly once, through [answer] or [fail], whatever the platform
 * and [finish] do in which order: a second answer on a channel is a crash.
 */
internal class PositionSearch(
    providers: List<String>,
    private val ask: (provider: String, found: (Position?) -> Unit) -> Unit,
    private val answer: (Position?) -> Unit,
    private val fail: (RuntimeException) -> Unit,
) {
    private val waiting = ArrayDeque(providers)

    private var best: Position? = null

    private var isAnswered = false

    fun start() = askNext()

    /** Ends the search with the best position so far, or null. */
    fun finish() = answerOnce { answer(best) }

    private fun askNext() {
        val provider = waiting.removeFirstOrNull() ?: return finish()

        try {
            ask(provider, ::found)
        } catch (error: RuntimeException) {
            // A later provider that fails leaves the position of an earlier one
            // to answer with.
            if (best == null) answerOnce { fail(error) } else finish()
        }
    }

    private fun found(position: Position?) {
        if (isAnswered) return

        best = listOfNotNull(best, position).minByOrNull { it.accuracy }
        if (best?.isPrecise == true) finish() else askNext()
    }

    private fun answerOnce(reply: () -> Unit) {
        if (isAnswered) return

        isAnswered = true
        reply()
    }

    companion object {
        /**
         * Whom to ask, of the [enabled] providers with the best first. One is
         * enough, except [untilPrecise]: the first may answer from a cache or
         * from cell towers, and then GPS is asked too.
         */
        fun providers(
            enabled: List<String>,
            untilPrecise: Boolean,
        ): List<String> {
            val first = enabled.take(1)
            if (!untilPrecise) return first

            return (first + enabled.filter { it == LocationManager.GPS_PROVIDER }).distinct()
        }
    }
}
