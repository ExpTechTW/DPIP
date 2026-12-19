package com.exptech.dpip.widget

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.os.SystemClock
import android.provider.Settings
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.shadows.ShadowSystemClock
import java.time.Duration

@RunWith(RobolectricTestRunner::class)
class WidgetClockPersistenceTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Test
    fun sameBootReopenAndOutOfOrderSamples() {
        val database = WidgetStore.openUncached(context)
        val sample = ClockAnchor(1_800_000_000_000, 100)
        assertEquals(sample, database.saveAnchor(7, sample))
        val next = WidgetStore.openUncached(context)
        assertEquals(sample, next.saveAnchor(7, ClockAnchor(100, 90)))
        assertNull(next.readAnchor(8))
        assertNull(next.readAnchor(7)!!.age(99))
        assertNull(next.readAnchor(7)!!.age(100 + ClockAnchor.maximumAge))
        assertEquals(20L, next.readAnchor(7)!!.age(120))
    }

    @Test
    fun restoreRequiresPositiveBootEvidence() {
        val resolver = context.contentResolver
        fun restart(boot: Int): Long? {
            Settings.Global.putInt(resolver, Settings.Global.BOOT_COUNT, boot)
            WidgetStore.resetForTest()
            WidgetStore.open(context)
            return WidgetClock.calibratedNowMilliseconds()
        }
        WidgetClock.invalidate()
        WidgetStore.openUncached(context).saveAnchor(7, ClockAnchor(123456, SystemClock.elapsedRealtime()))
        assertNull(restart(-1))
        assertNull(restart(8))
        assertTrue(restart(7)!! >= 123456)
        WidgetClock.invalidate()
    }

    @Test
    fun failedRefreshPreservesRestoredAnchorButCannotExtendItsLifetime() {
        WidgetClock.invalidate()
        val boot = 7
        Settings.Global.putInt(context.contentResolver, Settings.Global.BOOT_COUNT, boot)
        val sample = ClockAnchor(1_800_000_000_000, SystemClock.elapsedRealtime())
        val store = WidgetStore.openUncached(context)
        assertEquals(sample, store.saveAnchor(boot, sample))
        ShadowSystemClock.advanceBy(Duration.ofMillis(ClockAnchor.maximumAge - 10_000))
        WidgetClock.attach(context, store)
        var calls = 0
        val sync = WidgetClock.synchronizer({ calls++; null }, { calls++; null })
        try {
            assertTrue(sync.synchronize())
            assertTrue(sync.synchronize())
            assertEquals(4, calls)
            assertEquals(sample, store.readAnchor(boot))
            ShadowSystemClock.advanceBy(Duration.ofSeconds(10))
            assertFalse(sync.synchronize())
            assertNull(WidgetClock.snapshotTime())
            assertEquals(4, calls)

            // Simulate a process restart with the expired row still on disk.
            WidgetStore.resetForTest()
            val reopened = WidgetStore.open(context)
            assertNull(WidgetClock.snapshotTime())
            val server = sample.serverMilliseconds + ClockAnchor.maximumAge
            val recovered = WidgetClock.synchronizer(
                sntp = { calls++; server },
                https = { error("SNTP succeeded") },
            )
            assertTrue(recovered.synchronize())
            assertEquals(5, calls)
            assertEquals(server, reopened.readAnchor(boot)?.serverMilliseconds)
        } finally {
            WidgetClock.invalidate()
        }
    }

    @Test
    fun liveClockExpiresAndZeroOffsetIsTrusted() {
        var elapsed = 10L
        val clock = CalibratedClock({ elapsed + 1000 }, { elapsed })
        clock.install(1010)
        elapsed += 3_600_000
        clock.installAt(300, 5)
        assertEquals(WidgetSnapshotTime(3_601_010, 0), clock.snapshotTime())
        elapsed = 10 + ClockAnchor.maximumAge
        assertNull(clock.snapshotTime())
        assertNull(clock.offsetMilliseconds())
        assertNull(clock.anchorAgeMilliseconds())
    }

    @Test
    fun openOriginalV4WithoutResettingFencesOrFeedback() {
        // SQLite dump from main 49cef6af, populated by the original WidgetStore.
        context.deleteDatabase(WidgetStore.DATABASE_NAME)
        context.openOrCreateDatabase(WidgetStore.DATABASE_NAME, 0, null).use { db ->
            javaClass.getResourceAsStream("/widget-v4.sql")!!.bufferedReader().useLines { lines ->
                lines.forEach { db.execSQL(it) }
            }
            db.version = 4
        }
        val store = WidgetStore.openUncached(context)
        val saved = WidgetAddress.Saved("407")
        assertEquals(saved, store.readInstance(11)?.address)
        assertEquals(1, store.readCatalog()?.locations?.size)
        assertEquals(1_791_454_316L, store.readCurrentWeather(saved)?.snapshot?.observationTime)
        assertEquals(9_000L, store.readForecast(saved)?.expiresAtMilliseconds)
        assertTrue(store.hasForecastDemand(saved))
        assertEquals(3L, store.beginCurrentWeatherWrite(saved)?.generation)
        assertEquals(WidgetRefreshFeedback.Queued, store.readRefreshFeedback(saved, 1001)?.state)
        assertTrue(store.writeRefreshFeedback(saved, "request-a", WidgetRefreshFeedback.Running, 1002))
        SQLiteDatabase.openDatabase(context.getDatabasePath(WidgetStore.DATABASE_NAME).path, null,
            SQLiteDatabase.OPEN_READONLY).use { assertEquals(4, it.version) }
    }

    @Test fun poisonedV4ForecastCanBeReplaced() {
        context.deleteDatabase(WidgetStore.DATABASE_NAME)
        context.openOrCreateDatabase(WidgetStore.DATABASE_NAME, 0, null).use { db ->
            javaClass.getResourceAsStream("/widget-v4.sql")!!.bufferedReader().useLines { lines ->
                lines.forEach { db.execSQL(it) }
            }
            db.execSQL("UPDATE widget_forecasts SET update_time=900000")
            db.execSQL("UPDATE widget_ordering SET value_time=900000 WHERE kind='weatherForecast'")
            db.version = 4
        }
        val store = WidgetStore.openUncached(context)
        val saved = WidgetAddress.Saved("407")
        assertNull(store.readForecast(saved))
        val forecast = ForecastSnapshot(1, saved.sourceIdentifier, "407", 5000, 5001,
            listOf(ForecastPoint("12:00", 26.0, "晴", 100, 0)))
        assertEquals(WidgetWriteResult.Written, store.commitForecast(
            store.beginForecastWrite(saved)!!, forecast, 5002, 7000, 5003))
    }
}
