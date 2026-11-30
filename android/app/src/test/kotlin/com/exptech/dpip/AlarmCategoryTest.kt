package com.exptech.dpip

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Bundle
import androidx.test.core.app.ApplicationProvider
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * The alarm category on a push bound for an alarm-volume channel — the one
 * thing that lets it play on that volume on Android 16+ — and every case that
 * must leave the push as it came.
 */
@RunWith(RobolectricTestRunner::class)
class AlarmCategoryTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private val manager: NotificationManager
        get() = context.getSystemService(NotificationManager::class.java)

    private fun content(channel: String?, extra: String = "") =
        """{${channel?.let { "\"channelKey\":\"$it\"," } ?: ""}"body":"花蓮縣近海 規模 5.4",""" +
            """"notificationLayout":"BigText","id":1099511627775$extra}"""

    /** A server alert push, as the intent extras FCM hands the service. */
    private fun alert(channel: String, content: String? = content(channel)) = Bundle().apply {
        putString("gcm.n.e", "1")
        putString(AlertVolumeRemap.CHANNEL_ID, channel)
        content?.let { putString(AlertVolumeRemap.CONTENT, it) }
    }

    private val usages = mapOf(
        "eew-important-v2" to AudioAttributes.USAGE_ALARM,
        "eew-important-v2.notify" to AudioAttributes.USAGE_NOTIFICATION,
        "report-general-v2" to AudioAttributes.USAGE_NOTIFICATION,
        "report-general-v2.alarm" to AudioAttributes.USAGE_ALARM,
    )

    private fun category(content: String?) =
        content?.let { JSONObject(it).opt(AlarmCategory.CATEGORY) }

    @Before
    fun setUp() {
        manager.notificationChannels.forEach { manager.deleteNotificationChannel(it.id) }
        context.getSharedPreferences(AlertVolumeRoutes.FILE, Context.MODE_PRIVATE)
            .edit().clear().commit()
    }

    @Test
    fun `an alarm-volume channel gets the alarm category, and nothing else changes`() {
        val content = AlarmCategory.withAlarmCategory(alert("eew-important-v2"), usages::get)!!

        val model = JSONObject(content)
        assertEquals("Alarm", model.getString("category"))
        assertEquals("eew-important-v2", model.getString("channelKey"))
        assertEquals(1099511627775L, model.getLong("id"))
        assertEquals("花蓮縣近海 規模 5.4", model.getString("body"))
        assertEquals("BigText", model.getString("notificationLayout"))
    }

    @Test
    fun `a notification-volume channel does not`() {
        assertNull(AlarmCategory.withAlarmCategory(alert("report-general-v2"), usages::get))
        assertNull(AlarmCategory.withAlarmCategory(alert("eew-important-v2.notify"), usages::get))
        // Nor a channel that does not exist, or plays nothing.
        assertNull(AlarmCategory.withAlarmCategory(alert("nope")) { null })
    }

    @Test
    fun `a category the server set is kept`() {
        val pushed = alert(
            "eew-important-v2",
            content("eew-important-v2", extra = ""","category":"Event""""),
        )
        assertNull(AlarmCategory.withAlarmCategory(pushed, usages::get))
    }

    @Test
    fun `without a channel in the model, FCM's channel decides`() {
        val pushed = alert("eew-important-v2", content(null))

        assertEquals(
            "Alarm",
            category(AlarmCategory.withAlarmCategory(pushed, usages::get)),
        )
    }

    @Test
    fun `malformed or missing content passes through`() {
        for (bad in listOf("{not json", "[1, 2]", "\"eew-important-v2\"", "")) {
            assertNull(bad, AlarmCategory.withAlarmCategory(alert("eew-important-v2", bad), usages::get))
        }
        assertNull(AlarmCategory.withAlarmCategory(alert("eew-important-v2", content = null), usages::get))
    }

    @Test
    fun `a Throwable passes through`() {
        assertNull(AlarmCategory.withAlarmCategory(alert("eew-important-v2")) { throw AssertionError("boom") })
        assertNull(AlarmCategory.withAlarmCategory(alert("eew-important-v2")) { throw StackOverflowError() })
    }

    @Test
    fun `apply reads the channel this device really created`() {
        createChannel("eew-important-v2", AudioAttributes.USAGE_ALARM)
        createChannel("report-general-v2", AudioAttributes.USAGE_NOTIFICATION)
        // Created by an older build on the notification volume: left alone.
        createChannel("tsunami-important-v2", AudioAttributes.USAGE_NOTIFICATION)
        // On the alarm volume but silenced: no sound to play anywhere.
        manager.createNotificationChannel(
            NotificationChannel("thunderstorm-important-v2", "x", NotificationManager.IMPORTANCE_HIGH)
                .apply { setSound(null, null) },
        )

        fun categoryAfterApply(channel: String): Any? {
            val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert(channel))
            AlarmCategory.apply(context, intent)
            return category(intent.getStringExtra(AlertVolumeRemap.CONTENT))
        }

        assertEquals("Alarm", categoryAfterApply("eew-important-v2"))
        assertNull(categoryAfterApply("report-general-v2"))
        assertNull(categoryAfterApply("tsunami-important-v2"))
        assertNull(categoryAfterApply("thunderstorm-important-v2"))
        assertNull(categoryAfterApply("never-created"))
    }

    @Test
    fun `after a remap, the category follows the twin the push moved to`() {
        createChannel("report-general-v2", AudioAttributes.USAGE_NOTIFICATION)
        createChannel("report-general-v2.alarm", AudioAttributes.USAGE_ALARM)
        createChannel("eew-important-v2", AudioAttributes.USAGE_ALARM)
        createChannel("eew-important-v2.notify", AudioAttributes.USAGE_NOTIFICATION)

        fun afterService(channel: String): JSONObject {
            val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(alert(channel))
            // What DpipFcmService does, in its order.
            AlertVolumeRemap.apply(context, intent)
            AlarmCategory.apply(context, intent)
            return JSONObject(intent.getStringExtra(AlertVolumeRemap.CONTENT)!!)
        }

        // The alarm volume chosen for reports: moved, and given the category.
        AlertVolumeRoutes(context).replace(mapOf("report-general-v2" to "report-general-v2.alarm"))
        afterService("report-general-v2").let {
            assertEquals("report-general-v2.alarm", it.getString("channelKey"))
            assertEquals("Alarm", it.getString("category"))
        }

        // The notification volume chosen for EEW: moved, and no category.
        AlertVolumeRoutes(context).replace(mapOf("eew-important-v2" to "eew-important-v2.notify"))
        afterService("eew-important-v2").let {
            assertEquals("eew-important-v2.notify", it.getString("channelKey"))
            assertFalse(it.has("category"))
        }

        // No choice at all: a default alarm channel still gets it.
        AlertVolumeRoutes(context).replace(emptyMap())
        assertEquals("Alarm", afterService("eew-important-v2").getString("category"))
    }

    @Test
    fun `the daily ping passes through untouched`() {
        createChannel("eew-important-v2", AudioAttributes.USAGE_ALARM)
        val intent = Intent("com.google.android.c2dm.intent.RECEIVE").putExtras(
            Bundle().apply {
                putString("type", "ping")
                putString("dontCallFlutter", "true")
            },
        )

        AlarmCategory.apply(context, intent)

        assertEquals(setOf("type", "dontCallFlutter"), intent.extras!!.keySet())
    }

    private fun createChannel(id: String, usage: Int) {
        manager.createNotificationChannel(
            NotificationChannel(id, id, NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(
                    Uri.parse("android.resource://${context.packageName}/1"),
                    AudioAttributes.Builder().setUsage(usage).build(),
                )
            },
        )
    }
}
