package com.exptech.dpip.liveupdate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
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
        assertEquals(1_795_918_651L, spec.ts)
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
        assertEquals(1_785_069_591_000L, spec.timeoutAt)
        assertFalse(spec.ended)
        assertEquals("地震速報即時動態", spec.channelName)
    }

    @Test
    fun readsTheAndroid17Layout() {
        val metrics = LiveUpdateSpec.fromArguments(arguments())?.metrics

        assertEquals(
            LiveUpdateSpec.Metrics(
                subText = "TREM · 精度可用 · 臺東縣近海 M6.2",
                items = listOf(
                    LiveUpdateSpec.Metric("所在地・即時", "5弱", null, null),
                    LiveUpdateSpec.Metric("抵達", null, 1_785_069_399_000L, "抵達"),
                    LiveUpdateSpec.Metric("最大預估", "5弱", null, null),
                ),
                critical = 1,
            ),
            metrics,
        )
    }

    @Test
    fun aMalformedAndroid17LayoutCostsOnlyThatLayout() {
        val broken = listOf(
            metricsArguments() - "subText",
            metricsArguments() + ("critical" to 3),
            metricsArguments() + ("items" to emptyList<Any>()),
            metricsArguments() + ("items" to listOf(mapOf("label" to "抵達"))),
            metricsArguments() + ("items" to listOf(mapOf("text" to "5弱"))),
            "not a map",
        )
        for (metrics in broken) {
            val spec = LiveUpdateSpec.fromArguments(arguments() + ("metrics" to metrics))
            assertNotNull(spec)
            assertNull(metrics.toString(), spec!!.metrics)
        }
        assertNull(LiveUpdateSpec.fromArguments(arguments() - "metrics")!!.metrics)
    }

    @Test
    fun readsTsAsIntegerOrLong() {
        // Unix seconds fit an Integer until 2038, and arrive as Long after.
        val now = LiveUpdateSpec.fromArguments(arguments() + ("ts" to Integer.valueOf(1_795_918_651)))
        assertEquals(1_795_918_651L, now?.ts)
        val later = LiveUpdateSpec.fromArguments(arguments() + ("ts" to 2_200_000_000L))
        assertEquals(2_200_000_000L, later?.ts)
    }

    @Test
    fun readsAnEnd() {
        val spec = LiveUpdateSpec.fromArguments(arguments() + ("ended" to true) + ("timeoutAt" to null))!!
        assertTrue(spec.ended)
        assertNull(spec.timeoutAt)
    }

    @Test
    fun noTimeoutIsNoTimeout() {
        assertNull(LiveUpdateSpec.fromArguments(arguments() - "timeoutAt")!!.timeoutAt)
        assertNull(LiveUpdateSpec.fromArguments(arguments() + ("timeoutAt" to null))!!.timeoutAt)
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
        for (missing in listOf("key", "ts", "title", "subText", "lines", "accent", "tile", "expiresAt", "channelName")) {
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
            "ts" to 1_795_918_651,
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
            "timeoutAt" to 1_785_069_591_000L,
            "channelName" to "地震速報即時動態",
            "channelDescription" to "在狀態列持續顯示最新一報與震波抵達倒數，不會發出聲音。",
            "metrics" to metricsArguments(),
        )

        fun metricsArguments(): Map<String, Any?> = mapOf(
            "subText" to "TREM · 精度可用 · 臺東縣近海 M6.2",
            "critical" to 1,
            "items" to listOf(
                mapOf("label" to "所在地・即時", "text" to "5弱"),
                mapOf(
                    "label" to "抵達",
                    "countdownUntil" to 1_785_069_399_000L,
                    "arrivedText" to "抵達",
                ),
                mapOf("label" to "最大預估", "text" to "5弱"),
            ),
        )
    }
}
