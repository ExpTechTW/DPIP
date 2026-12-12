package com.exptech.dpip.widget

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.work.NetworkType
import androidx.work.WorkInfo
import androidx.work.WorkManager
import androidx.work.testing.TestListenableWorkerBuilder
import androidx.work.testing.WorkManagerTestInitHelper
import androidx.work.workDataOf
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class WidgetDemandTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private val a = WidgetAddress.Saved("407")
    private val b = WidgetAddress.Saved("100")
    private val store get() = WidgetStore.open(context)
    private val manager get() = WorkManager.getInstance(context)

    @Before fun setup() {
        WidgetStore.resetForTest()
        WorkManagerTestInitHelper.initializeTestWorkManager(context, WidgetSchedulingOnlyWorkerFactory.configuration())
        store.writeInstance(11, a, "407", 1)
        store.writeInstance(12, b, "100", 1)
        store.writeInstance(13, a, "407", 1)
    }

    @After fun reset() {
        WeatherWidgetRefreshWorker.resetRefresher()
        manager.cancelAllWork()
        WidgetStore.resetForTest()
    }

    private fun jobs() = manager.getWorkInfosByTag(WidgetRefreshScheduler.workTag).get().filter {
        it.constraints.requiredNetworkType == NetworkType.CONNECTED && !it.state.isFinished
    }

    private fun drain(address: WidgetAddress, ticket: String) =
        TestListenableWorkerBuilder<WeatherWidgetRefreshWorker>(context)
            .setInputData(workDataOf("source" to address.sourceIdentifier, "ticket" to ticket))
            .build().doWork()

    @Test fun offlineBurstAndRecovery() {
        WidgetRefreshScheduler.scheduleOneTime(context, a, true)
        val first = jobs().single().id
        val start = System.nanoTime()
        repeat(511) { i ->
            WidgetRefreshScheduler.scheduleOneTime(context, if (i % 2 == 0) b else a)
            if (i == 22 || i == 510) {
                val work = jobs()
                val queued = work.count { it.state == WorkInfo.State.ENQUEUED }
                val blocked = work.count { it.state == WorkInfo.State.BLOCKED }
                val running = work.count { it.state == WorkInfo.State.RUNNING }
                val rows = store.usedAddresses().count { store.demand(it) != null }
                val ms = (System.nanoTime() - start) / 1e6
                println("PHASE33 triggers=${i + 2} enqueued=$queued blocked=$blocked running=$running rows=$rows ms=$ms retained=${work.any { it.id == first }}")
                assertEquals(listOf(2, 0, 0, 2), listOf(queued, blocked, running, rows))
                assertTrue(work.any { it.id == first })
            }
        }
        WidgetStore.resetForTest()
        var calls = 0
        WeatherWidgetRefreshWorker.refresher = { _, _, _, _, _ -> calls++; WidgetRefreshResult.Refreshed }
        val before = System.nanoTime()
        drain(a, first.toString())
        drain(b, store.demand(b)!!.ticket)
        drain(a, first.toString())
        println("PHASE33 recoveryMs=${(System.nanoTime() - before) / 1e6} calls=$calls")
        assertEquals(2, calls)
        assertNull(store.demand(a))
        assertNull(store.demand(b))
        assertEquals(WidgetRefreshFeedback.Updated, store.readRefreshFeedback(a, System.currentTimeMillis())?.state)
        assertNull(store.readRefreshFeedback(b, System.currentTimeMillis()))
    }

    @Test fun coalesceTapsAndHandoffDuringAnActiveDrain() {
        WidgetRefreshScheduler.request(context, a, WidgetDemand.CURRENT)
        val first = store.demand(a)!!
        val claim = store.claimDemand(a, first.ticket)!!
        repeat(24) { WidgetRefreshScheduler.scheduleOneTime(context, a, true) }
        val tap = store.demand(a)!!.manual
        assertNotNull(tap)
        assertEquals(WidgetDemand.BOTH, store.demand(a)!!.pending)
        WidgetRefreshScheduler.finish(context, a, claim)
        val next = store.demand(a)!!
        assertEquals(tap, next.manual)
        assertTrue(first.ticket != next.ticket)
        assertEquals(2, jobs().size)
        repeat(24) { WidgetRefreshScheduler.scheduleRecovery(context, a) }
        assertEquals(2, jobs().size)
        assertNull(store.claimDemand(a, first.ticket))
        assertEquals(tap, store.claimDemand(a, next.ticket)!!.manual)
    }

    @Test fun recoverLostEnqueueAndInterruptedClaim() {
        val id = java.util.UUID.randomUUID().toString()
        store.submitDemand(a, id, true, WidgetDemand.CURRENT)
        WidgetStore.resetForTest()
        WidgetRefreshScheduler.scheduleRecovery(context, a)
        assertEquals(1, jobs().size)
        assertEquals(id, store.claimDemand(a, id)?.manual)
        WidgetStore.resetForTest()
        assertEquals(id, store.claimDemand(a, id)?.manual)
        store.deleteInstance(11)
        assertNotNull(store.demand(a))
        store.deleteInstance(13)
        store.writeInstance(11, a, "407", 2)
        assertNull(store.claimDemand(a, id))
        assertNull(store.readRefreshFeedback(a, System.currentTimeMillis()))
    }

    @Test fun offlineReconfigurationCannotAppendObsoleteChains() {
        store.deleteInstance(13)
        store.deleteInstance(12)
        repeat(512) { i ->
            val address = if (i % 2 == 0) a else b
            store.writeInstance(11, address, address.regionCode, i.toLong())
            WidgetRefreshScheduler.scheduleOneTime(context, address)
        }
        val work = jobs()
        println("PHASE33 changes=512 unfinished=${work.size} blocked=${work.count { it.state == WorkInfo.State.BLOCKED }}")
        assertTrue(work.size <= 2)
        assertNull(store.demand(a))
        assertNotNull(store.demand(b))
    }

    @Test fun restartedPredecessorRecoversUnenqueuedSuccessor() {
        WidgetRefreshScheduler.scheduleRecovery(context, a)
        val first = store.claimDemand(a, store.demand(a)!!.ticket)!!
        WidgetRefreshScheduler.scheduleOneTime(context, a, true)
        val successor = store.finishDemand(a, first)!!
        WidgetStore.resetForTest()
        WidgetRefreshScheduler.scheduleRecovery(context, a)
        assertEquals(first.ticket, jobs().single().id.toString())
        var calls = 0
        WeatherWidgetRefreshWorker.refresher = { _, _, _, _, _ -> calls++; WidgetRefreshResult.Refreshed }
        drain(a, first.ticket)
        assertEquals(1, calls)
        assertNull(store.demand(a))
        val feedback = store.readRefreshFeedback(a, System.currentTimeMillis())!!
        assertNotNull(successor.manual)
        assertEquals(WidgetRefreshFeedback.Updated, feedback.state)
    }

    @Test fun realWorkerRetainsTicketWhenReservationFails() {
        WeatherWidgetRefreshWorker.resetRefresher()
        WidgetRefreshScheduler.scheduleRecovery(context, a)
        val ticket = store.demand(a)!!.ticket
        context.openOrCreateDatabase(WidgetStore.DATABASE_NAME, 0, null).use {
            it.execSQL("ALTER TABLE widget_ordering RENAME TO temporarily_missing")
            try {
                assertTrue(drain(a, ticket) is androidx.work.ListenableWorker.Result.Retry)
                assertEquals(ticket, store.demand(a)?.ticket)
            } finally {
                it.execSQL("ALTER TABLE temporarily_missing RENAME TO widget_ordering")
            }
        }
    }

    @Test fun coalescedTapAndTerminalFeedbackHaveOneOwner() {
        WidgetRefreshScheduler.scheduleOneTime(context, a, true)
        val claim = store.claimDemand(a)!!
        store.writeRefreshFeedback(a, claim.manual!!, WidgetRefreshFeedback.Running, System.currentTimeMillis())
        WidgetRefreshScheduler.scheduleOneTime(context, a, true)
        WidgetRefreshScheduler.finish(context, a, claim, WidgetRefreshFeedback.Updated)
        val next = store.demand(a)!!
        assertNull(next.manual)
        assertEquals(WidgetRefreshFeedback.Updated, store.readRefreshFeedback(a, System.currentTimeMillis())?.state)
        WidgetRefreshScheduler.scheduleOneTime(context, a, true)
        assertEquals(next.ticket, store.demand(a)?.manual)
        assertEquals(WidgetRefreshFeedback.Queued, store.readRefreshFeedback(a, System.currentTimeMillis())?.state)
    }

    @Test fun controlledSqliteContentionAndRedraw() {
        val pool = java.util.concurrent.Executors.newFixedThreadPool(2)
        val start = java.util.concurrent.CountDownLatch(1)
        val latencies = try {
            listOf(a, b).map { address ->
                pool.submit<List<Long>> {
                    start.await()
                    List(128) {
                        val begin = System.nanoTime()
                        checkNotNull(store.beginCurrentWeatherWrite(address))
                        (System.nanoTime() - begin) / 1000
                    }
                }
            }.also { start.countDown() }.flatMap { it.get(10, java.util.concurrent.TimeUnit.SECONDS) }
        } finally {
            pool.shutdownNow()
        }.sorted()
        store.writeCatalog(listOf(
            WidgetCatalogLocation.create("407", "西屯區", "臺中市", 24.181, 120.645)!!,
            WidgetCatalogLocation.create("100", "中正區", "臺北市", 25.032, 121.518)!!,
        ), 1)
        val shadow = org.robolectric.Shadows.shadowOf(android.appwidget.AppWidgetManager.getInstance(context))
        for (id in 11..13) {
            shadow.addBoundWidget(id, android.appwidget.AppWidgetProviderInfo().apply {
                provider = android.content.ComponentName(context, WeatherWidgetProvider::class.java)
            })
        }
        assertEquals(3, WidgetUpdater.liveAppWidgetIds(context).size)
        val redraw = List(20) {
            val begin = System.nanoTime()
            WidgetUpdater.updateAll(context)
            (System.nanoTime() - begin) / 1000
        }.sorted()
        for (id in 11..13) assertNotNull(shadow.getViewFor(id))
        println("PHASE33 sqlite=256 threads=2 p50us=${latencies[127]} p95us=${latencies[243]} " +
            "redrawNoData=20 p50us=${redraw[9]} p95us=${redraw[18]}")
    }

    @Test fun workManagerDeliversTheActualDrainWhenNetworkReturns() {
        WorkManagerTestInitHelper.initializeTestWorkManager(context, androidx.work.Configuration.Builder()
            .setExecutor(androidx.work.testing.SynchronousExecutor()).build())
        val calls = mutableListOf<WidgetAddress>()
        WeatherWidgetRefreshWorker.refresher = { _, address, _, _, _ ->
            calls.add(address)
            WidgetRefreshResult.Refreshed
        }
        WidgetRefreshScheduler.scheduleOneTime(context, a, true)
        repeat(24) { WidgetRefreshScheduler.scheduleRecovery(context, if (it % 2 == 0) b else a) }
        val work = jobs()
        assertEquals(2, work.size)
        val driver = checkNotNull(WorkManagerTestInitHelper.getTestDriver(context))
        val start = System.nanoTime()
        for (request in work) driver.setAllConstraintsMet(request.id)
        assertEquals(listOf(a, b).toSet(), calls.toSet())
        assertEquals(2, calls.size)
        assertEquals(0, jobs().size)
        assertEquals(WidgetRefreshFeedback.Updated, store.readRefreshFeedback(a, System.currentTimeMillis())?.state)
        println("PHASE33 TestDriver=2 drained=${calls.size} elapsedMs=${(System.nanoTime() - start) / 1e6}")
    }

    @Test fun missingWakeDuringHoldIsRepairedAndDeletionWins() {
        val product = WidgetDemand.CURRENT
        store.recordFailure(a, product, RetryTime.now(context), 90_000)
        WidgetRefreshScheduler.request(context, a, product)
        val ticket = store.demand(a)!!.ticket
        drain(a, ticket)
        val retry = jobs().single { it.tags.contains("widget-retry-region:407") }
        assertTrue(retry.initialDelayMillis in 1..90_000)
        store.deleteInstance(11)
        store.deleteInstance(13)
        WidgetRefreshScheduler.cancelSource(context, a)
        WidgetRefreshScheduler.request(context, a, product)
        WidgetRefreshScheduler.retry(context, a, product, 1000)
        assertNull(store.demand(a))
        assertTrue(jobs().isEmpty())
    }
}
