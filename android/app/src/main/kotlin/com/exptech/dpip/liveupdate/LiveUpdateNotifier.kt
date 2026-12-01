package com.exptech.dpip.liveupdate

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import android.util.Log
import androidx.annotation.RequiresApi
import com.exptech.dpip.R

/**
 * Posts the Android 16 Live Update for an earthquake early warning — a
 * promoted ongoing notification **beside** the ordinary alert, never in its
 * place.
 *
 * It is silent: its own channel has no sound or vibration and every report
 * sets `setOnlyAlertOnce`, because the alert next to it already made the noise.
 * Each source and event is one notification — later pushes replace it, and a
 * push whose `ts` is not after the last one applied for its event is dropped
 * ([LiveUpdateStore]). One the user swiped away stays away for the rest of its
 * event.
 *
 * When the event ends (`e`) the card stays: the same notification, its last
 * content, no longer ongoing or promoted — so it leaves the status bar — and
 * with no timeout, until the user swipes it away. A live card times out only
 * if pushes stop coming ([LiveUpdateSpec.timeoutAt]); the server keeps it
 * current until its end.
 *
 * Android's rules for a promoted notification, all of which [build] keeps:
 * BigTextStyle, ongoing, a content title, the promotion request, no
 * `setColorized` and no custom views — and the app must declare
 * `POST_PROMOTED_NOTIFICATIONS`. Nothing is posted below Android 16, or when
 * the user has turned off promotion for the app, its notifications, or the
 * Live Update's own channel.
 *
 * Android 17 lays a promoted one out with MetricStyle instead
 * ([LiveUpdateLayout], [LiveUpdateMetricStyle]); everything else keeps the
 * BigTextStyle layout.
 *
 * Every instant in the [LiveUpdateSpec] is already on the device clock. The
 * one thing decided here is when the countdown has ended: at that moment the
 * same report is drawn again with `抵達` in the chip. That redraw runs in this
 * process; if the process is gone by then, the count runs on past zero until
 * the next push — the server sends a redraw at the arrival and a keepalive
 * every 60 s while the event lasts — and any draw after the arrival says
 * `抵達` with the count stopped.
 */
class LiveUpdateNotifier internal constructor(
    private val context: Context,
    private val store: LiveUpdateStore,
    private val manager: NotificationManager,
    private val now: () -> Long,
    private val canPostPromoted: () -> Boolean,
    private val handler: Handler,
) {
    /** What became of a [post], as the Dart side reads it. */
    enum class Outcome(val wire: String) {
        POSTED("posted"),

        /** Below Android 16. */
        UNSUPPORTED("unsupported"),

        /**
         * Notifications are off for the app, or the user blocked the Live
         * Update's own channel — long-pressing one and turning it off does
         * exactly that.
         */
        DISABLED("disabled"),

        /** The user turned off promoted notifications for the app. */
        NOT_PROMOTABLE("notPromotable"),

        /** The user swiped this event's Live Update away. */
        DISMISSED("dismissed"),

        /** A push of the same event with a later or equal `ts` was already applied. */
        OUTDATED("outdated"),

        /** The push is for an earthquake too old to be about anything still going. */
        EXPIRED("expired"),
    }

    /** The newest spec per key, for the redraw when its countdown ends. */
    private val latest = mutableMapOf<String, LiveUpdateSpec>()

    /**
     * Whether a Live Update could be posted at all right now — and so what the
     * app reports to the backend (`LiveUpdateRegistration`): every switch the
     * user can turn it off with counts, the channel's included.
     */
    fun availability(): Outcome = when {
        Build.VERSION.SDK_INT < MIN_SDK -> Outcome.UNSUPPORTED
        !manager.areNotificationsEnabled() || channelBlocked() -> Outcome.DISABLED
        !canPostPromoted() -> Outcome.NOT_PROMOTABLE
        else -> Outcome.POSTED
    }

    /**
     * The user turned the Live Update's channel off. It exists once one has
     * been posted; before that there is nothing to block.
     */
    private fun channelBlocked(): Boolean =
        manager.getNotificationChannel(CHANNEL_ID)?.importance == NotificationManager.IMPORTANCE_NONE

    fun post(spec: LiveUpdateSpec): Outcome {
        if (Build.VERSION.SDK_INT < MIN_SDK) return Outcome.UNSUPPORTED
        val now = now()
        refusal(spec, now)?.let { return it }
        if (!store.accept(spec.key, spec.ts)) {
            Log.i(LOG_TAG, "${spec.key}: dropped ts ${spec.ts}, already applied ${store.lastApplied(spec.key)}")
            return Outcome.OUTDATED
        }
        draw(spec, now)
        return Outcome.POSTED
    }

    /** Why [spec] cannot be drawn whatever its `ts`; null when it can. */
    private fun refusal(spec: LiveUpdateSpec, now: Long): Outcome? {
        val available = availability()
        return when {
            available != Outcome.POSTED -> available
            spec.expiresAt <= now -> Outcome.EXPIRED
            store.isDismissed(spec.key) -> Outcome.DISMISSED
            else -> null
        }
    }

    @RequiresApi(MIN_SDK)
    private fun draw(spec: LiveUpdateSpec, now: Long) {
        ensureChannel(spec)
        manager.notify(TAG, notificationId(spec.key), build(spec, now))
        scheduleArrival(spec, now)
    }

    /**
     * Takes [key]'s notification down now, with its pending redraw. The
     * store is left alone: the event's last `ts` and any dismissal still
     * hold, so this cannot let an older push back in.
     */
    fun cancel(key: String) {
        latest.remove(key)
        handler.removeCallbacksAndMessages(key)
        manager.cancel(TAG, notificationId(key))
    }

    /** The user swiped [key] away: record it and drop its pending redraw. */
    fun dismissed(key: String) {
        store.markDismissed(key)
        latest.remove(key)
        handler.removeCallbacksAndMessages(key)
    }

    @RequiresApi(MIN_SDK)
    private fun scheduleArrival(spec: LiveUpdateSpec, now: Long) {
        latest[spec.key] = spec
        handler.removeCallbacksAndMessages(spec.key)
        val until = spec.countdownUntil ?: return
        if (spec.chipText != null || until <= now) return
        handler.postDelayed({
            // The same push drawn again, so not through post(): its `ts` is
            // already applied. Only while it is still the last one applied,
            // and still neither swiped away nor over.
            if (latest[spec.key] !== spec || store.lastApplied(spec.key) != spec.ts) {
                return@postDelayed
            }
            val at = now()
            if (refusal(spec, at) == null) draw(spec, at)
        }, spec.key, until - now)
    }

    @RequiresApi(MIN_SDK)
    private fun ensureChannel(spec: LiveUpdateSpec) {
        // Creating an existing channel only updates its name and description,
        // which is how a language change reaches it. Sound, vibration and
        // importance stay whatever the user has made them.
        val channel = NotificationChannel(
            CHANNEL_ID,
            spec.channelName,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = spec.channelDescription
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    /**
     * The card for [spec] at [now]. Live, it is the promoted ongoing
     * notification. Once its event has ended ([LiveUpdateSpec.ended]) it is
     * the same notification — same tag, id, channel and content — replaced
     * by one that is neither ongoing nor promoted, so it leaves the status
     * bar and the user can swipe it away, and that has no timeout: it stays
     * until they do. Both alert only once; the channel is silent anyway.
     */
    @RequiresApi(MIN_SDK)
    internal fun build(spec: LiveUpdateSpec, now: Long): Notification {
        val builder = Notification.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_name)
            .setContentTitle(spec.title)
            .setColor(spec.accent)
            .setOngoing(!spec.ended)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(openApp())
            .setDeleteIntent(LiveUpdateDismissReceiver.intent(context, spec.key))
        if (!spec.ended) {
            // Notification.Builder#setRequestPromotedOngoing arrives in API
            // 36.1; on 36 the request is this extra, which is exactly what
            // that setter and NotificationCompat's write.
            builder.addExtras(Bundle().apply { putBoolean(EXTRA_REQUEST_PROMOTED_ONGOING, true) })
            spec.timeoutAt?.let { builder.setTimeoutAfter((it - now).coerceAtLeast(1)) }
        }

        val metrics = spec.metrics
        val layout = LiveUpdateLayout.choose(
            Build.VERSION.SDK_INT,
            !spec.ended && canPostPromoted(),
            metrics != null,
        )
        if (Build.VERSION.SDK_INT >= LiveUpdateLayout.METRIC_SDK &&
            layout == LiveUpdateLayout.Kind.METRICS &&
            metrics != null
        ) {
            LiveUpdateMetricStyle.apply(builder, metrics, now)
        } else {
            bigTextLayout(builder, spec, now)
        }
        return builder.build()
    }

    /**
     * Android 16, and any Android 17 notification that will not be promoted:
     * the header, the four-line text (two for CWA), the intensity block, and
     * the chip from the chronometer or the short critical text.
     *
     * An ended card has no chip — only a promoted notification shows one — so
     * the chip's word (`抵達`, `取消`, `未提供`) leads its header instead. Before
     * the arrival both count down in the header, and the redraw at the
     * arrival, or any push after it, stops the count and says `抵達`.
     */
    @RequiresApi(MIN_SDK)
    private fun bigTextLayout(builder: Notification.Builder, spec: LiveUpdateSpec, now: Long) {
        builder.setContentText(spec.lines.first())
            .setStyle(Notification.BigTextStyle().bigText(bigText(spec)))
            .setLargeIcon(Icon.createWithBitmap(LiveUpdateIcon.draw(spec.tile, iconSize())))

        val until = spec.countdownUntil
        val chip = when {
            spec.chipText != null -> spec.chipText
            until != null && until > now -> null
            else -> spec.arrivedText
        }
        if (chip == null) {
            builder.setWhen(until!!)
                .setShowWhen(true)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        } else {
            builder.setShowWhen(false)
            if (!spec.ended) builder.setShortCriticalText(chip)
        }
        builder.setSubText(
            if (spec.ended && chip != null) "$chip$HEADER_SEPARATOR${spec.subText}" else spec.subText,
        )
    }

    /** The lines as sent — four for TREM, two for CWA; the second bold, its ■ in the maximum estimate's colour. */
    private fun bigText(spec: LiveUpdateSpec): CharSequence {
        val text = SpannableStringBuilder()
        spec.lines.forEachIndexed { index, line ->
            if (index > 0) text.append('\n')
            val start = text.length
            text.append(line)
            if (index == 1) {
                text.setSpan(
                    StyleSpan(Typeface.BOLD),
                    start,
                    text.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
                val marker = line.indexOf(LiveUpdateSpec.MAX_MARKER)
                if (marker >= 0) {
                    text.setSpan(
                        ForegroundColorSpan(spec.maxMarkerColor),
                        start + marker,
                        start + marker + 1,
                        Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                    )
                }
            }
        }
        return text
    }

    private fun iconSize(): Int =
        context.resources.getDimensionPixelSize(android.R.dimen.notification_large_icon_width)

    private fun openApp(): PendingIntent? {
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: return null
        launch.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
        return PendingIntent.getActivity(
            context,
            0,
            launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    companion object {
        /** Android 16, where promoted notifications begin. */
        const val MIN_SDK = 36

        const val CHANNEL_ID = "eew_live_update"

        /**
         * Every Live Update is posted under this tag, so its id can never
         * collide with — and replace — a notification awesome_notifications
         * posted, whatever the two ids are.
         */
        const val TAG = "dpip.live_update"

        /** Between the chip's word and the rest of an ended card's header. */
        private const val HEADER_SEPARATOR = " · "

        private const val LOG_TAG = "LiveUpdate"

        const val EXTRA_REQUEST_PROMOTED_ONGOING = "android.requestPromotedOngoing"

        // Holds the application context only (see [shared]), which lives as
        // long as the process does.
        @SuppressLint("StaticFieldLeak")
        @Volatile
        private var shared: LiveUpdateNotifier? = null

        /**
         * The process's one notifier. Every engine's channel posts through it,
         * so a redraw scheduled from one engine sees the report another posted.
         */
        fun shared(context: Context): LiveUpdateNotifier =
            shared ?: synchronized(this) {
                shared ?: create(context.applicationContext).also { shared = it }
            }

        /** Forgets [shared], so a test's notifier is built on that test's context. */
        internal fun resetForTest() {
            shared = null
        }

        private fun create(context: Context): LiveUpdateNotifier {
            val manager = context.getSystemService(NotificationManager::class.java)
            return LiveUpdateNotifier(
                context = context,
                store = LiveUpdateStore(context),
                manager = manager,
                now = System::currentTimeMillis,
                canPostPromoted = {
                    Build.VERSION.SDK_INT >= MIN_SDK && manager.canPostPromotedNotifications()
                },
                handler = Handler(Looper.getMainLooper()),
            )
        }

        /** A stable positive id per key: 32-bit FNV-1a over its UTF-8, masked. */
        fun notificationId(key: String): Int {
            var hash = 0x811C9DC5.toInt()
            for (byte in key.toByteArray(Charsets.UTF_8)) {
                hash = (hash xor (byte.toInt() and 0xFF)) * 0x01000193
            }
            return hash and 0x7FFFFFFF
        }
    }
}
