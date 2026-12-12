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
}
