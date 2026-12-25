package com.anilcancakir.magic_location

import org.junit.Assert.assertEquals
import org.junit.Test

class PermissionRequestTest {
    private val coarse = "android.permission.ACCESS_COARSE_LOCATION"
    private val both = listOf("android.permission.ACCESS_FINE_LOCATION", coarse)

    private fun request(
        precise: Boolean,
        coarseGranted: Boolean = false,
        fineGranted: Boolean = false,
        upgradeAsked: Boolean = false,
    ): List<String> = PermissionRequest.of(precise, coarseGranted, fineGranted, upgradeAsked)

    @Test
    fun `an approximate read asks for the approximate permission alone`() {
        assertEquals(listOf(coarse), request(precise = false))
    }

    @Test
    fun `an approximate read asks nothing once granted`() {
        assertEquals(emptyList<String>(), request(precise = false, coarseGranted = true))
    }

    @Test
    fun `a precise read asks for both together`() {
        assertEquals(both, request(precise = true))
    }

    @Test
    fun `a precise read asks nothing once precise is granted`() {
        assertEquals(emptyList<String>(), request(precise = true, coarseGranted = true, fineGranted = true))
    }

    @Test
    fun `an approximate grant is offered the upgrade`() {
        assertEquals(both, request(precise = true, coarseGranted = true))
    }

    @Test
    fun `the upgrade is not offered again`() {
        assertEquals(emptyList<String>(), request(precise = true, coarseGranted = true, upgradeAsked = true))
    }

    @Test
    fun `a permission taken back is asked for again`() {
        assertEquals(both, request(precise = true, upgradeAsked = true))
    }
}
