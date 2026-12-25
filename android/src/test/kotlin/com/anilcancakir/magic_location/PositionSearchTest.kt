package com.anilcancakir.magic_location

import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class PositionSearchTest {
    private val coarse = at(accuracy = 900.0)
    private val coarser = at(accuracy = 2000.0)
    private val precise = at(accuracy = 100.0)

    /** The callback of each provider that was asked, in order. */
    private val asked = linkedMapOf<String, (Position?) -> Unit>()

    /** Everything the search answered: a position, null or an error. */
    private val answers = mutableListOf<Any?>()

    /** The providers that throw when they are asked. */
    private val broken = mutableMapOf<String, RuntimeException>()

    private fun at(accuracy: Double) = Position(41.0, 29.0, accuracy, takenAtNanos = 0)

    private fun search(vararg providers: String): PositionSearch =
        PositionSearch(
            providers = providers.toList(),
            ask = { provider, found ->
                asked[provider] = found
                broken[provider]?.let { throw it }
            },
            answer = { answers.add(it) },
            fail = { answers.add(it) },
        ).also { it.start() }

    private fun give(
        provider: String,
        position: Position?,
    ) = asked.getValue(provider)(position)

    @Test
    fun `an answer within the radius ends the search`() {
        search("fused", "gps")
        give("fused", precise)

        assertEquals(listOf(precise), answers)
        assertEquals(setOf("fused"), asked.keys)
    }

    @Test
    fun `a coarse answer waits for GPS`() {
        search("fused", "gps")
        give("fused", coarse)
        assertEquals(emptyList<Any?>(), answers)

        give("gps", precise)
        assertEquals(listOf(precise), answers)
    }

    @Test
    fun `a coarse answer is the answer without GPS`() {
        search("fused")
        give("fused", coarse)

        assertEquals(listOf(coarse), answers)
    }

    @Test
    fun `GPS that finds nothing leaves the coarse answer`() {
        search("fused", "gps")
        give("fused", coarse)
        give("gps", null)

        assertEquals(listOf(coarse), answers)
    }

    @Test
    fun `GPS that is coarser still leaves the better answer`() {
        search("fused", "gps")
        give("fused", coarse)
        give("gps", coarser)

        assertEquals(listOf(coarse), answers)
    }

    @Test
    fun `no answer goes on to GPS`() {
        search("fused", "gps")
        give("fused", null)
        give("gps", precise)

        assertEquals(listOf(precise), answers)
    }

    @Test
    fun `no provider and no position are null`() {
        search()
        search("fused")
        give("fused", null)

        assertEquals(listOf(null, null), answers)
    }

    @Test
    fun `a cancel answers the coarse position it holds, once`() {
        val search = search("fused", "gps")
        give("fused", coarse)
        search.finish()
        search.finish()
        give("gps", precise)

        assertEquals(listOf(coarse), answers)
    }

    @Test
    fun `a cancel without a position answers null and asks nobody else`() {
        search("fused", "gps").finish()
        give("fused", coarse)

        assertEquals(listOf(null), answers)
        assertEquals(setOf("fused"), asked.keys)
    }

    @Test
    fun `a provider that throws is answered once`() {
        val error = SecurityException("no")
        broken["fused"] = error
        val search = search("fused", "gps")
        search.finish()

        assertEquals(1, answers.size)
        assertSame(error, answers.single())
    }

    @Test
    fun `GPS that throws leaves the coarse answer`() {
        broken["gps"] = SecurityException("no")
        val search = search("fused", "gps")
        give("fused", coarse)
        search.finish()

        assertEquals(listOf(coarse), answers)
    }

    @Test
    fun `GPS that throws with nothing held is an error, once`() {
        val error = SecurityException("no")
        broken["gps"] = error
        val search = search("fused", "gps")
        give("fused", null)
        search.finish()

        assertEquals(listOf<Any?>(error), answers)
    }

    @Test
    fun `only a search for a precise position asks GPS second`() {
        val enabled = listOf("fused", "network", "gps")

        assertEquals(listOf("fused", "gps"), PositionSearch.providers(enabled, untilPrecise = true))
        assertEquals(listOf("fused"), PositionSearch.providers(enabled, untilPrecise = false))
    }

    @Test
    fun `GPS is asked once, and only when it is on`() {
        assertEquals(listOf("gps"), PositionSearch.providers(listOf("gps"), untilPrecise = true))
        assertEquals(listOf("network"), PositionSearch.providers(listOf("network"), untilPrecise = true))
        assertEquals(emptyList<String>(), PositionSearch.providers(emptyList(), untilPrecise = true))
    }
}
