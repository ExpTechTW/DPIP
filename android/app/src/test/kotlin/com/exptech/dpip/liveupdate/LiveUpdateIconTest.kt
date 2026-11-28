package com.exptech.dpip.liveupdate

import android.graphics.Color
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/**
 * The large icon, read back pixel by pixel: the block in its level's colour,
 * and — only when NSSPE observed the device's township — a white ring with a
 * transparent gap between it and the block.
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [36])
class LiveUpdateIconTest {
    private val size = 200
    private val orange = 0xFFFF9600.toInt()

    private fun tile(ringed: Boolean) =
        LiveUpdateSpec.Tile("5", "弱", orange, Color.BLACK, ringed)

    @Test
    fun aPlainBlockFillsTheIcon() {
        val bitmap = LiveUpdateIcon.draw(tile(ringed = false), size)

        assertEquals(size, bitmap.width)
        assertEquals(size, bitmap.height)
        // The middle of the left edge is block, not corner, and clear of the text.
        assertEquals(orange, bitmap.getPixel(2, size / 2))
    }

    @Test
    fun aRingedBlockHasAWhiteRingAndATransparentGap() {
        val bitmap = LiveUpdateIcon.draw(tile(ringed = true), size)
        val ring = (size * LiveUpdateIcon.RING).toInt()
        val gap = (size * LiveUpdateIcon.GAP).toInt()

        assertEquals(Color.WHITE, bitmap.getPixel(ring / 2, size / 2))
        assertEquals(Color.TRANSPARENT, bitmap.getPixel(ring + gap / 2, size / 2))
        assertEquals(orange, bitmap.getPixel(ring + gap + 2, size / 2))
    }
}
