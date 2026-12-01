package com.exptech.dpip

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationChannelGroup
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * The channel each plain id is created with is the channel it keeps: Android
 * freezes a channel's sound at creation. These pin that what Dart sends is what
 * gets created — above all the audio usage, which once came out as
 * `USAGE_ALARM` for every channel with a sound file, putting reports and
 * monitors on the alarm volume (#660).
 */
@RunWith(RobolectricTestRunner::class)
class PlainChannelsChannelTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private val manager: NotificationManager
        get() = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private lateinit var channel: PlainChannelsChannel

    @Before
    fun setUp() {
        manager.notificationChannels.forEach { manager.deleteNotificationChannel(it.id) }
        channel = PlainChannelsChannel(context)
    }

    private class RecordingResult : MethodChannel.Result {
        var value: Any? = null
        var errorCode: String? = null

        override fun success(result: Any?) {
            value = result
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            this.errorCode = errorCode
        }

        override fun notImplemented() {
            errorCode = "notImplemented"
        }
    }

    private fun call(method: String, arguments: Map<String, Any?>) =
        RecordingResult().also { channel.onMethodCall(MethodCall(method, arguments), it) }

    private fun ensure(vararg channels: Map<String, Any?>, groups: List<Map<String, Any?>> = emptyList()) =
        call("ensure", mapOf("groups" to groups, "channels" to channels.toList()))

    private fun entry(id: String, vararg fields: Pair<String, Any?>) =
        mapOf("id" to id, "name" to id, "importance" to 4) + fields

    @Test
    fun `a general channel is created on the notification stream`() {
        ensure(entry("report-general-v2", "playSound" to true, "usage" to 5, "sound" to "report"))

        val created = manager.getNotificationChannel("report-general-v2")
        assertEquals(AudioAttributes.USAGE_NOTIFICATION, created.audioAttributes.usage)
        assertTrue(created.sound.toString().startsWith("android.resource://${context.packageName}/"))
    }

    @Test
    fun `an alarm channel is created on the alarm stream`() {
        ensure(entry("eew_alert-important-v2", "playSound" to true, "usage" to 4, "sound" to "eew_alert"))

        val created = manager.getNotificationChannel("eew_alert-important-v2")
        assertEquals(AudioAttributes.USAGE_ALARM, created.audioAttributes.usage)
        assertEquals(
            AudioAttributes.CONTENT_TYPE_SONIFICATION,
            created.audioAttributes.contentType,
        )
    }

    @Test
    fun `no usage at all means the notification stream, never the alarm`() {
        ensure(entry("announcement-general-v2", "sound" to "info"))

        val created = manager.getNotificationChannel("announcement-general-v2")
        assertEquals(AudioAttributes.USAGE_NOTIFICATION, created.audioAttributes.usage)
    }

    @Test
    fun `a channel with no file of its own gets the default sound for its stream`() {
        ensure(
            entry("mesh_message", "playSound" to true, "usage" to 5),
            entry("alarm_without_file", "playSound" to true, "usage" to 4, "sound" to "missing"),
        )

        assertEquals(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
            manager.getNotificationChannel("mesh_message").sound,
        )
        assertEquals(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
            manager.getNotificationChannel("alarm_without_file").sound,
        )
    }

    @Test
    fun `a silent channel gets no sound`() {
        ensure(entry("eew_alert-silent-v2", "playSound" to false))

        assertNull(manager.getNotificationChannel("eew_alert-silent-v2").sound)
    }

    @Test
    fun `groups are created first, so a fresh install files its channels`() {
        ensure(
            entry("eq-v2", "group" to "group_eq", "usage" to 5, "sound" to "eq"),
            entry("orphan", "group" to "group_missing"),
            groups = listOf(mapOf("id" to "group_eq", "name" to "地震")),
        )

        assertEquals("地震", manager.notificationChannelGroups.single { it.id == "group_eq" }.name)
        assertEquals("group_eq", manager.getNotificationChannel("eq-v2").group)
        // A group nobody sent is not invented, and does not cost the channel.
        assertNull(manager.getNotificationChannel("orphan").group)
    }

    @Test
    fun `vibration, lights and badge are built the way awesome builds them`() {
        ensure(
            entry(
                "eew-important-v2",
                "usage" to 4,
                "enableVibration" to true,
                // How the standard codec delivers Dart's Int64List.
                "vibrationPattern" to longArrayOf(0, 1000, 200),
                "enableLights" to true,
                "ledColor" to 0xFFF44336.toInt(),
                "showBadge" to false,
            ),
        )

        val created = manager.getNotificationChannel("eew-important-v2")
        assertArrayEquals(longArrayOf(0, 1000, 200), created.vibrationPattern)
        assertTrue(created.shouldVibrate())
        assertTrue(created.shouldShowLights())
        assertEquals(0xFFF44336.toInt(), created.lightColor)
        assertFalse(created.canShowBadge())
    }

    @Test
    fun `an existing channel is never rewritten`() {
        ensure(entry("eq-v2", "usage" to 4, "sound" to "eq"))

        val result = ensure(entry("eq-v2", "usage" to 5, "sound" to "eq"))

        assertEquals(0, result.value)
        assertEquals(
            AudioAttributes.USAGE_ALARM,
            manager.getNotificationChannel("eq-v2").audioAttributes.usage,
        )
    }

    @Test
    fun `usages reads back what each channel really plays on`() {
        ensure(
            entry("report-general-v2", "usage" to 4, "sound" to "report"),
            entry("eew_alert-important-v2", "usage" to 5, "sound" to "eew_alert"),
            entry("eq-v2", "usage" to 5, "sound" to "eq"),
        )

        val result = call("usages", mapOf("ids" to listOf("report-general-v2", "eew_alert-important-v2", "eq-v2")))

        assertEquals(
            mapOf(
                "report-general-v2" to AudioAttributes.USAGE_ALARM,
                "eew_alert-important-v2" to AudioAttributes.USAGE_NOTIFICATION,
                "eq-v2" to AudioAttributes.USAGE_NOTIFICATION,
            ),
            result.value,
        )
    }

    /**
     * What Dart sends for an alert with a volume choice: the catalogue channel
     * on its own volume and its twin on the other (`NotificationChannels.volumeTwins`).
     * Both have to exist side by side, each on its own volume, for the choice
     * to mean anything — and an install that already has the catalogue channel
     * gains only the twin.
     */
    @Test
    fun `a channel and its volume twin are created side by side, each on its own volume`() {
        ensure(entry("eew-important-v2", "usage" to 4, "sound" to "eew", "group" to "group_eew"))

        val result = ensure(
            entry("eew-important-v2", "usage" to 4, "sound" to "eew", "group" to "group_eew"),
            entry(
                "eew-important-v2.notify",
                "name" to "地震速報(重大)・通知音量",
                "usage" to 5,
                "sound" to "eew",
                "group" to "group_eew",
            ),
            entry("report-general-v2", "usage" to 5, "sound" to "report"),
            entry("report-general-v2.alarm", "usage" to 4, "sound" to "report"),
            groups = listOf(mapOf("id" to "group_eew", "name" to "地震速報")),
        )

        assertEquals(3, result.value)
        val twin = manager.getNotificationChannel("eew-important-v2.notify")
        assertEquals("地震速報(重大)・通知音量", twin.name)
        assertEquals("group_eew", twin.group)
        assertEquals(manager.getNotificationChannel("eew-important-v2").sound, twin.sound)
        assertEquals(
            mapOf(
                "eew-important-v2" to AudioAttributes.USAGE_ALARM,
                "eew-important-v2.notify" to AudioAttributes.USAGE_NOTIFICATION,
                "report-general-v2" to AudioAttributes.USAGE_NOTIFICATION,
                "report-general-v2.alarm" to AudioAttributes.USAGE_ALARM,
            ),
            call(
                "usages",
                mapOf(
                    "ids" to listOf(
                        "eew-important-v2",
                        "eew-important-v2.notify",
                        "report-general-v2",
                        "report-general-v2.alarm",
                    ),
                ),
            ).value,
        )
    }

    @Test
    fun `usages leaves out a missing channel and one that plays nothing`() {
        ensure(entry("eew_alert-silent-v2", "playSound" to false))

        val result = call("usages", mapOf("ids" to listOf("eew_alert-silent-v2", "never-created")))

        assertEquals(emptyMap<String, Int>(), result.value)
    }

    @Test
    fun `usages still reads a channel the user silenced`() {
        // What the system settings do when the user picks "None": the sound
        // goes, the audio attributes stay.
        manager.createNotificationChannel(
            NotificationChannel("eew-important-v2", "x", NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(null, attributes(AudioAttributes.USAGE_NOTIFICATION))
            },
        )

        val result = call("usages", mapOf("ids" to listOf("eew-important-v2")))

        assertEquals(mapOf("eew-important-v2" to AudioAttributes.USAGE_NOTIFICATION), result.value)
    }

    private fun attributes(usage: Int) = AudioAttributes.Builder()
        .setUsage(usage)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    /** What a build before 26.2 left: a major alert on the notification volume. */
    private fun oldChannel(
        id: String = "eew-important-v2",
        usage: Int = AudioAttributes.USAGE_NOTIFICATION,
        importance: Int = NotificationManager.IMPORTANCE_HIGH,
        sound: Uri? = Uri.parse("android.resource://${context.packageName}/2131820545"),
        configure: NotificationChannel.() -> Unit = {},
    ): NotificationChannel = NotificationChannel(id, id, importance).apply {
        setSound(sound, attributes(usage))
        configure()
    }.also { manager.createNotificationChannel(it) }

    /** What Dart sends for the replacement of `eew-important-v2`. */
    private fun replacementOf(
        old: String = "eew-important-v2",
        usage: Int = AudioAttributes.USAGE_ALARM,
        sound: String? = "eew",
        suffix: String = ".alarm",
    ) = entry(
        "$old$suffix",
        "name" to "地震速報(重大)・鬧鐘音量",
        "description" to "所在地(鄉鎮)預估震度 4 以上",
        "importance" to NotificationManager.IMPORTANCE_MAX,
        "group" to "group_eew",
        "playSound" to true,
        "usage" to usage,
        "sound" to sound,
        "enableVibration" to true,
        "vibrationPattern" to longArrayOf(0, 1000, 200),
        "enableLights" to true,
        "ledColor" to 0xFFF44336.toInt(),
        "bypassDnd" to true,
        "showBadge" to false,
        "replaces" to old,
    )

    private val groups = listOf(
        mapOf("id" to "group_eew", "name" to "地震速報"),
        mapOf("id" to "group_eq", "name" to "地震"),
    )

    @Test
    fun `a replacement takes over what the user made of the old channel, on the catalogue volume`() {
        manager.createNotificationChannelGroup(NotificationChannelGroup("group_eq", "地震"))
        oldChannel(importance = NotificationManager.IMPORTANCE_LOW) {
            group = "group_eq"
            vibrationPattern = longArrayOf(0, 50)
            enableVibration(false)
            enableLights(false)
            lightColor = 0xFF00FF00.toInt()
            lockscreenVisibility = Notification.VISIBILITY_SECRET
            setShowBadge(true)
            setBypassDnd(false)
        }

        val result = ensure(replacementOf(), groups = groups)

        assertEquals(1, result.value)
        val created = manager.getNotificationChannel("eew-important-v2.alarm")
        assertEquals("地震速報(重大)・鬧鐘音量", created.name)
        assertEquals("所在地(鄉鎮)預估震度 4 以上", created.description)
        assertEquals(AudioAttributes.USAGE_ALARM, created.audioAttributes.usage)
        assertEquals(NotificationManager.IMPORTANCE_LOW, created.importance)
        assertFalse(created.shouldVibrate())
        assertArrayEquals(longArrayOf(0, 50), created.vibrationPattern)
        assertFalse(created.shouldShowLights())
        assertEquals(0xFF00FF00.toInt(), created.lightColor)
        assertEquals(Notification.VISIBILITY_SECRET, created.lockscreenVisibility)
        assertTrue(created.canShowBadge())
        assertFalse(created.canBypassDnd())
        assertEquals("group_eq", created.group)
        // The old channel is left for Dart to delete, once pushes go here.
        assertEquals(
            AudioAttributes.USAGE_NOTIFICATION,
            manager.getNotificationChannel("eew-important-v2").audioAttributes.usage,
        )
    }

    @Test
    fun `a channel the user turned off stays off in its replacement`() {
        oldChannel(importance = NotificationManager.IMPORTANCE_NONE)

        ensure(replacementOf(), groups = groups)

        val created = manager.getNotificationChannel("eew-important-v2.alarm")
        assertEquals(NotificationManager.IMPORTANCE_NONE, created.importance)
        assertEquals(AudioAttributes.USAGE_ALARM, created.audioAttributes.usage)
    }

    @Test
    fun `a sound of this app's own is the catalogue's file again, read from this APK`() {
        // A resource id from another build: the old channel may name any.
        oldChannel(sound = Uri.parse("android.resource://${context.packageName}/2131820545"))

        ensure(replacementOf(), groups = groups)

        val created = manager.getNotificationChannel("eew-important-v2.alarm")
        val eew = context.resources.getIdentifier("eew", "raw", context.packageName)
        assertEquals(Uri.parse("android.resource://${context.packageName}/$eew"), created.sound)
    }

    @Test
    fun `a sound the user picked goes with the channel`() {
        val ringtone = Uri.parse("content://media/internal/audio/media/42")
        oldChannel(sound = ringtone)

        ensure(replacementOf(), groups = groups)

        val created = manager.getNotificationChannel("eew-important-v2.alarm")
        assertEquals(ringtone, created.sound)
        assertEquals(AudioAttributes.USAGE_ALARM, created.audioAttributes.usage)
    }

    @Test
    fun `no sound at all goes with it too, on the catalogue volume should one be picked`() {
        oldChannel(sound = null)

        ensure(replacementOf(), groups = groups)

        val created = manager.getNotificationChannel("eew-important-v2.alarm")
        assertNull(created.sound)
        assertEquals(AudioAttributes.USAGE_ALARM, created.audioAttributes.usage)
        assertEquals(
            mapOf(
                "eew-important-v2" to AudioAttributes.USAGE_NOTIFICATION,
                "eew-important-v2.alarm" to AudioAttributes.USAGE_ALARM,
            ),
            call("usages", mapOf("ids" to listOf("eew-important-v2", "eew-important-v2.alarm"))).value,
        )
    }

    @Test
    fun `a channel with no file of its own gets the default of its new stream`() {
        // The mesh's message channel, on the alarm volume with the alarm's
        // default sound — which no user picked.
        oldChannel(
            id = "mesh_message",
            usage = AudioAttributes.USAGE_ALARM,
            sound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
        )

        ensure(
            replacementOf(
                old = "mesh_message",
                usage = AudioAttributes.USAGE_NOTIFICATION,
                sound = null,
                suffix = ".notify",
            ),
            groups = groups,
        )

        val created = manager.getNotificationChannel("mesh_message.notify")
        assertEquals(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION), created.sound)
        assertEquals(AudioAttributes.USAGE_NOTIFICATION, created.audioAttributes.usage)
    }

    @Test
    fun `a replacement whose old channel is gone is built from the catalogue`() {
        ensure(replacementOf(), groups = groups)

        val created = manager.getNotificationChannel("eew-important-v2.alarm")
        assertEquals(NotificationManager.IMPORTANCE_MAX, created.importance)
        assertEquals(AudioAttributes.USAGE_ALARM, created.audioAttributes.usage)
        assertArrayEquals(longArrayOf(0, 1000, 200), created.vibrationPattern)
        assertTrue(created.canBypassDnd())
        assertEquals("group_eew", created.group)
    }

    @Test
    fun `an existing replacement is never rebuilt from the old channel again`() {
        ensure(replacementOf(), groups = groups)
        oldChannel(importance = NotificationManager.IMPORTANCE_NONE)

        val result = ensure(replacementOf(), groups = groups)

        assertEquals(0, result.value)
        assertEquals(
            NotificationManager.IMPORTANCE_MAX,
            manager.getNotificationChannel("eew-important-v2.alarm").importance,
        )
    }

    @Test
    fun `usages refuses ids that are not strings`() {
        assertEquals("invalid_ids", call("usages", mapOf("ids" to listOf(""))).errorCode)
        assertEquals("invalid_ids", call("usages", emptyMap()).errorCode)
    }
}
