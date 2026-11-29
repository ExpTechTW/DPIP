package com.exptech.dpip.liveupdate

import android.app.Notification
import androidx.annotation.RequiresApi
import java.time.Instant

/**
 * The Android 17 Live Update layout, mapped onto `Notification.MetricStyle`.
 *
 * A thin mapping on purpose: what the metrics say and which one is critical
 * is decided in Dart (`LiveUpdateMetrics`) and what a value shows at a moment
 * in [LiveUpdateLayout]; this only builds the platform objects. A countdown is
 * a `TimeDifference` timer to the arrival, in chronometer form (`0:08`); once
 * the arrival has passed it is the fixed text 「抵達」 — the notifier redraws
 * the report at that instant, as it does for the four-line chip. An intensity
 * is one `FixedText` with no unit: 「5弱」 and 「4級」 are a single value, and a
 * unit would be dropped when the notification is collapsed.
 *
 * No large icon and no content text: the design leaves the intensity block,
 * the depth, the origin time, the note and the disclaimer out of this layout.
 */
@RequiresApi(LiveUpdateLayout.METRIC_SDK)
internal object LiveUpdateMetricStyle {
    fun apply(builder: Notification.Builder, metrics: LiveUpdateSpec.Metrics, now: Long) {
        val style = Notification.MetricStyle()
        for (metric in metrics.items) {
            val value = when (val shown = LiveUpdateLayout.valueOf(metric, now)) {
                is LiveUpdateLayout.Value.Countdown ->
                    Notification.Metric.TimeDifference.forTimer(
                        Instant.ofEpochMilli(shown.until),
                        Notification.Metric.TimeDifference.FORMAT_CHRONOMETER,
                    )

                is LiveUpdateLayout.Value.Text -> Notification.Metric.FixedText(shown.text)
            }
            style.addMetric(Notification.Metric(value, metric.label))
        }
        style.setCriticalMetric(metrics.critical)
        builder.setStyle(style)
            .setSubText(metrics.subText)
            .setShowWhen(false)
    }
}
