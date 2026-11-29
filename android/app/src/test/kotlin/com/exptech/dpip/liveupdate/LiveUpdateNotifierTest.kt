package com.exptech.dpip.liveupdate

import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.time.Duration

/**
 * The notification Android is handed, on Android 16.
 *
 * A builder that breaks one of the promotion rules does not fail: Android just
 * posts an ordinary notification with no chip. So each rule is asserted here.
 * Not through [Notification.hasPromotableCharacteristics], though: the Android
 * 16 runtime Robolectric ships predates the opt-in (`android.requestPromoted
 * Ongoing`, public from API 36.1) and still promotes only *colourised*
 * notifications — the opposite of what devices with the opt-in require.
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class LiveUpdateNotifierTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private lateinit var manager: NotificationManager
    private var clock = NOW
    private var promotable = true
    private lateinit var notifier: LiveUpdateNotifier

    @Before
    fun setUp() {
        LiveUpdateNotifier.resetForTest()
        context.getSharedPreferences(LiveUpdateStore.PREFS, Context.MODE_PRIVATE)
            .edit().clear().commit()
        manager = context.getSystemService(NotificationManager::class.java)
        notifier = LiveUpdateNotifier(
            context = context,
            store = LiveUpdateStore(context) { clock },
            manager = manager,
            now = { clock },
            canPostPromoted = { promotable },
            handler = Handler(Looper.getMainLooper()),
        )
    }

    private fun spec(
        key: String = "trem:1",
        serial: Int = 3,
        countdownUntil: Long? = NOW + 20_000,
        chipText: String? = null,
        expiresAt: Long = NOW + 240_000,
        metrics: LiveUpdateSpec.Metrics? = METRICS,
    ) = LiveUpdateSpec(
        key = key,
        serial = serial,
        title = "緊急地震速報 #3",
        subText = "TREM · 精度可用",
        lines = listOf(
            "臺東縣近海 · M6.2 · 20 km · 01:48:25",
            "所在地・即時 5弱 · ■ 最大預估 5弱",
            "因檢測到較大的加速度，故預估震度 5弱。",
            "最終結果應以氣象署發布之內容為準",
        ),
        accent = 0xFFFF0000.toInt(),
        maxMarkerColor = 0xFFFF9600.toInt(),
        tile = LiveUpdateSpec.Tile("5", "弱", 0xFFFF9600.toInt(), 0xFF000000.toInt(), true),
        countdownUntil = countdownUntil,
        arrivedText = "抵達",
        chipText = chipText,
        expiresAt = expiresAt,
        channelName = "地震速報即時動態",
        channelDescription = "silent",
        metrics = metrics,
    )

    private fun posted(key: String = "trem:1"): Notification? =
        shadowOf(manager).getNotification(LiveUpdateNotifier.TAG, LiveUpdateNotifier.notificationId(key))

    @Test
    fun meetsEveryRuleAndroidPromotesBy() {
        val notification = notifier.build(spec(), NOW)

        assertTrue(notification.extras.getBoolean(LiveUpdateNotifier.EXTRA_REQUEST_PROMOTED_ONGOING))
        assertTrue(notification.flags and Notification.FLAG_ONGOING_EVENT != 0)
        assertTrue(notification.extras.getCharSequence(Notification.EXTRA_TITLE)!!.isNotEmpty())
        assertEquals(
            Notification.BigTextStyle::class.java.name,
            notification.extras.getString(Notification.EXTRA_TEMPLATE),
        )
        assertFalse(notification.extras.getBoolean(Notification.EXTRA_COLORIZED))
        assertNull(notification.contentView)
        assertNull(notification.bigContentView)
        assertTrue(notification.flags and Notification.FLAG_GROUP_SUMMARY == 0)
        assertTrue(notification.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)
        assertEquals(LiveUpdateNotifier.CHANNEL_ID, notification.channelId)
    }

    @Test
    fun drawsTheDecidedWordsInTheirPlaces() {
        val notification = notifier.build(spec(), NOW)
        val extras = notification.extras

        assertEquals("緊急地震速報 #3", extras.getCharSequence(Notification.EXTRA_TITLE).toString())
        assertEquals("TREM · 精度可用", extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())
        assertEquals(
            "臺東縣近海 · M6.2 · 20 km · 01:48:25",
            extras.getCharSequence(Notification.EXTRA_TEXT).toString(),
        )
        assertEquals(
            spec().lines.joinToString("\n"),
            extras.getCharSequence(Notification.EXTRA_BIG_TEXT).toString(),
        )
        assertEquals(0xFFFF0000.toInt(), notification.color)
        assertNotNull(notification.getLargeIcon())
        assertNotNull(notification.deleteIntent)
        assertEquals(Notification.VISIBILITY_PUBLIC, notification.visibility)
    }

    @Test
    fun boldsTheLocalLineAndColoursItsMarker() {
        val big = notifier.build(spec(), NOW).extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
        val spanned = big as Spanned
        val lineStart = big.indexOf('\n') + 1
        val lineEnd = big.indexOf('\n', lineStart)

        val bold = spanned.getSpans(0, big.length, StyleSpan::class.java).single()
        assertEquals(Typeface.BOLD, bold.style)
        assertEquals(lineStart, spanned.getSpanStart(bold))
        assertEquals(lineEnd, spanned.getSpanEnd(bold))

        val colour = spanned.getSpans(0, big.length, ForegroundColorSpan::class.java).single()
        assertEquals(0xFFFF9600.toInt(), colour.foregroundColor)
        assertEquals('■', big[spanned.getSpanStart(colour)])
    }

    @Test
    fun drawsCwasTwoLinesTheSameWay() {
        val cwa = spec().copy(
            key = "cwa:1",
            lines = listOf(
                "花蓮縣近海 · M6.6 · 10 km · 01:48:25",
                "所在地預估 6弱 · ■ 最大預估 5弱",
            ),
        )
        val big = notifier.build(cwa, NOW).extras.getCharSequence(Notification.EXTRA_BIG_TEXT)

        assertEquals(cwa.lines.joinToString("\n"), big.toString())
        val spanned = big as Spanned
        assertEquals(
            big.indexOf('\n') + 1,
            spanned.getSpanStart(spanned.getSpans(0, big.length, StyleSpan::class.java).single()),
        )
    }

    /**
     * The Android 17 layout is sent with every report; below API 37 it is
     * ignored and the four-line layout is drawn exactly as before.
     */
    @Test
    fun belowAndroid17TheMetricsAreIgnored() {
        val notification = notifier.build(spec(metrics = METRICS), NOW)

        assertEquals(
            Notification.BigTextStyle::class.java.name,
            notification.extras.getString(Notification.EXTRA_TEMPLATE),
        )
        assertEquals("TREM · 精度可用", notification.extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())
        assertNotNull(notification.getLargeIcon())
    }

    @Test
    fun countsDownToTheArrivalInTheChip() {
        val notification = notifier.build(spec(), NOW)

        assertEquals(NOW + 20_000, notification.`when`)
        assertTrue(notification.extras.getBoolean(Notification.EXTRA_SHOW_WHEN))
        assertTrue(notification.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertTrue(notification.extras.getBoolean(Notification.EXTRA_CHRONOMETER_COUNT_DOWN))
        assertNull(notification.shortCriticalText)
    }

    @Test
    fun readsArrivedOnceTheCountdownHasEnded() {
        val notification = notifier.build(spec(countdownUntil = NOW - 1), NOW)

        assertEquals("抵達", notification.shortCriticalText)
        assertFalse(notification.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertFalse(notification.extras.getBoolean(Notification.EXTRA_SHOW_WHEN))
    }

    @Test
    fun aFixedChipReplacesTheCountdown() {
        val notification = notifier.build(spec(countdownUntil = null, chipText = "取消"), NOW)

        assertEquals("取消", notification.shortCriticalText)
        assertFalse(notification.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
    }

    @Test
    fun removesItselfWhenTheEventIsOver() {
        assertEquals(5_000L, notifier.build(spec(expiresAt = NOW + 5_000), NOW).timeoutAfter)
    }

    @Test
    fun postsBesideEverythingElseOnASilentChannel() {
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec()))

        assertNotNull(posted())
        val channel = manager.getNotificationChannel(LiveUpdateNotifier.CHANNEL_ID)
        assertNull(channel.sound)
        assertFalse(channel.shouldVibrate())
        assertEquals(NotificationManager.IMPORTANCE_DEFAULT, channel.importance)
        assertEquals("地震速報即時動態", channel.name)
    }

    @Test
    fun theSameEventReplacesItsNotificationAndSourcesStayApart() {
        notifier.post(spec(key = "trem:1", serial = 1))
        notifier.post(spec(key = "trem:1", serial = 2))
        notifier.post(spec(key = "cwa:1", serial = 1))

        assertEquals(2, shadowOf(manager).allNotifications.size)
        assertNotNull(posted("trem:1"))
        assertNotNull(posted("cwa:1"))
    }

    @Test
    fun refusesAReportOlderThanOneAlreadyDrawn() {
        notifier.post(spec(serial = 4))

        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, notifier.post(spec(serial = 3)))
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(serial = 4)))
    }

    @Test
    fun neverBringsBackOneTheUserSwipedAway() {
        notifier.post(spec(serial = 1))
        notifier.dismissed("trem:1")
        manager.cancelAll()

        assertEquals(LiveUpdateNotifier.Outcome.DISMISSED, notifier.post(spec(serial = 2)))
        assertNull(posted())
        // Another event is not affected.
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(key = "trem:2")))
    }

    @Test
    fun theDismissalSurvivesTheProcess() {
        notifier.post(spec(serial = 1))
        LiveUpdateDismissReceiver().onReceive(
            context,
            android.content.Intent(LiveUpdateDismissReceiver.ACTION_DISMISSED)
                .putExtra(LiveUpdateDismissReceiver.EXTRA_KEY, "trem:1"),
        )

        assertTrue(LiveUpdateStore(context) { clock }.isDismissed("trem:1"))
    }

    @Test
    fun anEventAlreadyOverIsNotDrawn() {
        assertEquals(LiveUpdateNotifier.Outcome.EXPIRED, notifier.post(spec(expiresAt = NOW)))
        assertNull(posted())
    }

    /**
     * The capability the app reports to the notify backend
     * (`LiveUpdateRegistration`): 1 only while promotion is allowed and
     * notifications are on; either off is 0. Read through `availability`.
     */
    @Test
    fun capableOnlyWhilePromotedAndAllowed() {
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.availability())

        promotable = false
        assertEquals(LiveUpdateNotifier.Outcome.NOT_PROMOTABLE, notifier.availability())

        promotable = true
        shadowOf(manager).setNotificationsEnabled(false)
        assertEquals(LiveUpdateNotifier.Outcome.DISABLED, notifier.availability())
    }

    @Test
    fun nothingWhenPromotionIsOff() {
        promotable = false

        assertEquals(LiveUpdateNotifier.Outcome.NOT_PROMOTABLE, notifier.post(spec()))
        assertEquals(LiveUpdateNotifier.Outcome.NOT_PROMOTABLE, notifier.availability())
        assertNull(posted())
    }

    @Test
    fun nothingWhenNotificationsAreOff() {
        shadowOf(manager).setNotificationsEnabled(false)

        assertEquals(LiveUpdateNotifier.Outcome.DISABLED, notifier.post(spec()))
        assertNull(posted())
    }

    @Test
    fun redrawsWithArrivedWhenTheCountdownEnds() {
        notifier.post(spec(countdownUntil = NOW + 20_000))
        assertNull(posted()!!.shortCriticalText)

        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))

        assertEquals("抵達", posted()!!.shortCriticalText)
    }

    @Test
    fun aNewerReportCancelsTheOldRedraw() {
        notifier.post(spec(serial = 1, countdownUntil = NOW + 20_000))
        notifier.post(spec(serial = 2, countdownUntil = null, chipText = "取消"))

        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))

        assertEquals("取消", posted()!!.shortCriticalText)
    }

    @Test
    fun aSwipeCancelsThePendingRedraw() {
        notifier.post(spec(countdownUntil = NOW + 20_000))
        notifier.dismissed("trem:1")
        manager.cancelAll()

        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))

        assertNull(posted())
    }

    @Test
    fun idsAreStablePerKey() {
        assertEquals(
            LiveUpdateNotifier.notificationId("trem:1785069391"),
            LiveUpdateNotifier.notificationId("trem:1785069391"),
        )
        assertTrue(LiveUpdateNotifier.notificationId("cwa:1") >= 0)
        assertTrue(
            LiveUpdateNotifier.notificationId("cwa:1") != LiveUpdateNotifier.notificationId("trem:1"),
        )
    }

    companion object {
        const val NOW = 1_785_069_391_000L

        val METRICS = LiveUpdateSpec.Metrics(
            subText = "TREM · 精度可用 · 臺東縣近海 M6.2",
            items = listOf(
                LiveUpdateSpec.Metric("所在地・即時", "5弱", null, null),
                LiveUpdateSpec.Metric("抵達", null, NOW + 20_000, "抵達"),
                LiveUpdateSpec.Metric("最大預估", "5弱", null, null),
            ),
            critical = 1,
        )
    }
}

/** Below Android 16 nothing is posted, and nothing on the way there throws. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class LiveUpdateNotifierBeforeAndroid16Test {
    @Test
    fun isUnsupported() {
        LiveUpdateNotifier.resetForTest()
        val context: Context = ApplicationProvider.getApplicationContext()
        val notifier = LiveUpdateNotifier.shared(context)
        val spec = LiveUpdateSpec.fromArguments(LiveUpdateSpecTest.arguments())!!

        assertEquals(LiveUpdateNotifier.Outcome.UNSUPPORTED, notifier.availability())
        assertEquals(LiveUpdateNotifier.Outcome.UNSUPPORTED, notifier.post(spec))
        val manager = context.getSystemService(NotificationManager::class.java)
        assertTrue(shadowOf(manager).allNotifications.isEmpty())
    }
}
