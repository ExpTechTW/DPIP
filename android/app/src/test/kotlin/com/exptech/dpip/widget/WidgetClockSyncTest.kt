package com.exptech.dpip.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class WidgetClockSyncTest {
    private var wall = 1_800_000_000_000L
    private var elapsed = 0L
    private val clock = CalibratedClock({ wall }, { elapsed })
    private val sntp = mutableListOf<String>()
    private val https = mutableListOf<String>()

    private fun sync(
        udp: (String) -> Long? = { null },
        http: (String) -> Long? = { null },
    ) = WidgetClockSync(
        clock, { elapsed },
        sntpTime = { sntp.add(it); udp(it) },
        httpTime = { https.add(it); http(it) },
        accept = clock::installAt,
    )

    private fun concurrentExchange(callers: Int, succeeds: Boolean) {
        val started = CountDownLatch(1)
        val release = CountDownLatch(1)
        val sync = sync(udp = {
            started.countDown()
            check(release.await(10, TimeUnit.SECONDS))
            if (succeeds) wall else null
        })
        CheckedTestThreads().use { threads ->
            val workers = mutableListOf<Thread>()
            try {
                repeat(callers) { index ->
                    val worker = threads.start("clock $index") { assertEquals(succeeds, sync.synchronize()) }
                    workers.add(worker)
                    if (index == 0) assertTrue(started.await(10, TimeUnit.SECONDS))
                    else threads.awaitBlockedIn(worker, WidgetClockSync::class.java.name, "synchronize")
                }
            } finally {
                release.countDown()
            }
            workers.forEach(threads::await)
        }
    }

    @Test fun concurrentFailureSharesOneExchange() {
        val counts = listOf(1, 4, 8).map { callers ->
            sntp.clear()
            https.clear()
            concurrentExchange(callers, succeeds = false)
            println("callers=$callers SNTP=${sntp.size} HTTPS=${https.size}")
            sntp.size to https.size
        }
        assertEquals(List(3) { 2 to 2 }, counts)
    }

    @Test fun concurrentSuccessStopsAtFirstSntpHost() {
        concurrentExchange(8, succeeds = true)
        assertEquals(listOf("time.exptech.com.tw"), sntp)
        assertTrue(https.isEmpty())
        assertEquals(wall, clock.calibratedNowMilliseconds())
    }

    @Test fun sequentialFailuresShareOneExchangePerWindow() {
        val sync = sync()
        for (callers in listOf(1, 4, 8)) {
            sntp.clear()
            https.clear()
            repeat(callers) { assertFalse(sync.synchronize()) }
            println("sequential callers=$callers SNTP=${sntp.size} HTTPS=${https.size}")
            assertEquals(2, sntp.size)
            assertEquals(2, https.size)
            elapsed += 30_000
        }
    }

    @Test fun completeFailureIsReusedFromCompletionAndDoesNotSlide() {
        val sync = sync(http = { elapsed += 20_000; null })
        assertFalse(sync.synchronize())
        assertEquals(40_000L, elapsed)
        wall += 86_400_000
        assertFalse(sync.synchronize())
        wall -= 172_800_000
        elapsed += 29_999
        repeat(8) { assertFalse(sync.synchronize()) }
        assertEquals(2, sntp.size)
        assertEquals(2, https.size)
        elapsed++
        assertFalse(sync.synchronize())
        assertEquals(4, sntp.size)
        assertEquals(4, https.size)
        assertNull(clock.snapshotTime())
    }

    @Test fun retryCanRecoverOnLastHttpsHostAndKeepsTheSuccessCadence() {
        var online = false
        val server = wall + 123
        val sync = sync(http = { if (online && it == WidgetClock.httpHosts.last()) server else null })
        assertFalse(sync.synchronize())
        online = true
        elapsed = 29_999
        assertFalse(sync.synchronize())
        elapsed++
        assertTrue(sync.synchronize())
        assertEquals(listOf("time.exptech.com.tw", "time.apple.com").let { it + it }, sntp)
        assertEquals(WidgetClock.httpHosts + WidgetClock.httpHosts, https)
        wall -= 86_400_000
        elapsed += 59_999
        assertTrue(sync.synchronize())
        assertEquals(server + 59_999, clock.calibratedNowMilliseconds())
        assertEquals(4, sntp.size)
        elapsed++
        assertTrue(sync.synchronize())
        assertEquals(6, sntp.size)
        assertEquals(6, https.size)
    }

    @Test fun elapsedRollbackAndNewProcessesDoNotInheritFailures() {
        elapsed = 5_000
        val sync = sync()
        assertFalse(sync.synchronize())
        elapsed = 1_000
        assertFalse(sync.synchronize())
        assertEquals(4, https.size)
        assertTrue(sync(udp = { wall }).synchronize())
        assertEquals(5, sntp.size)
    }
}
