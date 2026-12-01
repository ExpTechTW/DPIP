package com.exptech.dpip.liveupdate

/**
 * One Live Update exactly as Dart decided it (`live_update_presentation.dart`):
 * every word, colour and instant is already chosen, and this side only draws.
 *
 * Instants are on the **device** clock — Dart converts them from calibrated
 * time before sending — because the system counts a chronometer down against
 * `System.currentTimeMillis()`, and a countdown measured on another clock
 * would be off by the device's error.
 */
data class LiveUpdateSpec(
    /** `trem:<event id>` — one notification per source and event. */
    val key: String,
    /**
     * The push's `ts`, unix seconds: the sender's order for this event's
     * pushes, which [LiveUpdateStore] keeps per [key].
     */
    val ts: Long,
    val title: String,
    val subText: String,
    /** The expanded text: four lines for TREM, two for CWA (no note, no disclaimer). */
    val lines: List<String>,
    /** The notification's tint (`setColor`), ARGB. */
    val accent: Int,
    /** The colour of the [MAX_MARKER] square on line 2, ARGB. */
    val maxMarkerColor: Int,
    val tile: Tile,
    /** Count down to this instant; null when [chipText] fills the chip instead. */
    val countdownUntil: Long?,
    /** The chip once [countdownUntil] has passed. */
    val arrivedText: String?,
    /** A fixed chip — 取消, 未提供 or —; null while there is a countdown. */
    val chipText: String?,
    /**
     * The last instant this push may be drawn at all — `liveUpdateMaxAge`
     * after its earthquake's origin. Later, it was delivered too late to be
     * about anything still going.
     */
    val expiresAt: Long,
    /**
     * When the notification removes itself unless a later push replaces it
     * (`setTimeoutAfter`): the backstop for an end that never arrives. Null
     * for none.
     */
    val timeoutAt: Long?,
    /**
     * The event is over: the card leaves the status bar — not ongoing, not
     * promoted, no timeout — and stays in the shade until the user swipes it
     * away, its chip's word leading the header instead.
     */
    val ended: Boolean,
    /**
     * The same report on Android 17's MetricStyle layout; null when the Dart
     * side sent none, which keeps every device on the layout above.
     */
    val metrics: Metrics?,
    val channelName: String,
    val channelDescription: String,
) {
    /** The local intensity block, drawn as the large icon. */
    data class Tile(
        val digit: String,
        val suffix: String,
        val background: Int,
        val foreground: Int,
        /** NSSPE observed the device's township: a white ring around a gap. */
        val ringed: Boolean,
    )

    /** The Android 17 layout: a header and the three metrics, in order. */
    data class Metrics(
        val subText: String,
        val items: List<Metric>,
        /** Which of [items] the status-bar chip shows: the arrival. */
        val critical: Int,
    )

    /**
     * One labelled value: fixed [text], or a countdown to [countdownUntil]
     * (device clock) that reads [arrivedText] from that instant on.
     */
    data class Metric(
        val label: String,
        val text: String?,
        val countdownUntil: Long?,
        val arrivedText: String?,
    )

    companion object {
        /** The square Dart puts before 最大預估, coloured by [maxMarkerColor]. */
        const val MAX_MARKER = '■'

        /**
         * Reads the method-call arguments, or null when anything the
         * notification cannot be drawn without is missing or mistyped.
         */
        fun fromArguments(arguments: Any?): LiveUpdateSpec? {
            val map = arguments as? Map<*, *> ?: return null
            val tile = map["tile"] as? Map<*, *> ?: return null
            val lines = (map["lines"] as? List<*>)?.map { it as? String ?: return null }
                ?: return null
            if (lines.isEmpty()) return null
            return LiveUpdateSpec(
                key = map.string("key") ?: return null,
                ts = map.long("ts") ?: return null,
                title = map.string("title") ?: return null,
                subText = map.string("subText") ?: return null,
                lines = lines,
                accent = map.long("accent")?.toInt() ?: return null,
                maxMarkerColor = map.long("maxMarkerColor")?.toInt() ?: return null,
                tile = Tile(
                    digit = tile.string("digit") ?: return null,
                    suffix = tile.string("suffix") ?: "",
                    background = tile.long("background")?.toInt() ?: return null,
                    foreground = tile.long("foreground")?.toInt() ?: return null,
                    ringed = tile["ringed"] == true,
                ),
                countdownUntil = map.long("countdownUntil"),
                arrivedText = map.string("arrivedText"),
                chipText = map.string("chipText"),
                expiresAt = map.long("expiresAt") ?: return null,
                timeoutAt = map.long("timeoutAt"),
                ended = map["ended"] == true,
                channelName = map.string("channelName") ?: return null,
                channelDescription = map.string("channelDescription") ?: "",
                metrics = metricsOf(map["metrics"]),
            ).takeIf { it.chipText != null || (it.countdownUntil != null && it.arrivedText != null) }
        }

        /**
         * The Android 17 layout, or null when it is missing or anything in it
         * is malformed — which costs only that layout, never the notification.
         */
        private fun metricsOf(value: Any?): Metrics? {
            val map = value as? Map<*, *> ?: return null
            val items = (map["items"] as? List<*>)?.map { raw ->
                val item = raw as? Map<*, *> ?: return null
                val metric = Metric(
                    label = item.string("label") ?: return null,
                    text = item.string("text"),
                    countdownUntil = item.long("countdownUntil"),
                    arrivedText = item.string("arrivedText"),
                )
                val countdown = metric.countdownUntil != null && metric.arrivedText != null
                if (!countdown && metric.text == null) return null
                metric
            } ?: return null
            val critical = map.long("critical")?.toInt() ?: return null
            if (items.isEmpty() || critical !in items.indices) return null
            return Metrics(map.string("subText") ?: return null, items, critical)
        }

        private fun Map<*, *>.string(name: String): String? = this[name] as? String

        /** Dart sends an int as Integer or Long depending on its size. */
        private fun Map<*, *>.long(name: String): Long? = (this[name] as? Number)?.toLong()
    }
}
