package com.exptech.dpip.liveupdate

import android.annotation.SuppressLint
import android.content.Context
import android.content.SharedPreferences

/**
 * What the Live Update has to remember between pushes, per notification key:
 * the newest report number it drew, and whether the user swiped it away.
 *
 * Both have to survive the process. A push for a terminated app is handled in
 * a process that may be gone before the next one arrives, and a report that
 * arrives out of order, or after a swipe, must not bring back what the user
 * already saw replaced or dismissed.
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

    private data class Entry(val serial: Int, val dismissed: Boolean, val stamp: Long) {
        fun encode() = "$serial,${if (dismissed) 1 else 0},$stamp"

        companion object {
            fun decode(raw: String?): Entry? {
                val parts = raw?.split(',') ?: return null
                if (parts.size != 3) return null
                return Entry(
                    serial = parts[0].toIntOrNull() ?: return null,
                    dismissed = parts[1] == "1",
                    stamp = parts[2].toLongOrNull() ?: return null,
                )
            }
        }
    }

    /** Whether the user swiped away the notification for [key]. */
    fun isDismissed(key: String): Boolean = read(key)?.dismissed == true

    /**
     * Records [serial] as the newest report for [key], or refuses it — false —
     * when a later one was already drawn. The same serial again is accepted:
     * that is the same report redrawn, at its arrival.
     */
    fun accept(key: String, serial: Int): Boolean {
        val entry = read(key)
        if (entry != null && entry.serial > serial) return false
        write(key, Entry(serial, entry?.dismissed == true, now()), durable = false)
        return true
    }

    /** Remembers that the user swiped away [key], so no later report brings it back. */
    fun markDismissed(key: String) {
        val entry = read(key)
        write(key, Entry(entry?.serial ?: 0, true, now()), durable = true)
    }

    private fun read(key: String): Entry? = Entry.decode(prefs.getString(key, null))

    /**
     * [durable] commits synchronously: a dismissal arrives in a broadcast, and
     * the process may not outlive it long enough for an asynchronous write.
     */
    @SuppressLint("ApplySharedPref")
    private fun write(key: String, entry: Entry, durable: Boolean) {
        val cutoff = entry.stamp - RETENTION_MS
        val editor = prefs.edit()
        for ((other, raw) in prefs.all) {
            val stale = Entry.decode(raw as? String)?.stamp?.let { it < cutoff } ?: true
            if (other != key && stale) editor.remove(other)
        }
        editor.putString(key, entry.encode())
        if (durable) editor.commit() else editor.apply()
    }

    companion object {
        const val PREFS = "live_update"

        /** An earthquake's reports span minutes; an hour is all any entry is needed for. */
        const val RETENTION_MS = 60 * 60 * 1000L
    }
}
