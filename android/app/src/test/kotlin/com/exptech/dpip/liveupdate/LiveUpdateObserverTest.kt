package com.exptech.dpip.liveupdate

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.exptech.dpip.BgLocationStore
import com.exptech.dpip.ReportHeartbeat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * Where the Live Update's local estimate is measured from: the pinned
 * township, else the last reported point, else the background path's last
 * fix — and nothing invented when there is none.
 */
@RunWith(RobolectricTestRunner::class)
class LiveUpdateObserverTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Before
    fun setUp() {
        BgLocationStore.prefs(context).edit().clear().commit()
    }

    @Test
    fun nothingStoredIsNoPoint() {
        assertNull(LiveUpdateObserver.point(context))
    }

    @Test
    fun theBackgroundFixWhenThatIsAllThereIs() {
        BgLocationStore.saveLast(context, 23.5, 121.5)
        val point = LiveUpdateObserver.point(context)!!
        assertEquals(23.5, point.lat, 1e-4)
        assertEquals(121.5, point.lng, 1e-4)
    }

    @Test
    fun theLastReportBeatsTheBackgroundFix() {
        BgLocationStore.saveLast(context, 23.5, 121.5)
        BgLocationStore.recordReported(context, 1L, 25.0330, 121.5654)
        assertEquals(LiveUpdateObserver.Point(25.0330, 121.5654), LiveUpdateObserver.point(context))
    }

    @Test
    fun aPinnedTownshipBeatsEverything() {
        BgLocationStore.saveLast(context, 23.5, 121.5)
        BgLocationStore.recordReported(context, 1L, 25.0330, 121.5654)
        ReportHeartbeat.setManualPoint(context, 23.9820651, 121.6067705)
        assertEquals(
            LiveUpdateObserver.Point(23.9820651, 121.6067705),
            LiveUpdateObserver.point(context),
        )
    }

    @Test
    fun theChannelAnswersLatLngOrNull() {
        val answers = mutableListOf<Any?>()
        val result = object : MethodChannel.Result {
            override fun success(result: Any?) {
                answers += result
            }

            override fun error(code: String, message: String?, details: Any?) = error(code)

            override fun notImplemented() = error("notImplemented")
        }
        var point: LiveUpdateObserver.Point? = null
        val channel = LiveUpdateChannel(context, observer = { point })

        channel.onMethodCall(MethodCall("observer", null), result)
        point = LiveUpdateObserver.Point(23.98, 121.6)
        channel.onMethodCall(MethodCall("observer", null), result)

        assertEquals(listOf(null, mapOf("lat" to 23.98, "lng" to 121.6)), answers)
    }
}
