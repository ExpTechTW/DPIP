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
import kotlin.random.Random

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
        notifier = freshNotifier()
    }

    /**
     * A notifier over a store read from the preferences again: what a new
     * process — or the other engine — starts with.
     */
    private fun freshNotifier() = LiveUpdateNotifier(
        context = context,
        store = LiveUpdateStore(context) { clock },
        manager = manager,
        now = { clock },
        canPostPromoted = { promotable },
        handler = Handler(Looper.getMainLooper()),
    )

    private fun spec(
        key: String = "trem:1",
        ts: Long = TS,
        title: String = "緊急地震速報 #3",
        countdownUntil: Long? = NOW + 20_000,
        chipText: String? = null,
        expiresAt: Long = NOW + 30 * 60_000,
        timeoutAt: Long? = NOW + 200_000,
        metrics: LiveUpdateSpec.Metrics? = METRICS,
    ) = LiveUpdateSpec(
        key = key,
        ts = ts,
        title = title,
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
        timeoutAt = timeoutAt,
        ended = false,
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

    /**
     * The backstop for an end that never comes: each push sets it from its
     * own arrival, so a card the server keeps current never times out, and
     * one whose pushes stopped goes.
     */
    @Test
    fun removesItselfOnlyWhenNoPushMovesItOn() {
        assertEquals(200_000L, notifier.build(spec(timeoutAt = NOW + 200_000), NOW).timeoutAfter)

        notifier.post(spec(ts = TS, timeoutAt = NOW + 200_000))
        assertEquals(200_000L, posted()!!.timeoutAfter)
        // A keepalive a minute later: the same content, the timeout moved on.
        clock = NOW + 60_000
        notifier.post(spec(ts = TS + 60, timeoutAt = clock + 200_000))
        assertEquals(200_000L, posted()!!.timeoutAfter)
        // Not refused for being minutes past origin: the bound is the spec's.
        clock = NOW + 8 * 60_000
        assertEquals(
            LiveUpdateNotifier.Outcome.POSTED,
            notifier.post(spec(ts = TS + 480, timeoutAt = clock + 200_000)),
        )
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
        notifier.post(spec(key = "trem:1", ts = TS))
        notifier.post(spec(key = "trem:1", ts = TS + 1))
        notifier.post(spec(key = "cwa:1", ts = TS))

        assertEquals(2, shadowOf(manager).allNotifications.size)
        assertNotNull(posted("trem:1"))
        assertNotNull(posted("cwa:1"))
    }

    /**
     * An end, as the server sends one: 250 s after the last report, the
     * arrival long past, no timeout.
     */
    private fun end(ts: Long, key: String = "trem:1") =
        spec(key = key, ts = ts, countdownUntil = NOW - 1, timeoutAt = null).copy(ended = true)

    /** Whether [notification] is still the live, status-bar card. */
    private fun isLive(notification: Notification) =
        notification.flags and Notification.FLAG_ONGOING_EVENT != 0 ||
            notification.extras.getBoolean(LiveUpdateNotifier.EXTRA_REQUEST_PROMOTED_ONGOING)

    /**
     * §9.8 rule 6: on `e` the same card stays — same tag and id, its last
     * content — but leaves the status bar and never times out.
     */
    @Test
    fun anEndKeepsTheCardInTheShadeOutOfTheStatusBar() {
        notifier.post(spec(ts = TS))
        val live = posted()!!
        assertTrue(isLive(live))

        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(end(ts = TS + 250)))

        // One notification, the same one, replaced in place.
        assertEquals(1, shadowOf(manager).allNotifications.size)
        val ended = posted()!!
        assertFalse(isLive(ended))
        assertEquals(0L, ended.timeoutAfter)
        assertTrue(ended.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)
        assertEquals(LiveUpdateNotifier.CHANNEL_ID, ended.channelId)
        assertNotNull(ended.deleteIntent)
        assertEquals(
            live.extras.getCharSequence(Notification.EXTRA_TITLE).toString(),
            ended.extras.getCharSequence(Notification.EXTRA_TITLE).toString(),
        )
        // No chip without promotion: 抵達 leads the header, the count stopped.
        assertNull(ended.shortCriticalText)
        assertEquals("抵達 · TREM · 精度可用", ended.extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())
        assertFalse(ended.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertEquals(
            Notification.BigTextStyle::class.java.name,
            ended.extras.getString(Notification.EXTRA_TEMPLATE),
        )
    }

    /**
     * What production sends since 2026-12-01 (dpip cec9535, 0895bef), with
     * the process restarting between pushes as a terminated app's would: a
     * report counting down, the TREM final report as an update, the redraw at
     * the arrival, keepalives every 60 s, and `e` 250 s after the last
     * report. Live and silent throughout, the timeout always 200 s past the
     * latest push; at the end, kept out of the status bar, saying 抵達.
     */
    @Test
    fun theServersSequenceKeepsTheCardLiveThenKeepsItEnded() {
        val arrival = NOW + 20_000
        fun at(seconds: Int) = NOW + seconds * 1_000L
        fun update(seconds: Int, title: String = "緊急地震速報 #3") =
            spec(ts = TS + seconds, title = title, countdownUntil = arrival, timeoutAt = at(seconds) + 200_000)

        // The report, counting down.
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, freshNotifier().post(update(0)))
        assertTrue(isLive(posted()!!))
        assertTrue(posted()!!.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))

        // The final report is an update: still live, not ended.
        clock = at(10)
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, freshNotifier().post(update(10, "緊急地震速報 #6(最終)")))
        assertTrue(isLive(posted()!!))
        assertEquals(200_000L, posted()!!.timeoutAfter)

        // The arrival redraw (+2 s), then a keepalive every 60 s: 抵達, the
        // count stopped, the timeout moved on each time, only ever alerting once.
        for (seconds in listOf(22, 82, 142, 202)) {
            clock = at(seconds)
            assertEquals(LiveUpdateNotifier.Outcome.POSTED, freshNotifier().post(update(seconds, "緊急地震速報 #6(最終)")))
            val card = posted()!!
            assertTrue("at $seconds s", isLive(card))
            assertEquals("at $seconds s", "抵達", card.shortCriticalText)
            assertFalse(card.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
            assertEquals(200_000L, card.timeoutAfter)
            assertTrue(card.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)
        }

        // `e`, 250 s after the last report.
        clock = at(260)
        val end = end(ts = TS + 260).copy(title = "緊急地震速報 #6(最終)", countdownUntil = arrival)
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, freshNotifier().post(end))
        val ended = posted()!!
        assertEquals(1, shadowOf(manager).allNotifications.size)
        assertFalse(isLive(ended))
        assertEquals(0L, ended.timeoutAfter)
        assertEquals("緊急地震速報 #6(最終)", ended.extras.getCharSequence(Notification.EXTRA_TITLE).toString())
        assertEquals("抵達 · TREM · 精度可用", ended.extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())

        // A keepalive that lost the race arrives after it: dropped.
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, freshNotifier().post(update(202)))
        assertFalse(isLive(posted()!!))
    }

    /** An end before the arrival still counts down, then says 抵達 there. */
    @Test
    fun anEndBeforeTheArrivalCountsDownThenSaysArrived() {
        notifier.post(end(ts = TS).copy(countdownUntil = NOW + 20_000))
        assertTrue(posted()!!.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertEquals("TREM · 精度可用", posted()!!.extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())

        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))

        val arrived = posted()!!
        assertFalse(arrived.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertEquals("抵達 · TREM · 精度可用", arrived.extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())
        assertFalse(isLive(arrived))
    }

    /** Any draw after the arrival — a server redraw, a keepalive — says 抵達. */
    @Test
    fun aPushAfterTheArrivalSaysArrivedWithTheCountStopped() {
        clock = NOW + 30_000
        notifier.post(spec(ts = TS, countdownUntil = NOW + 20_000, timeoutAt = clock + 200_000))
        val live = posted()!!
        assertEquals("抵達", live.shortCriticalText)
        assertFalse(live.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertTrue(isLive(live))
    }

    /** §5: a `u` sent before the end arrives after it, in any process. */
    @Test
    fun aLateUpdateNeverRevivesAnEndedCard() {
        notifier.post(spec(ts = TS, countdownUntil = NOW + 20_000))
        notifier.post(end(ts = TS + 250))

        val restarted = freshNotifier()
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, restarted.post(spec(ts = TS + 60)))
        assertFalse(isLive(posted()!!))
        // Nor does the first card's arrival redraw, still pending in this one.
        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))
        assertFalse(isLive(posted()!!))
        assertEquals(0L, posted()!!.timeoutAfter)
    }

    /** A card swiped away while live stays gone: no later `u`, nor its `e`. */
    @Test
    fun aCardSwipedAwayWhileLiveStaysGone() {
        notifier.post(spec(ts = TS))
        LiveUpdateDismissReceiver().onReceive(
            context,
            android.content.Intent(LiveUpdateDismissReceiver.ACTION_DISMISSED)
                .putExtra(LiveUpdateDismissReceiver.EXTRA_KEY, "trem:1"),
        )
        manager.cancelAll()

        val restarted = freshNotifier()
        assertEquals(LiveUpdateNotifier.Outcome.DISMISSED, restarted.post(spec(ts = TS + 60)))
        assertEquals(LiveUpdateNotifier.Outcome.DISMISSED, restarted.post(end(ts = TS + 250)))
        assertNull(posted())
    }

    /** An ended card swiped away does not come back with a repeated end. */
    @Test
    fun anEndedCardSwipedAwayStaysGone() {
        notifier.post(end(ts = TS))
        notifier.dismissed("trem:1")
        manager.cancelAll()

        assertEquals(LiveUpdateNotifier.Outcome.DISMISSED, freshNotifier().post(end(ts = TS + 1)))
        assertNull(posted())
    }

    @Test
    fun dropsAnUpdateOlderThanOneAppliedInAnotherProcess() {
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(ts = TS + 10)))

        val restarted = freshNotifier()
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, restarted.post(spec(ts = TS + 5)))
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, restarted.post(spec(ts = TS + 11)))
    }

    @Test
    fun theSamePushTwiceIsDroppedTheSecondTime() {
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(ts = TS)))

        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, notifier.post(spec(ts = TS)))
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, freshNotifier().post(spec(ts = TS)))
    }

    @Test
    fun anUpdateSentBeforeTheEndStaysDroppedAfterIt() {
        notifier.post(spec(ts = TS))
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(end(ts = TS + 20)))

        val restarted = freshNotifier()
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, restarted.post(spec(ts = TS + 10)))
        assertFalse(isLive(posted()!!))
    }

    @Test
    fun aRestartSentAfterTheEndIsDrawn() {
        notifier.post(spec(ts = TS))
        notifier.post(end(ts = TS + 20))

        val restarted = freshNotifier()
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, restarted.post(spec(ts = TS + 30)))
        assertTrue(isLive(posted()!!))
    }

    @Test
    fun eachEventKeepsItsOwnOrder() {
        notifier.post(spec(key = "trem:1", ts = TS + 50))
        notifier.post(end(key = "cwa:1", ts = TS + 50))

        val restarted = freshNotifier()
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, restarted.post(spec(key = "trem:2", ts = TS)))
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, restarted.post(spec(key = "cwa:2", ts = TS)))
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, restarted.post(spec(key = "trem:1", ts = TS + 49)))
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, restarted.post(spec(key = "cwa:1", ts = TS + 49)))
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, restarted.post(spec(key = "trem:1", ts = TS + 51)))
    }

    /**
     * The server's rehearsal criteria, applied in arrival order: an event's
     * screen ends on the newest push sent, and once its end is applied nothing
     * of that event is drawn again. Each run shuffles the arrival of five
     * updates and the end of one event among four updates of a second, and
     * replaces the notifier — a new process — at a different point, or not
     * at all. The clock moves a second per arrival, so the arrival redraws a
     * countdown schedules fire in between.
     */
    @Test
    fun inAnyArrivalOrderTheScreenEndsOnTheNewestAndNothingFollowsTheEnd() {
        repeat(120) { run ->
            val ended = "trem:a$run"
            val live = "cwa:b$run"
            val endTs = TS + 6
            val pushes = (1..5).map { ended to TS + it } + (ended to endTs) +
                (2..5).map { live to TS + it }
            val arrivals = pushes.shuffled(Random(run))
            val reloadAt = run % (arrivals.size + 1)

            clock = NOW
            var current = freshNotifier()
            val applied = mutableMapOf<String, Long>()
            arrivals.forEachIndexed { index, (key, ts) ->
                if (index == reloadAt) current = freshNotifier()
                val title = "$key ts $ts"
                val push = if (key == ended && ts == endTs) {
                    end(key = key, ts = ts).copy(title = title, expiresAt = NOW + 240_000)
                } else {
                    spec(key = key, ts = ts, title = title, countdownUntil = clock + 1_500)
                }
                val outcome = current.post(push)

                // Applied only when newer than everything of its event so far:
                // after the end, nothing of that event is.
                val newest = ts > (applied[key] ?: Long.MIN_VALUE)
                val at = "run $run, arrival $index ($title)"
                assertEquals(
                    at,
                    if (newest) LiveUpdateNotifier.Outcome.POSTED else LiveUpdateNotifier.Outcome.OUTDATED,
                    outcome,
                )
                if (newest) applied[key] = ts
                // After each arrival, and the redraws that come due before the
                // next: on screen is always the newest push to have arrived.
                clock += 1_000
                shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
                for ((other, newestTs) in applied) {
                    assertEquals(at, "$other ts $newestTs", titleOf(other))
                }
            }

            // Every redraw due, from either notifier: the end is still what
            // its event shows, and the live event its newest update.
            clock += 30_000
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(30))
            assertEquals("run $run", "$ended ts $endTs", titleOf(ended))
            assertEquals("run $run", "$live ts ${TS + 5}", titleOf(live))
        }
    }

    private fun titleOf(key: String): String? =
        posted(key)?.extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString()

    @Test
    fun theOrderIsForgottenOnlyAfterTheRetention() {
        notifier.post(spec(key = "trem:1", ts = TS + 50))

        clock = NOW + LiveUpdateStore.RETENTION_MS - 1
        freshNotifier().post(spec(key = "trem:2", ts = TS, expiresAt = clock + 240_000))
        assertEquals(TS + 50, LiveUpdateStore(context) { clock }.lastApplied("trem:1"))

        clock = NOW + LiveUpdateStore.RETENTION_MS + 1
        freshNotifier().post(spec(key = "trem:3", ts = TS, expiresAt = clock + 240_000))
        assertNull(LiveUpdateStore(context) { clock }.lastApplied("trem:1"))
    }

    @Test
    fun neverBringsBackOneTheUserSwipedAway() {
        notifier.post(spec(ts = TS))
        notifier.dismissed("trem:1")
        manager.cancelAll()

        assertEquals(LiveUpdateNotifier.Outcome.DISMISSED, notifier.post(spec(ts = TS + 1)))
        assertEquals(LiveUpdateNotifier.Outcome.DISMISSED, freshNotifier().post(spec(ts = TS + 2)))
        assertNull(posted())
        // Another event is not affected.
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(key = "trem:2")))
    }

    @Test
    fun theDismissalSurvivesTheProcess() {
        notifier.post(spec(ts = TS))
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

    /**
     * Turning off "these notifications" on a posted Live Update blocks its
     * channel. That has to count as off — for the post, and for the capability
     * reported to the backend — or the pushes keep coming to a channel that
     * shows nothing.
     */
    @Test
    fun aBlockedChannelIsOff() {
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(ts = TS)))
        manager.createNotificationChannel(
            android.app.NotificationChannel(
                LiveUpdateNotifier.CHANNEL_ID,
                "地震速報即時動態",
                NotificationManager.IMPORTANCE_NONE,
            ),
        )

        assertEquals(LiveUpdateNotifier.Outcome.DISABLED, notifier.availability())
        assertEquals(LiveUpdateNotifier.Outcome.DISABLED, notifier.post(spec(ts = TS + 1)))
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
        notifier.post(spec(ts = TS, countdownUntil = NOW + 20_000))
        notifier.post(spec(ts = TS + 1, countdownUntil = null, chipText = "取消"))

        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))

        assertEquals("取消", posted()!!.shortCriticalText)
    }

    @Test
    fun aNewerPushInTheOtherEngineStopsTheRedraw() {
        notifier.post(spec(ts = TS, countdownUntil = NOW + 20_000))
        freshNotifier().post(spec(ts = TS + 1, countdownUntil = null, chipText = "取消"))

        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))

        assertEquals("取消", posted()!!.shortCriticalText)
    }

    @Test
    fun cancelTakesItDownAtOnceAndForgetsNothing() {
        notifier.post(spec(ts = TS, countdownUntil = NOW + 20_000))
        notifier.cancel("trem:1")
        assertNull(posted())

        // The arrival redraw went with it.
        clock = NOW + 20_000
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(20))
        assertNull(posted())

        // The event's order is kept: an older push still stays out.
        assertEquals(LiveUpdateNotifier.Outcome.OUTDATED, notifier.post(spec(ts = TS)))
        assertEquals(LiveUpdateNotifier.Outcome.POSTED, notifier.post(spec(ts = TS + 1)))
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

        /** A push's `ts`, unix seconds. */
        const val TS = 1_785_069_392L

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
