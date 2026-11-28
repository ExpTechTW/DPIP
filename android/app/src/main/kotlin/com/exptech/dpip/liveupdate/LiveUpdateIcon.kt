package com.exptech.dpip.liveupdate

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import androidx.core.graphics.createBitmap

/**
 * The local intensity block, drawn for the notification's large icon.
 *
 * A promoted notification may not be colourised and may not carry a custom
 * layout, so this bitmap is the only place the intensity colour can appear.
 * The block is a rounded square in the level's colour with the level on it.
 * When NSSPE observed the device's own township it gets a white ring, kept
 * apart from the block by a transparent gap — which shows whatever the
 * notification's background is, light or dark, and so reads as a ring of
 * background colour on both. It is drawn steady; a notification cannot flash.
 */
object LiveUpdateIcon {
    /** The ring's stroke, as a fraction of the icon's side. */
    const val RING = 0.06f

    /** The gap between ring and block, as a fraction of the icon's side. */
    const val GAP = 0.05f

    /** The block's corner radius, as a fraction of the block's side (12 of 48 in the design). */
    private const val CORNER = 0.25f

    fun draw(tile: LiveUpdateSpec.Tile, size: Int): Bitmap {
        val bitmap = createBitmap(size, size)
        val canvas = Canvas(bitmap)
        val side = size.toFloat()
        val ring = side * RING
        val gap = side * GAP
        val inset = if (tile.ringed) ring + gap else 0f
        val block = RectF(inset, inset, side - inset, side - inset)
        val corner = block.width() * CORNER

        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = tile.background
        }
        canvas.drawRoundRect(block, corner, corner, fill)

        if (tile.ringed) {
            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = ring
                color = Color.WHITE
            }
            val half = ring / 2
            val outer = RectF(half, half, side - half, side - half)
            val outerCorner = corner + gap + half
            canvas.drawRoundRect(outer, outerCorner, outerCorner, stroke)
        }

        val digit = textPaint(tile.foreground, block.height() * 0.56f)
        val suffix = textPaint(tile.foreground, block.height() * 0.24f)
        val digitWidth = digit.measureText(tile.digit)
        val suffixWidth = if (tile.suffix.isEmpty()) 0f else suffix.measureText(tile.suffix)
        val left = block.centerX() - (digitWidth + suffixWidth) / 2
        // Centre the digit's line box on the block; the suffix shares its baseline.
        val baseline = block.centerY() - (digit.descent() + digit.ascent()) / 2
        canvas.drawText(tile.digit, left, baseline, digit)
        if (tile.suffix.isNotEmpty()) {
            canvas.drawText(tile.suffix, left + digitWidth, baseline, suffix)
        }
        return bitmap
    }

    private fun textPaint(color: Int, size: Float) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        this.color = color
        textSize = size
        typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
    }
}
