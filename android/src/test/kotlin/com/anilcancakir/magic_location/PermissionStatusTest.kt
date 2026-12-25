package com.anilcancakir.magic_location

import org.junit.Assert.assertEquals
import org.junit.Test

class PermissionStatusTest {
    private fun status(
        fineGranted: Boolean = false,
        coarseGranted: Boolean = false,
        rationale: Boolean? = false,
        rationaleSeen: Boolean = false,
    ): String = PermissionStatus.of(fineGranted, coarseGranted, rationale, rationaleSeen)

    @Test
    fun `the fine permission is precise, with the coarse one or without`() {
        assertEquals("precise", status(fineGranted = true, coarseGranted = true))
        assertEquals("precise", status(fineGranted = true))
    }

    @Test
    fun `the coarse permission alone is approximate`() {
        assertEquals("approximate", status(coarseGranted = true))
    }

    @Test
    fun `granted wins over anything seen before`() {
        assertEquals("approximate", status(coarseGranted = true, rationaleSeen = true))
        assertEquals("precise", status(fineGranted = true, rationaleSeen = true))
    }

    @Test
    fun `nobody asked yet is askable`() {
        assertEquals("askable", status())
    }

    @Test
    fun `a first refusal is askable`() {
        assertEquals("askable", status(rationale = true))
        assertEquals("askable", status(rationale = true, rationaleSeen = true))
    }

    @Test
    fun `no rationale after one was due is the last refusal`() {
        assertEquals("refusedForGood", status(rationaleSeen = true))
    }

    @Test
    fun `a rationale nobody can read is no last refusal`() {
        assertEquals("askable", status(rationale = null, rationaleSeen = true))
    }
}
