package com.exptech.dpip.liveupdate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * The method-call boundary: what `live_update_notifier.dart` sends, read the
 * way the platform codec delivers it — a Dart int as Integer when it fits and
 * Long when it does not, which every ARGB colour with full alpha does not.
 */
class LiveUpdateSpecTest {
    @Test
    fun readsEverythingDartSends() {
        val spec = LiveUpdateSpec.fromArguments(arguments())

        assertNotNull(spec)
        spec!!
        assertEquals("trem:1785069391", spec.key)
        assertEquals(3, spec.serial)
        assertEquals("緊急地震速報 #3", spec.title)
        assertEquals("TREM · 精度可用", spec.subText)
        assertEquals(4, spec.lines.size)
        assertEquals(0xFFFF0000.toInt(), spec.accent)
        assertEquals(0xFFFF9600.toInt(), spec.maxMarkerColor)
        assertEquals(
            LiveUpdateSpec.Tile("5", "弱", 0xFFFF9600.toInt(), 0xFF000000.toInt(), true),
            spec.tile,
        )
        assertEquals(1_785_069_399_000L, spec.countdownUntil)
        assertEquals("抵達", spec.arrivedText)
        assertNull(spec.chipText)
        assertEquals(1_785_069_640_000L, spec.expiresAt)
        assertEquals("地震速報即時動態", spec.channelName)
    }

    @Test
    fun acceptsSmallNumbersAsInteger() {
        val spec = LiveUpdateSpec.fromArguments(arguments() + ("serial" to Integer.valueOf(7)))
        assertEquals(7, spec?.serial)
    }

    @Test
    fun aFixedChipNeedsNoCountdown() {
        val spec = LiveUpdateSpec.fromArguments(
            arguments() - "countdownUntil" - "arrivedText" + ("chipText" to "取消"),
        )
        assertEquals("取消", spec?.chipText)
    }

    @Test
    fun refusesWhatCannotBeDrawn() {
        for (missing in listOf("key", "serial", "title", "subText", "lines", "accent", "tile", "expiresAt", "channelName")) {
            assertNull(missing, LiveUpdateSpec.fromArguments(arguments() - missing))
        }
        // A countdown with no word for its end, and no chip either.
        assertNull(LiveUpdateSpec.fromArguments(arguments() - "arrivedText"))
        assertNull(LiveUpdateSpec.fromArguments(arguments() + ("lines" to listOf("a", 1))))
        assertNull(LiveUpdateSpec.fromArguments(arguments() + ("lines" to emptyList<String>())))
        assertNull(LiveUpdateSpec.fromArguments("not a map"))
        assertNull(LiveUpdateSpec.fromArguments(null))
    }

    @Test
    fun anUnringedTileNeedsNoSuffix() {
        val spec = LiveUpdateSpec.fromArguments(
            arguments() + ("tile" to mapOf("digit" to "—", "background" to 0xFF48484AL, "foreground" to 0xFFFFFFFFL)),
        )
        assertEquals(
            LiveUpdateSpec.Tile("—", "", 0xFF48484A.toInt(), 0xFFFFFFFF.toInt(), false),
            spec?.tile,
        )
    }

    companion object {
        fun arguments(): Map<String, Any?> = mapOf(
            "key" to "trem:1785069391",
            "serial" to 3,
            "title" to "緊急地震速報 #3",
            "subText" to "TREM · 精度可用",
            "lines" to listOf(
                "臺東縣近海 · M6.2 · 20 km · 01:48:25",
                "所在地・即時 5弱 · ■ 最大預估 5弱",
                "因檢測到較大的加速度，故預估震度 5弱。",
                "最終結果應以氣象署發布之內容為準",
            ),
            "accent" to 0xFFFF0000L,
            "maxMarkerColor" to 0xFFFF9600L,
            "tile" to mapOf(
                "digit" to "5",
                "suffix" to "弱",
                "background" to 0xFFFF9600L,
                "foreground" to 0xFF000000L,
                "ringed" to true,
            ),
            "countdownUntil" to 1_785_069_399_000L,
            "arrivedText" to "抵達",
            "expiresAt" to 1_785_069_640_000L,
            "channelName" to "地震速報即時動態",
            "channelDescription" to "在狀態列持續顯示最新一報與震波抵達倒數，不會發出聲音。",
        )
    }
}
