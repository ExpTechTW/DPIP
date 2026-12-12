package com.exptech.dpip.widget

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.os.SystemClock
import java.util.UUID

/** Elapsed time includes suspend. A process nonce is never reused after a
 * restart on devices that won't expose a boot count. */
internal data class RetryTime(val boot: String, val elapsed: Long, val wall: Long) {
    companion object {
        private val process = UUID.randomUUID().toString()
        fun now(context: Context) = RetryTime(
            bootCount(context)?.toString() ?: process,
            SystemClock.elapsedRealtime(), System.currentTimeMillis(),
        )
    }
}

internal data class WidgetRetry(val start: RetryTime, val delay: Long, val failures: Int) {
    fun remaining(now: RetryTime): Long {
        val age = if (start.boot == now.boot && now.elapsed >= start.elapsed) {
            now.elapsed - start.elapsed
        } else {
            // No proof of continuity. Never infer a reboot's age from elapsed
            // alone. Rebase once; a backward jump cannot extend the full delay.
            (now.wall - start.wall).coerceIn(0, delay)
        }
        return (delay - age).coerceAtLeast(0)
    }

    companion object {
        fun create(db: SQLiteDatabase) {
            db.execSQL("CREATE TABLE IF NOT EXISTS widget_retry_v1 (" +
                "source TEXT, product INTEGER, boot TEXT, elapsed INTEGER, wall INTEGER," +
                "delay INTEGER, failures INTEGER, PRIMARY KEY(source, product))")
        }

        fun read(db: SQLiteDatabase, source: String, product: Int): WidgetRetry? =
            db.rawQuery("SELECT boot, elapsed, wall, delay, failures FROM widget_retry_v1 WHERE source=? AND product=?",
                arrayOf(source, product.toString())).use {
                if (!it.moveToFirst()) null else WidgetRetry(
                    RetryTime(it.getString(0), it.getLong(1), it.getLong(2)), it.getLong(3), it.getInt(4),
                )
            }

        fun write(db: SQLiteDatabase, source: String, product: Int, retry: WidgetRetry) {
            db.execSQL("INSERT OR REPLACE INTO widget_retry_v1 VALUES (?, ?, ?, ?, ?, ?, ?)",
                arrayOf<Any>(source, product, retry.start.boot, retry.start.elapsed, retry.start.wall,
                    retry.delay, retry.failures))
        }
    }
}
