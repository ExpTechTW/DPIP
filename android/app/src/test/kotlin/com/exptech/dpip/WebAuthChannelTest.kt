package com.exptech.dpip

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class WebAuthChannelTest {
    private val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
    private val channel = WebAuthChannel(activity)
    private val callback = "com.exptech.dpip://oauth/callback?code=1&state=2"

    @Test
    fun callbackAnswersTheOpenPage() {
        val reply = authenticate()
        assertEquals("https://example.com/a", shadowOf(activity).nextStartedActivity.dataString)
        channel.onPause()
        channel.onNewIntent(callbackIntent())
        channel.onResume()
        assertEquals(listOf<Any?>(callback), reply.values)
        // Answered, so there is nothing left for the next launch.
        assertNull(takeLaunchCallback())
    }

    @Test
    fun comingBackWithoutACallbackIsAClosedPage() {
        val reply = authenticate()
        // Resumed before the page ever covered it: still waiting.
        channel.onResume()
        assertTrue(reply.values.isEmpty())
        channel.onPause()
        channel.onResume()
        assertEquals(listOf<Any?>(null), reply.values)
        // Later visits to the background answer nothing twice.
        channel.onPause()
        channel.onResume()
        assertEquals(1, reply.values.size)
    }

    @Test
    fun onePageAtATime() {
        val first = authenticate()
        val second = authenticate()
        assertEquals("busy", second.errorCode)
        channel.onPause()
        channel.onResume()
        assertEquals(1, first.values.size)
        assertNull(authenticate().errorCode)
    }

    @Test
    fun callbackNobodyWaitsForIsKeptOnce() {
        channel.onNewIntent(callbackIntent())
        assertEquals(callback, takeLaunchCallback())
        assertNull(takeLaunchCallback())
    }

    @Test
    fun otherIntentsAreLeftAlone() {
        channel.onNewIntent(null)
        channel.onNewIntent(Intent(Intent.ACTION_VIEW, Uri.parse(callback)))
        channel.onNewIntent(Intent(WebAuthChannel.ACTION_CALLBACK))
        assertNull(takeLaunchCallback())
    }

    @Test
    fun noBrowserIsAnError() {
        shadowOf(activity.application).checkActivities(true)
        val reply = authenticate()
        assertEquals("no_browser", reply.errorCode)
        assertTrue(reply.values.isEmpty())
    }

    @Test
    fun theCallbackActivityHandsOverAndCloses() {
        val opened = Intent(Intent.ACTION_VIEW, Uri.parse(callback))
        val relay = Robolectric.buildActivity(OAuthCallbackActivity::class.java, opened)
            .create().get()
        val passed = shadowOf(relay).nextStartedActivity
        assertEquals(MainActivity::class.java.name, passed.component?.className)
        assertEquals(WebAuthChannel.ACTION_CALLBACK, passed.action)
        assertEquals(callback, passed.getStringExtra(WebAuthChannel.EXTRA_CALLBACK))
        // Flutter would open it as a route.
        assertNull(passed.data)
        assertTrue(passed.flags and Intent.FLAG_ACTIVITY_CLEAR_TOP != 0)
        assertTrue(relay.isFinishing)
    }

    private fun callbackIntent() =
        Intent(WebAuthChannel.ACTION_CALLBACK)
            .putExtra(WebAuthChannel.EXTRA_CALLBACK, callback)

    private fun authenticate() = Reply().also {
        channel.onMethodCall(
            MethodCall("authenticate", mapOf("url" to "https://example.com/a")),
            it,
        )
    }

    private fun takeLaunchCallback() = Reply().also {
        channel.onMethodCall(MethodCall("takeLaunchCallback", null), it)
    }.values.single()

    private class Reply : MethodChannel.Result {
        val values = mutableListOf<Any?>()
        var errorCode: String? = null

        override fun success(result: Any?) {
            values += result
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            this.errorCode = errorCode
        }

        override fun notImplemented() = throw AssertionError("not implemented")
    }
}
