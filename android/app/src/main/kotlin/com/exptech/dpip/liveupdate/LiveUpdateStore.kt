package com.exptech.dpip.liveupdate

import android.annotation.SuppressLint
import android.content.Context
import android.content.SharedPreferences

/**
 * What the Live Update has to remember between pushes, per notification key
 * (source and event): the `ts` of the last push it applied, and whether the
 * user swiped it away.
 *
 * Both have to survive the process. A push for a terminated app is handled in
 * a process that may be gone before the next one arrives, and a push that
 * arrives out of order, or after a swipe, must not bring back what the user
 * already saw replaced or dismissed.
 *
 * `ts` is the sender's per-event order (unix seconds, strictly increasing, the
 * same value iOS gets as `aps.timestamp`). It is the only order kept: the two
 * sending sites throttle independently, so an update can arrive after a newer
 * one, or after the event's end, and the report's own number cannot tell an
 * end from a restart that follows it. An end records its `ts` like any other
 * push, so an update older than the end stays dropped while a restart sent
 * after it is drawn.
 *
 * Kept small on purpose: an entry is useful for one earthquake, so anything
 * older than [RETENTION_MS] is pruned whenever a new one is written. The ages
 * compare stamps this store wrote itself, so the device clock is the right one.
 */
class LiveUpdateStore(
    context: Context,
    private val now: () -> Long = System::currentTimeMillis,
) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private data class Entry(val ts: Long, val dismissed: Boolean, val stamp: Long) {
        fun encode() = "$ts,${if (dismissed) 1 else 0},$stamp"

        companion object {
            fun decode(raw: String?): Entry? {
                val parts = raw?.split(',') ?: return null
                if (parts.size != 3) return null
                return Entry(
                    ts = parts[0].toLongOrNull() ?: return null,
                    dismissed = parts[1] == "1",
                    stamp = parts[2].toLongOrNull() ?: return null,
                )
            }
        }
    }

    /** Whether the user swiped away the notification for [key]. */
    fun isDismissed(key: String): Boolean = read(key)?.dismissed == true

    /** The `ts` last applied for [key]; null when none is remembered. */
    fun lastApplied(key: String): Long? = read(key)?.ts

    /**
     * Records [ts] as the last push applied for [key], or refuses it — false —
     * when it is not after the one already applied: an equal `ts` is the same
     * push delivered twice.
     */
    fun accept(key: String, ts: Long): Boolean {
        val entry = read(key)
        if (entry != null && ts <= entry.ts) return false
        write(key, Entry(ts, entry?.dismissed == true, now()))
        return true
    }

    /** Remembers that the user swiped away [key], so no later push brings it back. */
    fun markDismissed(key: String) {
        val entry = read(key)
        write(key, Entry(entry?.ts ?: 0, true, now()))
    }

    private fun read(key: String): Entry? = Entry.decode(prefs.getString(key, null))

    /**
     * Commits synchronously: a dismissal arrives in a broadcast and a push in a
     * background engine, and the process may not outlive either long enough
     * for an asynchronous write — a `ts` lost that way would let an older push
     * back in.
     */
    @SuppressLint("ApplySharedPref")
    private fun write(key: String, entry: Entry) {
        val cutoff = entry.stamp - RETENTION_MS
        val editor = prefs.edit()
        for ((other, raw) in prefs.all) {
            val stale = Entry.decode(raw as? String)?.stamp?.let { it < cutoff } ?: true
            if (other != key && stale) editor.remove(other)
        }
        editor.putString(key, entry.encode())
        editor.commit()
    }

    companion object {
        const val PREFS = "live_update"

        /**
         * An earthquake's pushes span minutes; an hour is all any entry is
         * needed for. A push for an earthquake more than half that old
         * (`liveUpdateMaxAge`, the spec's `expiresAt`) is refused before the
         * store is asked, so pruning an entry never lets an older push back
         * in, nor brings back a card the user swiped away.
         */
        const val RETENTION_MS = 60 * 60 * 1000L
    }
}
