package com.exptech.dpip.widget

import android.database.sqlite.SQLiteDatabase
import java.util.UUID

/** A ticket is stable through process death, retries and an offline burst. */
internal data class WidgetDemand(
    val ticket: String,
    val products: Int,
    val manual: String?,
    val running: Boolean = false,
    val pending: Int = 0,
    // Submission result only. A retired WorkSpec may be replaced once, while
    // any subsequent trigger must keep the new owner's request.
    val replacesRetired: Boolean = false,
) {
    companion object {
        const val CURRENT = 1
        const val FORECAST = 2
        const val BOTH = CURRENT or FORECAST
    }
}

/**
 * One row per source. All calls run inside WidgetStore transactions. A claim
 * survives interruption. Once claimed, later triggers OR into a single
 * successor. Finishing and deciding who owns the next wakeup are atomic.
 */
internal object WidgetDemandQueue {
    fun create(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE IF NOT EXISTS widget_demand_v1 (" +
            "source TEXT PRIMARY KEY, ticket TEXT NOT NULL, products INTEGER NOT NULL," +
            "manual TEXT, running INTEGER NOT NULL, pending INTEGER NOT NULL)")
    }

    fun read(db: SQLiteDatabase, source: String): WidgetDemand? =
        stored(db, source)?.takeUnless { it.products == 0 }

    private fun stored(db: SQLiteDatabase, source: String): WidgetDemand? =
        db.rawQuery("SELECT ticket, products, manual, running, pending FROM widget_demand_v1 WHERE source=?",
            arrayOf(source)).use {
            if (!it.moveToFirst()) null else WidgetDemand(
                it.getString(0), it.getInt(1), it.getString(2), it.getInt(3) != 0, it.getInt(4),
            )
        }

    fun save(db: SQLiteDatabase, source: String, demand: WidgetDemand) {
        db.execSQL("INSERT OR REPLACE INTO widget_demand_v1 VALUES (?, ?, ?, ?, ?, ?)",
            arrayOf<Any?>(source, demand.ticket, demand.products, demand.manual,
                if (demand.running) 1 else 0, demand.pending))
    }

    // Zero products marks a revoked generation, without deleting the fact
    // that WorkManager may still have its offline job. At most one per source.
    fun retire(db: SQLiteDatabase, source: String) {
        db.execSQL("UPDATE widget_demand_v1 SET products=0, pending=0, manual=NULL, running=0 WHERE source=?",
            arrayOf(source))
    }

    private fun remove(db: SQLiteDatabase, source: String) {
        db.delete("widget_demand_v1", "source=?", arrayOf(source))
    }

    fun submit(db: SQLiteDatabase, source: String, id: String, manual: Boolean, products: Int): WidgetDemand {
        val previous = stored(db, source)
        val old = previous?.takeUnless { it.products == 0 }
        val request = old?.manual ?: if (!manual) null else if (old?.running == false) old.ticket else id
        val demand = when {
            old == null -> WidgetDemand(id, products, request)
            old.running -> old.copy(pending = old.pending or products, manual = request)
            else -> old.copy(products = old.products or products, manual = request)
        }
        if (old != demand) save(db, source, demand)
        return demand.copy(replacesRetired = previous?.products == 0)
    }

    fun claim(db: SQLiteDatabase, source: String, ticket: String): WidgetDemand? {
        val old = read(db, source)?.takeIf { it.ticket == ticket } ?: return null
        val claim = old.copy(running = true, products = old.products or old.pending, pending = 0)
        save(db, source, claim)
        return claim
    }

    fun finish(db: SQLiteDatabase, source: String, claim: WidgetDemand): WidgetDemand? {
        val row = read(db, source)?.takeIf { it.ticket == claim.ticket } ?: return null
        if (row.pending == 0) {
            remove(db, source)
            return null
        }
        val next = WidgetDemand(UUID.randomUUID().toString(), row.pending, row.manual?.takeUnless { it == claim.manual })
        save(db, source, next)
        return next
    }
}
