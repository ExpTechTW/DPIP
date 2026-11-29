package com.exptech.dpip.liveupdate

import android.os.Build

/**
 * Which layout a Live Update is drawn in, and what each Android 17 metric
 * shows at a given moment — decided here, in plain Kotlin, so it is testable
 * without an Android 17 runtime; [LiveUpdateMetricStyle] only maps the answer
 * onto the platform types.
 */
object LiveUpdateLayout {
    /** Android 17 (API 37), where `Notification.MetricStyle` begins. */
    const val METRIC_SDK = Build.VERSION_CODES.CINNAMON_BUN

    enum class Kind {
        /** Title, a header and three labelled metrics (Android 17+). */
        METRICS,

        /** Title, a header and the four-line text with the intensity block. */
        BIG_TEXT,
    }

    /**
     * MetricStyle only on Android 17+, only when the notification will be
     * promoted, and only when the Dart side sent the layout. Unpromoted, the
     * platform collapses MetricStyle into one line of bare values without
     * labels or units — 「5弱 · 0:08 · 5弱」 — which would not say which
     * intensity is the local one and which the maximum, so everything else
     * keeps the four-line text.
     */
    fun choose(sdkInt: Int, promotable: Boolean, hasMetrics: Boolean): Kind =
        if (sdkInt >= METRIC_SDK && promotable && hasMetrics) Kind.METRICS else Kind.BIG_TEXT

    /** What one metric shows at a moment. */
    sealed class Value {
        data class Text(val text: String) : Value()

        /** A countdown to [until] (device clock). */
        data class Countdown(val until: Long) : Value()
    }

    /**
     * [metric] at [now]: the countdown while its instant is ahead, then the
     * fixed arrived text — the same switch the four-line chip makes, at the
     * same instant (the notifier redraws the report there).
     */
    fun valueOf(metric: LiveUpdateSpec.Metric, now: Long): Value {
        val until = metric.countdownUntil
        val arrived = metric.arrivedText
        return when {
            until != null && arrived != null && until > now -> Value.Countdown(until)
            until != null && arrived != null -> Value.Text(arrived)
            else -> Value.Text(metric.text.orEmpty())
        }
    }
}
