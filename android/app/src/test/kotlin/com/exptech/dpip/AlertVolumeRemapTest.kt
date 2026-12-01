package com.exptech.dpip

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Bundle
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * A push moved to the volume twin the device chose — and every way that must
 * leave a push exactly as it arrived.
 *
 * The extras are built the way firebase-messaging delivers the server's
 * message: the `notification` block flattened under `gcm.n.`, the data keys as
 * they are, `content` still the producer's JSON string.
 */
@RunWith(RobolectricTestRunner::class)
class AlertVolumeRemapTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private val manager: NotificationManager
        get() = context.getSystemService(NotificationManager::class.java)

    /** The producer's `data.content`, as aws-server-go sends it. */
    private fun content(channel: String) =
        """{"channelKey":"$channel","body":"花蓮縣近海 規模 5.4","notificationLayout":"BigText",""" +
            """"id":1099511627775,"displayOnForeground":true}"""

    /** A server alert push, as the intent extras FCM hands the service. */
    private fun alert(channel: String, legacyPrefix: Boolean = false) = Bundle().apply {
        putString("google.message_id", "0:1700000000000000%abcdef")
        putString("gcm.n.e", "1")
        putString(if (legacyPrefix) "gcm.notification.title" else "gcm.n.title", "地震速報")
        putString(
            if (legacyPrefix) AlertVolumeRemap.CHANNEL_ID_LEGACY else AlertVolumeRemap.CHANNEL_ID,
            channel,
        )
        putString(AlertVolumeRemap.CONTENT, content(channel))
    }

    private val notifyVolume = mapOf(
        "eew-important-v2" to "eew-important-v2.notify",
        "report-general-v2.alarm" to "report-general-v2",
    )
    private val alarmVolume = mapOf(
        "report-general-v2" to "report-general-v2.alarm",
        "eew-important-v2.notify" to "eew-important-v2",
    )

    @Before
    fun setUp() {
        manager.notificationChannels.forEach { manager.deleteNotificationChannel(it.id) }
        context.getSharedPreferences(AlertVolumeRoutes.FILE, Context.MODE_PRIVATE)
            .edit().clear().commit()
    }

    @Test
    fun `the notification volume moves both the FCM channel and the model's`() {
        val pushed = alert("eew-important-v2")

        val moved = AlertVolumeRemap.rewrite(pushed, notifyVolume::get)!!

        assertEquals("eew-important-v2.notify", moved.getString(AlertVolumeRemap.CHANNEL_ID))
        val model = JSONObject(moved.getString(AlertVolumeRemap.CONTENT)!!)
        assertEquals("eew-important-v2.notify", model.getString("channelKey"))
        // Everything else in the model survives the round trip, the 40-bit id
        // and the Chinese body included.
        assertEquals(1099511627775L, model.getLong("id"))
        assertEquals("花蓮縣近海 規模 5.4", model.getString("body"))
        assertEquals("BigText", model.getString("notificationLayout"))
        assertTrue(model.getBoolean("displayOnForeground"))
        // And everything else in the push.
        assertEquals("地震速報", moved.getString("gcm.n.title"))
        assertEquals("1", moved.getString("gcm.n.e"))
        assertEquals("0:1700000000000000%abcdef", moved.getString("google.message_id"))
        // The original is a copy's source, never touched.
        assertEquals("eew-important-v2", pushed.getString(AlertVolumeRemap.CHANNEL_ID))
        assertEquals(content("eew-important-v2"), pushed.getString(AlertVolumeRemap.CONTENT))
    }

    @Test
    fun `the alarm volume moves a general alert onto its alarm twin`() {
        val moved = AlertVolumeRemap.rewrite(alert("report-general-v2"), alarmVolume::get)!!

        assertEquals("report-general-v2.alarm", moved.getString(AlertVolumeRemap.CHANNEL_ID))
        assertEquals(
            "report-general-v2.alarm",
            JSONObject(moved.getString(AlertVolumeRemap.CONTENT)!!).getString("channelKey"),
        )
    }

    @Test
    fun `the legacy gcm-notification prefix is moved as well`() {
        val moved = AlertVolumeRemap.rewrite(alert("eew-important-v2", legacyPrefix = true), notifyVolume::get)!!

        assertEquals(
            "eew-important-v2.notify",
            moved.getString(AlertVolumeRemap.CHANNEL_ID_LEGACY),
        )
        assertFalse(moved.containsKey(AlertVolumeRemap.CHANNEL_ID))
    }

    @Test
    fun `both prefixes at once are both moved, so neither can win the old way`() {
        val pushed = alert("eew-important-v2").apply {
            putString(AlertVolumeRemap.CHANNEL_ID_LEGACY, "eew-important-v2")
        }

        val moved = AlertVolumeRemap.rewrite(pushed, notifyVolume::get)!!

        assertEquals("eew-important-v2.notify", moved.getString(AlertVolumeRemap.CHANNEL_ID))
        assertEquals("eew-important-v2.notify", moved.getString(AlertVolumeRemap.CHANNEL_ID_LEGACY))
    }

    @Test
    fun `a data-only push with the flat channel is moved too`() {
        val pushed = Bundle().apply {
            putString(AlertVolumeRemap.FLAT_CHANNEL, "eew-important-v2")
            putString("title", "地震速報")
        }

        val moved = AlertVolumeRemap.rewrite(pushed, notifyVolume::get)!!

        assertEquals("eew-important-v2.notify", moved.getString(AlertVolumeRemap.FLAT_CHANNEL))
        assertEquals("地震速報", moved.getString("title"))
    }

    @Test
    fun `an unknown channel passes through unchanged`() {
        assertNull(AlertVolumeRemap.rewrite(alert("weather_minor-general-v3"), notifyVolume::get))
        // Nor does a channel that routes to itself count as a change.
        assertNull(AlertVolumeRemap.rewrite(alert("eq-v2")) { it })
    }

    @Test
    fun `no stored choice passes through unchanged`() {
        assertNull(AlertVolumeRemap.rewrite(alert("eew-important-v2")) { null })
    }

    @Test
    fun `malformed content passes the whole push through unchanged`() {
        for (bad in listOf("{not json", "[1, 2]", "\"eew-important-v2\"", "")) {
            val pushed = alert("eew-important-v2").apply { putString(AlertVolumeRemap.CONTENT, bad) }
            // Not even the FCM channel moves: it would then disagree with the
            // model awesome reads beside it.
            assertNull(bad, AlertVolumeRemap.rewrite(pushed, notifyVolume::get))
        }
    }

    @Test
    fun `content without a channel leaves the FCM channel free to move`() {
        val pushed = alert("eew-important-v2").apply {
            putString(AlertVolumeRemap.CONTENT, """{"id":1,"body":"x"}""")
        }

        val moved = AlertVolumeRemap.rewrite(pushed, notifyVolume::get)!!

        assertEquals("eew-important-v2.notify", moved.getString(AlertVolumeRemap.CHANNEL_ID))
        assertEquals("""{"id":1,"body":"x"}""", moved.getString(AlertVolumeRemap.CONTENT))
    }

    @Test
    fun `the daily ping passes through untouched`() {
        val ping = Bundle().apply {
            putString("type", "ping")
            putString("dontCallFlutter", "true")
            putString("google.message_id", "0:1700000000000001%abcdef")
        }

        assertFalse(AlertVolumeRemap.namesAChannel(ping))
        assertNull(AlertVolumeRemap.rewrite(ping) { error("a ping must not be routed") })

        // And through the whole path, with every route stored.
        AlertVolumeRoutes(context).replace(notifyVolume)
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(ping)
        AlertVolumeRemap.apply(context, intent)
        assertEquals(setOf("type", "dontCallFlutter", "google.message_id"), intent.extras!!.keySet())
        assertEquals("ping", intent.getStringExtra("type"))
        assertEquals("true", intent.getStringExtra("dontCallFlutter"))
    }

    @Test
    fun `an exception means pass-through`() {
        assertNull(AlertVolumeRemap.rewrite(alert("eew-important-v2")) { throw IllegalStateException("boom") })
    }

    @Test
    fun `apply moves a real intent to an existing twin`() {
        createChannel("eew-important-v2")
        createChannel("eew-important-v2.notify")
        AlertVolumeRoutes(context).replace(notifyVolume)
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert("eew-important-v2"))

        AlertVolumeRemap.apply(context, intent)

        assertEquals("eew-important-v2.notify", intent.getStringExtra(AlertVolumeRemap.CHANNEL_ID))
        assertEquals(
            "eew-important-v2.notify",
            JSONObject(intent.getStringExtra(AlertVolumeRemap.CONTENT)!!).getString("channelKey"),
        )
    }

    @Test
    fun `apply leaves a push where it is when the twin was never created`() {
        createChannel("eew-important-v2")
        AlertVolumeRoutes(context).replace(notifyVolume)
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert("eew-important-v2"))

        AlertVolumeRemap.apply(context, intent)

        assertEquals("eew-important-v2", intent.getStringExtra(AlertVolumeRemap.CHANNEL_ID))
        assertEquals(content("eew-important-v2"), intent.getStringExtra(AlertVolumeRemap.CONTENT))
    }

    @Test
    fun `apply with nothing stored leaves every push where it is`() {
        createChannel("eew-important-v2")
        createChannel("eew-important-v2.notify")
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert("eew-important-v2"))

        AlertVolumeRemap.apply(context, intent)

        assertEquals("eew-important-v2", intent.getStringExtra(AlertVolumeRemap.CHANNEL_ID))
    }

    /**
     * A channel an older build created on the wrong volume, replaced and
     * deleted: its push goes to the replacement even when the user turned
     * that off — left on the deleted channel, awesome would refuse it, or
     * bring the channel back on the wrong volume — and gets the alarm
     * category exactly because the replacement is on the alarm volume.
     */
    @Test
    fun `apply moves a push for a replaced channel to its replacement, even turned off`() {
        val replacement = NotificationChannel(
            "eew-important-v2.alarm",
            "地震速報(重大)・鬧鐘音量",
            NotificationManager.IMPORTANCE_NONE,
        ).apply {
            setSound(
                Uri.parse("android.resource://${context.packageName}/1"),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        }
        manager.createNotificationChannel(replacement)
        AlertVolumeRoutes(context).replace(
            mapOf("eew-important-v2" to "eew-important-v2.alarm"),
            mapOf("eew-important-v2" to "eew-important-v2.alarm"),
        )
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert("eew-important-v2"))

        AlertVolumeRemap.apply(context, intent)
        AlarmCategory.apply(context, intent)

        assertEquals("eew-important-v2.alarm", intent.getStringExtra(AlertVolumeRemap.CHANNEL_ID))
        val model = JSONObject(intent.getStringExtra(AlertVolumeRemap.CONTENT)!!)
        assertEquals("eew-important-v2.alarm", model.getString("channelKey"))
        assertEquals(AlarmCategory.ALARM, model.getString(AlarmCategory.CATEGORY))
    }

    @Test
    fun `a replacement on the notification volume gets no alarm category`() {
        manager.createNotificationChannel(
            NotificationChannel("eq-v2.notify", "強震監視器(一般)・通知音量", NotificationManager.IMPORTANCE_HIGH)
                .apply {
                    setSound(
                        Uri.parse("android.resource://${context.packageName}/1"),
                        AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build(),
                    )
                },
        )
        AlertVolumeRoutes(context).replace(
            mapOf("eq-v2" to "eq-v2.notify"),
            mapOf("eq-v2" to "eq-v2.notify"),
        )
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert("eq-v2"))

        AlertVolumeRemap.apply(context, intent)
        AlarmCategory.apply(context, intent)

        val model = JSONObject(intent.getStringExtra(AlertVolumeRemap.CONTENT)!!)
        assertEquals("eq-v2.notify", model.getString("channelKey"))
        assertFalse(model.has(AlarmCategory.CATEGORY))
    }

    @Test
    fun `apply on an intent with no extras does nothing`() {
        val intent = Intent("com.google.firebase.messaging.NEW_TOKEN")
        AlertVolumeRemap.apply(context, intent)
        assertNull(intent.extras)
    }

    private fun createChannel(id: String, importance: Int = NotificationManager.IMPORTANCE_HIGH) {
        manager.createNotificationChannel(NotificationChannel(id, id, importance))
    }
}

/**
 * The routes table: what Dart hands over, what a push reads back, and the
 * channels a route must never send an alert to.
 */
@RunWith(RobolectricTestRunner::class)
class AlertVolumeRoutesTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private val manager: NotificationManager
        get() = context.getSystemService(NotificationManager::class.java)
    private val routes get() = AlertVolumeRoutes(context)

    @Before
    fun setUp() {
        manager.notificationChannels.forEach { manager.deleteNotificationChannel(it.id) }
        context.getSharedPreferences(AlertVolumeRoutes.FILE, Context.MODE_PRIVATE)
            .edit().clear().commit()
        for (id in listOf("eew-important-v2", "eew-important-v2.notify", "eq-v2", "eq-v2.alarm")) {
            manager.createNotificationChannel(
                NotificationChannel(id, id, NotificationManager.IMPORTANCE_HIGH),
            )
        }
    }

    @Test
    fun `a stored route answers for its channel and survives a new instance`() {
        AlertVolumeRoutes(context).replace(mapOf("eew-important-v2" to "eew-important-v2.notify"))

        assertEquals("eew-important-v2.notify", routes.target("eew-important-v2"))
        assertNull(routes.target("eq-v2"))
    }

    @Test
    fun `a replace drops every route it does not repeat`() {
        routes.replace(mapOf("eew-important-v2" to "eew-important-v2.notify", "eq-v2" to "eq-v2.alarm"))
        routes.replace(mapOf("eq-v2" to "eq-v2.alarm"))

        assertNull(routes.target("eew-important-v2"))
        assertEquals("eq-v2.alarm", routes.target("eq-v2"))
    }

    @Test
    fun `never to a channel that does not exist or is turned off`() {
        routes.replace(
            mapOf(
                "eew-important-v2" to "eew-important-v2.notify",
                "eq-v2" to "eq-v2.missing",
            ),
        )
        assertNull(routes.target("eq-v2"))

        assertEquals("eew-important-v2.notify", routes.target("eew-important-v2"))

        // The user turned the twin off in the system settings — perhaps as
        // the duplicate of an alert they already have.
        manager.deleteNotificationChannel("eew-important-v2.notify")
        manager.createNotificationChannel(
            NotificationChannel("eew-important-v2.notify", "x", NotificationManager.IMPORTANCE_NONE),
        )
        assertNull(routes.target("eew-important-v2"))
    }

    @Test
    fun `never out of a channel the user turned off`() {
        manager.deleteNotificationChannel("eq-v2")
        manager.createNotificationChannel(NotificationChannel("eq-v2", "eq-v2", NotificationManager.IMPORTANCE_NONE))
        routes.replace(mapOf("eq-v2" to "eq-v2.alarm"))

        assertNull(routes.target("eq-v2"))
    }

    @Test
    fun `a replaced channel goes to its replacement, turned off or not`() {
        manager.deleteNotificationChannel("eq-v2")
        manager.createNotificationChannel(
            NotificationChannel("eq-v2.notify", "x", NotificationManager.IMPORTANCE_NONE),
        )
        val table = mapOf("eq-v2" to "eq-v2.notify")

        // As a route alone, the guard for a twin keeps it out.
        routes.replace(table)
        assertNull(routes.target("eq-v2"))

        // As the channel's replacement, it is where the push goes: the old
        // channel is gone, and the replacement drops it as the old one would.
        routes.replace(table, table)
        assertEquals("eq-v2.notify", routes.target("eq-v2"))
        assertEquals("eq-v2.notify", AlertVolumeRoutes(context).target("eq-v2"))
    }

    @Test
    fun `a replaced channel whose chosen twin is off falls back to its replacement`() {
        manager.deleteNotificationChannel("eew-important-v2")
        manager.createNotificationChannel(
            NotificationChannel("eew-important-v2.alarm", "x", NotificationManager.IMPORTANCE_HIGH),
        )
        routes.replace(
            mapOf("eew-important-v2" to "eew-important-v2.notify"),
            mapOf("eew-important-v2" to "eew-important-v2.alarm"),
        )
        assertEquals("eew-important-v2.notify", routes.target("eew-important-v2"))

        manager.deleteNotificationChannel("eew-important-v2.notify")
        manager.createNotificationChannel(
            NotificationChannel("eew-important-v2.notify", "x", NotificationManager.IMPORTANCE_NONE),
        )
        assertEquals("eew-important-v2.alarm", routes.target("eew-important-v2"))
    }

    @Test
    fun `a replacement that does not exist leaves the push where it is`() {
        routes.replace(emptyMap(), mapOf("eq-v2" to "eq-v2.notify"))
        assertNull(routes.target("eq-v2"))
        // Nor is a replacement anyone's route by itself.
        assertNull(routes.target("replaced-by:eq-v2"))
    }

    @Test
    fun `a route to itself is no route`() {
        routes.replace(mapOf("eq-v2" to "eq-v2"))
        assertNull(routes.target("eq-v2"))
    }

    @Test
    fun `the method channel writes the table and refuses a malformed one`() {
        val channel = AlertVolumeChannel(context)
        val ok = Recorder()
        channel.onMethodCall(
            MethodCall("setRoutes", mapOf("routes" to mapOf("eq-v2" to "eq-v2.alarm"))),
            ok,
        )
        assertEquals(1, ok.value)
        assertEquals("eq-v2.alarm", routes.target("eq-v2"))

        for (bad in listOf<Any?>(null, mapOf("eq-v2" to 4), mapOf("" to "eq-v2.alarm"), listOf("eq-v2"))) {
            val refused = Recorder()
            channel.onMethodCall(MethodCall("setRoutes", mapOf("routes" to bad)), refused)
            assertEquals("$bad", "invalid_routes", refused.error)
        }
        // A refused call leaves the last good table in place.
        assertEquals("eq-v2.alarm", routes.target("eq-v2"))

        val empty = Recorder()
        channel.onMethodCall(MethodCall("setRoutes", mapOf("routes" to emptyMap<String, String>())), empty)
        assertEquals(0, empty.value)
        assertNull(routes.target("eq-v2"))

        val unknown = Recorder()
        channel.onMethodCall(MethodCall("nope", null), unknown)
        assertEquals("notImplemented", unknown.error)
    }

    @Test
    fun `the method channel writes the replacements beside the routes`() {
        manager.deleteNotificationChannel("eq-v2")
        manager.createNotificationChannel(
            NotificationChannel("eq-v2.notify", "x", NotificationManager.IMPORTANCE_NONE),
        )
        val channel = AlertVolumeChannel(context)
        val ok = Recorder()
        channel.onMethodCall(
            MethodCall(
                "setRoutes",
                mapOf(
                    "routes" to mapOf("eq-v2" to "eq-v2.notify"),
                    "replacements" to mapOf("eq-v2" to "eq-v2.notify"),
                ),
            ),
            ok,
        )
        assertEquals(1, ok.value)
        assertEquals("eq-v2.notify", routes.target("eq-v2"))

        for (bad in listOf<Any?>(null, mapOf("eq-v2" to 4), mapOf("" to "eq-v2.notify"), listOf("eq-v2"))) {
            val refused = Recorder()
            channel.onMethodCall(
                MethodCall("setRoutes", mapOf("routes" to emptyMap<String, String>(), "replacements" to bad)),
                refused,
            )
            assertEquals("$bad", "invalid_routes", refused.error)
        }
        assertEquals("eq-v2.notify", routes.target("eq-v2"))

        // A table without replacements has replaced nothing.
        channel.onMethodCall(
            MethodCall("setRoutes", mapOf("routes" to mapOf("eq-v2" to "eq-v2.notify"))),
            Recorder(),
        )
        assertNull(routes.target("eq-v2"))
    }

    private class Recorder : MethodChannel.Result {
        var value: Any? = null
        var error: String? = null
        override fun success(result: Any?) {
            value = result
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            error = errorCode
        }

        override fun notImplemented() {
            error = "notImplemented"
        }
    }
}
