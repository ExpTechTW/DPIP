package com.exptech.dpip.liveupdate

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * Which layout a Live Update gets, and what an Android 17 metric shows when.
 *
 * Plain JVM: Robolectric 4.16 has no Android 17 runtime, so the MetricStyle
 * mapping itself ([LiveUpdateMetricStyle]) is kept to a thin translation of
 * these answers and is not run here.
 */
class LiveUpdateLayoutTest {
    @Test
    fun metricStyleOnlyOnAndroid17WhenPromotedWithALayout() {
        assertEquals(LiveUpdateLayout.Kind.METRICS, LiveUpdateLayout.choose(37, true, true))
        assertEquals(LiveUpdateLayout.Kind.METRICS, LiveUpdateLayout.choose(38, true, true))
    }

    @Test
    fun everythingElseKeepsTheFourLineLayout() {
        for (sdk in listOf(35, 36)) {
            assertEquals(LiveUpdateLayout.Kind.BIG_TEXT, LiveUpdateLayout.choose(sdk, true, true))
        }
        // Not promoted: MetricStyle would collapse to bare, unlabelled values.
        assertEquals(LiveUpdateLayout.Kind.BIG_TEXT, LiveUpdateLayout.choose(37, false, true))
        // No layout sent.
        assertEquals(LiveUpdateLayout.Kind.BIG_TEXT, LiveUpdateLayout.choose(37, true, false))
    }

    @Test
    fun theArrivalCountsDownThenReadsArrived() {
        val arrival = LiveUpdateSpec.Metric("抵達", null, 20_000, "抵達")

        assertEquals(LiveUpdateLayout.Value.Countdown(20_000), LiveUpdateLayout.valueOf(arrival, 0))
        assertEquals(LiveUpdateLayout.Value.Countdown(20_000), LiveUpdateLayout.valueOf(arrival, 19_999))
        assertEquals(LiveUpdateLayout.Value.Text("抵達"), LiveUpdateLayout.valueOf(arrival, 20_000))
        assertEquals(LiveUpdateLayout.Value.Text("抵達"), LiveUpdateLayout.valueOf(arrival, 60_000))
    }

    @Test
    fun aFixedValueIsShownAsIs() {
        for (text in listOf("5弱", "未提供", "取消", "—")) {
            assertEquals(
                LiveUpdateLayout.Value.Text(text),
                LiveUpdateLayout.valueOf(LiveUpdateSpec.Metric("x", text, null, null), 0),
            )
        }
    }
}
