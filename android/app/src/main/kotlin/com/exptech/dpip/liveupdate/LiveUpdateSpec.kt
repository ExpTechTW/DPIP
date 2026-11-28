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
    val serial: Int,
    val title: String,
    val subText: String,
    /** The expanded text: four lines for TREM, two for CWA (no note, no disclaimer). */
    val lines: List<String>,
    /** The kind's colour, ARGB. */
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
    /** When the notification removes itself. */
    val expiresAt: Long,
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
                serial = map.long("serial")?.toInt() ?: return null,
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
                channelName = map.string("channelName") ?: return null,
                channelDescription = map.string("channelDescription") ?: "",
            ).takeIf { it.chipText != null || (it.countdownUntil != null && it.arrivedText != null) }
        }

        private fun Map<*, *>.string(name: String): String? = this[name] as? String

        /** Dart sends an int as Integer or Long depending on its size. */
        private fun Map<*, *>.long(name: String): Long? = (this[name] as? Number)?.toLong()
    }
}
