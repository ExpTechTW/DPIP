package com.exptech.dpip.widget

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.ConcurrentHashMap

/**
 * Refreshes the addresses it was asked for, then redraws.
 *
 * The redraw always happens, even when every fetch failed: the launcher is
 * holding a `RemoteViews` captured at some past instant, and this process is the
 * only thing that can replace it with one that admits how old it is. An early
 * return on the first failure would leave that stale screen looking current.
 *
 * It runs on WorkManager's own background thread, so the fetch and the database
 * work are blocking, and neither touches the main thread.
 */
class WeatherWidgetRefreshWorker(
    context: Context,
    parameters: WorkerParameters,
) : Worker(context, parameters) {
    override fun doWork(): Result {
        if (isStopped) return Result.success()
        val localOnly = inputData.getBoolean(KEY_LOCAL_ONLY, false)
        val source = inputData.getString(KEY_SOURCE)
        val ticket = inputData.getString(KEY_TICKET)
        val legacyManual = inputData.getBoolean(KEY_MANUAL, false)
        val retry = inputData.getInt(KEY_RETRY, 0)
        if (!localOnly && retry != 0) {
            val address = WidgetAddress.fromSourceIdentifier(source) ?: return Result.success()
            val store = WidgetStore.open(applicationContext)
            if (!store.hasInstanceFor(address)) return Result.success()
            val now = RetryTime.now(applicationContext)
            val hold = store.retry(address, retry, now) ?: return Result.success()
            val remaining = hold.remaining(now)
            if (remaining > 0) WidgetRefreshScheduler.retry(applicationContext, address, retry, remaining)
            else WidgetRefreshScheduler.request(applicationContext, address, retry)
            return Result.success()
        }
        var scannedThrough: Long? = null
        if (localOnly) {
            // main's local_only WorkSpecs have no boundary. They must never
            // inherit network permission during an application upgrade.
            val since = inputData.getLong(KEY_BOUNDARY, -1)
            if (since >= 0) scannedThrough = requestCrossedBoundaries(applicationContext, since)
        }
        var transientFailure = false

        if (!localOnly) {
            val store = WidgetStore.open(applicationContext)
            // A source-scoped request is honoured **only while an instance still
            // shows it**. A request queued before the last instance was removed
            // would otherwise run and spend a location fix, a clock exchange and
            // an HTTP fetch on a screen that no longer exists.
            val requested = source?.let { WidgetAddress.fromSourceIdentifier(it) }
            val addresses = when {
                source == null -> {
                    // The old periodic and global WorkSpecs now perform only
                    // reconciliation. Each source waits for its own network.
                    when (val reconciled = WidgetUpdater.reconcile(applicationContext, requestRecovery = false)) {
                        WidgetInstanceReadResult.Failed -> {
                            transientFailure = true
                            emptyList()
                        }
                        is WidgetInstanceReadResult.Read -> {
                            // reconcile cancelled all widget work. Do not re-arm
                            // a local redraw after discovering an empty launcher.
                            if (reconciled.instances.isEmpty()) return Result.success()
                            reconciled.instances.map { it.address }.distinct().forEach {
                                if (!isStopped) WidgetRefreshScheduler.scheduleRecovery(applicationContext, it)
                            }
                            emptyList()
                        }
                    }
                }
                requested == null -> {
                    WidgetLog.warning(applicationContext, "refresh for an unknown source ignored")
                    emptyList()
                }
                !store.hasInstanceFor(requested) -> {
                    WidgetLog.info(
                        applicationContext,
                        "refresh skipped source=${requested.sourceIdentifier} reason=no-instance",
                    )
                    emptyList()
                }
                else -> listOf(requested)
            }

            for (address in addresses) {
                // A legacy source WorkSpec and a new drain can overlap.
                val monitor = sourceLocks.computeIfAbsent(address.sourceIdentifier) { Any() }
                synchronized(monitor) {
                    // A cancelled run stops before doing more work: its result
                    // would be fenced anyway, but a location fix and an HTTP
                    // fetch are not free.
                    if (isStopped) {
                        WidgetLog.info(applicationContext, "refresh stopped before fetch")
                        continue
                    }
                    // A restarted predecessor can be the only surviving wakeup
                    // if the process died after SQLite handoff but before enqueue.
                    // Claim the current row, never publish using the old inputs.
                    val claim = if (ticket == null) null else store.claimDemand(address) ?: continue
                    val manualId = claim?.manual ?: id.toString().takeIf { legacyManual }
                    if (manualId != null && store.writeRefreshFeedback(
                            address, manualId, WidgetRefreshFeedback.Running, System.currentTimeMillis(),
                        )) {
                        WidgetUpdater.updateAddress(applicationContext, address)
                    }

                    // The durable demand is re-derived first, so a resize that
                    // happened while this work waited is recorded; the
                    // reservation is then decided optimistically for any wide
                    // instance. Whether the cached forecast is usable for the
                    // township this run resolves to is decided *after* the
                    // resolve, inside the service — the cache can only name the
                    // previous township.
                    WidgetUpdater.refreshForecastDemand(applicationContext, address)
                    val includeForecast = WidgetUpdater.wantsForecast(applicationContext, address)
                    val demandVersion = if (includeForecast) {
                        store.readForecastDemandVersion(address)
                    } else {
                        null
                    }
                    fun stillOwned() = !isStopped && store.hasInstanceFor(address) &&
                        (claim == null || store.demand(address)?.ticket == claim.ticket)
                    var handled = 0
                    val result = try {
                        val injected = refresher
                        if (injected != null) {
                            injected(applicationContext, address, includeForecast, demandVersion) { isStopped }
                        } else {
                            val results = WidgetRefreshService.create(applicationContext).refreshProducts(
                                address, includeForecast && WidgetUpdater.needsForecast(applicationContext, address),
                                demandVersion, claim?.products ?: WidgetDemand.BOTH, manualId != null,
                                isCancelled = { isStopped },
                                targetValid = ::stillOwned,
                                eligible = { product ->
                                    val now = RetryTime.now(applicationContext)
                                    val hold = store.retry(address, product, now)
                                    val remaining = hold?.remaining(now) ?: 0L
                                    // Repair a process death between recording the hold
                                    // and enqueueing the delayed wakeup.
                                    if (hold != null && remaining > 0 && hold.failures <= maximumAttempts && stillOwned()) {
                                        WidgetRefreshScheduler.retry(applicationContext, address, product, remaining)
                                    }
                                    remaining == 0L
                                },
                                failed = { product, delay, token ->
                                    val hold = store.recordFailure(address, product, RetryTime.now(applicationContext),
                                        delay, token, ::stillOwned)
                                    handled = handled or product
                                    if (hold != null && hold.failures <= maximumAttempts && stillOwned()) {
                                        WidgetRefreshScheduler.retry(applicationContext, address, product, hold.delay)
                                    }
                                },
                            )
                            // HTTP failures already own a product-specific retry.
                            // A manual tap reports the actual observation result.
                            if (results.forecast == WidgetRefreshResult.Failed &&
                                handled and WidgetDemand.FORECAST == 0) transientFailure = true
                            results.current
                        }
                    } catch (error: Exception) {
                        WidgetLog.error(
                            applicationContext,
                            "refresh threw source=${address.sourceIdentifier} " +
                                "error=${error.logName()}",
                        )
                        WidgetRefreshResult.Failed
                    }
                    if (result == WidgetRefreshResult.Failed && handled and WidgetDemand.CURRENT == 0) {
                        transientFailure = true
                    }
                    if (isStopped || result == WidgetRefreshResult.Cancelled) continue
                    val feedback = when (result) {
                        WidgetRefreshResult.Refreshed, WidgetRefreshResult.Unchanged -> WidgetRefreshFeedback.Updated
                        else -> WidgetRefreshFeedback.Failed
                    }
                    if (claim != null) {
                        if (!transientFailure || runAttemptCount >= maximumAttempts) {
                            WidgetRefreshScheduler.finish(applicationContext, address, claim, feedback)
                        }
                    } else if (manualId != null) {
                        store.writeRefreshFeedback(address, manualId, feedback, System.currentTimeMillis())
                    }
                }
            }
        }

        if (source != null) {
            WidgetAddress.fromSourceIdentifier(source)
                ?.let { WidgetUpdater.updateAddress(applicationContext, it) }
                ?: WidgetUpdater.updateAll(applicationContext)
        } else {
            WidgetUpdater.updateAll(applicationContext)
        }
        // A cancelled run must not re-arm the schedule: the run that replaced it
        // does that, with its own, newer state.
        if (!isStopped) {
            val processed = if (localOnly) inputData.getLong(KEY_BOUNDARY, -1).takeIf { it >= 0 } else null
            scheduleNextLocalRerender(applicationContext, processed, scannedThrough)
        }

        // A bounded retry: three attempts with WorkManager's exponential backoff,
        // so a network outage is retried a few times and then left to the next
        // period rather than looping.
        return if (transientFailure && !localOnly && runAttemptCount < maximumAttempts) {
            Result.retry()
        } else {
            Result.success()
        }
    }

    /**
     * Asks for a cache-only redraw at the next instant the screen could change.
     *
     * The boundaries are the staleness deadline, the next day/night transition
     * and the forecast's expiry — all computed in calibrated time by
     * `WidgetDeadlines`, and converted to a delay from the device clock with the
     * *live* clock anchor. Using the snapshot's stored offset here was wrong:
     * that offset describes the device clock when the snapshot was written, so a
     * device time change would schedule the redraw at the wrong moment.
     *
     * With no anchor there is no trustworthy way to place a calibrated instant
     * on the device clock, so only UI-feedback expiry can be scheduled — weather
     * still relies on the periodic redraw and reports untrusted freshness.
     */
    companion object {
        internal const val KEY_RETRY = "retry_product"
        internal const val KEY_TICKET = "ticket"
        internal const val KEY_BOUNDARY = "boundary_since"
        const val KEY_LOCAL_ONLY = "local_only"
        const val KEY_SOURCE = "source"
        const val KEY_MANUAL = "manual"

        /** Feedback is UI-only and can expire even without a trusted server clock.
         * Weather boundaries remain calibrated, and the earliest of both wins.
         */
        internal fun requestCrossedBoundaries(context: Context, since: Long): Long? {
            val store = WidgetStore.open(context)
            val now = WidgetClock.calibratedNowMilliseconds() ?: return null
            for (address in store.usedAddresses()) {
                val snapshot = store.readCurrentWeather(address)?.snapshot ?: continue
                fun crossed(deadline: Long) = since < deadline && deadline <= now
                var products = if (crossed(WidgetDeadlines.staleness(snapshot))) WidgetDemand.CURRENT else 0
                val forecast = store.readForecast(address)
                if (forecast != null && crossed(forecast.expiresAtMilliseconds) &&
                    WidgetUpdater.needsForecast(context, address)) {
                    products = products or WidgetDemand.FORECAST
                }
                if (products != 0) WidgetRefreshScheduler.request(context, address, products)
            }
            return now
        }

        @Synchronized
        internal fun scheduleNextLocalRerender(
            context: Context, processed: Long? = null, scannedThrough: Long? = null,
        ) {
            val store = WidgetStore.open(context)
            val sample = WidgetClock.snapshotTime()
            val calibratedNow = sample?.calibratedNowUnixMilliseconds
            val now = if (sample == null) System.currentTimeMillis()
                else sample.calibratedNowUnixMilliseconds - sample.calibratedTimeOffsetMilliseconds
            if (processed != null && scannedThrough != null) store.acknowledgeRedraw(processed)
            val previous = store.redrawWindow()
            val since = scannedThrough ?: calibratedNow
            if (previous != null && calibratedNow != null && previous.second <= calibratedNow) {
                // A different source finished while the due worker was delayed.
                // Re-arm immediately with the unprocessed interval intact.
                WidgetRefreshScheduler.scheduleLocalRerender(context, 0, previous.first)
                return
            }
            var earliestDeviceBoundary: Long? = null
            for (address in store.usedAddresses()) {
                val feedback = store.readRefreshFeedback(address, now)
                if (feedback != null) {
                    earliestDeviceBoundary = minOf(earliestDeviceBoundary ?: Long.MAX_VALUE, feedback.expiresAtMilliseconds)
                }
                if (calibratedNow == null || since == null) continue
                val snapshot = store.readCurrentWeather(address)?.snapshot ?: continue
                val change = WidgetDeadlines.nextChange(snapshot, store.readForecast(address), since) ?: continue
                val deviceBoundary = now + (change - calibratedNow)
                earliestDeviceBoundary = minOf(earliestDeviceBoundary ?: Long.MAX_VALUE, deviceBoundary)
            }
            val delayMilliseconds = (earliestDeviceBoundary ?: return) - now
            WidgetLog.debug(context, "local redraw scheduled in ${delayMilliseconds / 1_000}s")
            if (calibratedNow != null && since != null) store.planRedraw(since, calibratedNow + delayMilliseconds)
            WidgetRefreshScheduler.scheduleLocalRerender(context, delayMilliseconds, since)
        }

        private const val maximumAttempts = 3

        /**
         * How one address is refreshed.
         *
         * A seam, so a test can assert *whether* a fetch was attempted — the
         * behaviour these tests are about — without a network or a location fix.
         * It defaults to the production path, and the production code never
         * replaces it.
         */
        internal var refresher:
            ((Context, WidgetAddress, Boolean, Long?, () -> Boolean) -> WidgetRefreshResult)? = null

        internal fun resetRefresher() {
            refresher = null
        }

        /**
         * One in-process guard per source.
         *
         * Not a substitute for WorkManager's own uniqueness — that decides what
         * runs; this decides what runs *at the same time*, which `REPLACE` cannot:
         * cancelling a `WorkInfo` does not interrupt a blocking `Worker`. A
         * request that finds the monitor held waits for it instead of being
         * dropped, so the newest demand is always answered by the newest run.
         */
        private val sourceLocks = ConcurrentHashMap<String, Any>()
    }
}
