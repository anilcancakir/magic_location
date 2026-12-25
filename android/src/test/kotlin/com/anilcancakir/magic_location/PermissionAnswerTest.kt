package com.anilcancakir.magic_location

import org.junit.Assert.assertEquals
import org.junit.Test

class PermissionAnswerTest {
    @Test
    fun `granted wins over anything seen before`() {
        assertEquals("granted", PermissionAnswer.of(granted = true, rationale = false, rationaleSeen = true))
    }

    @Test
    fun `a first refusal can be asked again`() {
        assertEquals("refused", PermissionAnswer.of(granted = false, rationale = true, rationaleSeen = true))
    }

    @Test
    fun `no rationale after one was due is the last refusal`() {
        assertEquals("refusedForGood", PermissionAnswer.of(granted = false, rationale = false, rationaleSeen = true))
    }

    @Test
    fun `a dialogue closed without an answer is not for good`() {
        assertEquals("refused", PermissionAnswer.of(granted = false, rationale = false, rationaleSeen = false))
    }
}
