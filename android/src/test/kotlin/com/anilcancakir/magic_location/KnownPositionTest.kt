package com.anilcancakir.magic_location

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class KnownPositionTest {
    private val oldPrecise = Position(41.0, 29.0, accuracy = 20.0, takenAtNanos = 1)
    private val precise = Position(41.0, 29.0, accuracy = 100.0, takenAtNanos = 2)
    private val youngCoarse = Position(41.0, 29.0, accuracy = 101.0, takenAtNanos = 3)

    @Test
    fun `an approximate read takes the youngest`() {
        assertEquals(youngCoarse, KnownPosition.of(listOf(precise, youngCoarse, oldPrecise), precise = false))
    }

    @Test
    fun `a precise read takes the youngest within the radius`() {
        assertEquals(precise, KnownPosition.of(listOf(oldPrecise, youngCoarse, precise), precise = true))
    }

    @Test
    fun `a precise read takes no coarse one`() {
        assertNull(KnownPosition.of(listOf(youngCoarse), precise = true))
    }

    @Test
    fun `nothing known is null`() {
        assertNull(KnownPosition.of(emptyList(), precise = false))
    }
}
