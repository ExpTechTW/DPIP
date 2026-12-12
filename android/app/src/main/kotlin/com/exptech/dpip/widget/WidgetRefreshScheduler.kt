package com.exptech.dpip.widget

import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.Data
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import java.util.concurrent.TimeUnit

/**
 * The Widget's update cadence, expressed as WorkManager work.
 *
 * ## What is promised, and what is not
 *
 * The target is a refresh about every 20 minutes. WorkManager's own floor for
 * periodic work is 15 minutes, and beyond that Doze, app-standby buckets and
 * OEM battery managers all defer it — so this is a **request**, never a
 * guarantee, and nothing in the UI may say "every 20 minutes" or imply the data
 * is live. The screen shows the Taipei observation time and an outdated notice
 * when appropriate; its accessible description retains the full date and time.
 *
 * `android:updatePeriodMillis` is 0 in `weather_widget_info.xml`, so there is
 * one scheduler and not two disagreeing ones.
 *
 * ## Constraints
 *
 * The **periodic** work and the local re-render are deliberately *not*
 * network-constrained. A constraint would block the whole worker offline,
 * including the part that only re-draws from the cache, and an offline device
 * would then keep showing an old screen that never admits it is old. Instead the
 * worker redraws and delegates fetches to connected per-source requests —
 * so an offline period degrades to "the same observation, now marked stale",
 * which is the honest screen.
 *
 * A **one-time** refresh *is* network-constrained: it exists to bring data in,
 * and running it offline only to fail would burn a worker slot for nothing.
 */
object WidgetRefreshScheduler {
    const val periodicWorkName = "widget-refresh-periodic"
    const val allSourcesWorkName = "widget-refresh-once-all"
    const val localRerenderWorkName = "widget-rerender"

    /** The requested cadence. A request, not a promise — see the class comment. */
    const val periodicIntervalMinutes = 20L

    private const val backoffSeconds = 30L

    /**
     * Every piece of work this Widget enqueues carries this tag.
     *
     * Cancelling by tag is what lets "the last Widget was removed" undo the
     * per-source one-time work without touching the background-location
     * watchdog's own periodic work, which `cancelAllWork` would take with it.
     */
    const val workTag = "widget-work"

    private const val oneTimePrefix = "widget-refresh-once-"

    fun sourceWorkName(address: WidgetAddress): String =
        oneTimePrefix + address.sourceIdentifier

    fun schedulePeriodic(context: Context) {
        val request = PeriodicWorkRequestBuilder<WeatherWidgetRefreshWorker>(
            periodicIntervalMinutes,
            TimeUnit.MINUTES,
        )
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, backoffSeconds, TimeUnit.SECONDS)
            .addTag(workTag)
            .build()

        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            periodicWorkName,
            ExistingPeriodicWorkPolicy.UPDATE,
            request,
        )
    }

    fun scheduleOneTime(context: Context, address: WidgetAddress?, manual: Boolean = false) {
        if (address == null) {
            enqueue(context, null, null, ExistingWorkPolicy.KEEP)
            return
        }
        request(context, address, WidgetDemand.BOTH, manual)
    }

    fun scheduleRecovery(context: Context, address: WidgetAddress) = scheduleOneTime(context, address)

    @Synchronized
    internal fun request(context: Context, address: WidgetAddress, products: Int, manual: Boolean = false) {
        if (WidgetAddress.fromSourceIdentifier(address.sourceIdentifier) != address || products == 0) return
        if (!WidgetStore.open(context).hasInstanceFor(address)) return
        val id = java.util.UUID.randomUUID().toString()
        val demand = WidgetStore.open(context).submitDemand(address, id, manual, products)
        if (demand == null) {
            schedulePeriodic(context)
            return
        }
        // Only the creator of a durable ticket can append. KEEP repairs the
        // persistence/enqueue gap without replacing or extending an offline job.
        val policy = when {
            demand.replacesRetired -> ExistingWorkPolicy.REPLACE
            demand.ticket == id -> ExistingWorkPolicy.APPEND_OR_REPLACE
            else -> ExistingWorkPolicy.KEEP
        }
        enqueue(context, address, demand, policy)
        if (manual) WeatherWidgetRefreshWorker.scheduleNextLocalRerender(context)
    }

    @Synchronized
    internal fun finish(
        context: Context, address: WidgetAddress, claim: WidgetDemand,
        feedback: WidgetRefreshFeedback? = null,
    ) {
        val next = WidgetStore.open(context).finishDemand(address, claim, feedback) ?: return
        enqueue(context, address, next, ExistingWorkPolicy.APPEND_OR_REPLACE)
    }

    private fun enqueue(context: Context, address: WidgetAddress?, demand: WidgetDemand?, policy: ExistingWorkPolicy) {
        val builder = OneTimeWorkRequestBuilder<WeatherWidgetRefreshWorker>()
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, backoffSeconds, TimeUnit.SECONDS)
            .setInputData(Data.Builder()
                .putString(WeatherWidgetRefreshWorker.KEY_SOURCE, address?.sourceIdentifier)
                .putString(WeatherWidgetRefreshWorker.KEY_TICKET, demand?.ticket)
                .build())
            .addTag(workTag)
        if (demand != null && policy != ExistingWorkPolicy.KEEP) {
            builder.setId(java.util.UUID.fromString(demand.ticket))
        }
        try {
            val operation = WorkManager.getInstance(context).enqueueUniqueWork(
                address?.let(::sourceWorkName) ?: allSourcesWorkName, policy, builder.build(),
            )
            observe(context, operation)
        } catch (_: RuntimeException) {
            recover(context)
        }
    }

    private fun observe(context: Context, operation: androidx.work.Operation) {
        operation.result.addListener({
            try {
                operation.result.get()
            } catch (_: Exception) {
                recover(context)
            }
        }, androidx.core.content.ContextCompat.getMainExecutor(context))
    }

    private fun recover(context: Context) {
        // The ticket remains unacknowledged. Periodic reconciliation, boot or
        // the next trigger can repair even a process death before enqueue.
        WidgetLog.warning(context, "refresh enqueue failed; retaining demand")
        runCatching { schedulePeriodic(context) }
    }

    /**
     * Cancels the queued refresh for one source.
     *
     * Called when the last instance showing that source is removed: without it a
     * request already in the queue would still run, and fetch for a home screen
     * that no longer shows it.
     */
    @Synchronized
    fun cancelSource(context: Context, address: WidgetAddress) {
        val manager = WorkManager.getInstance(context)
        manager.cancelUniqueWork(sourceWorkName(address))
        manager.cancelAllWorkByTag(retryTag(address))
    }

    private fun retryTag(address: WidgetAddress) = "widget-retry-" + address.sourceIdentifier

    @Synchronized
    internal fun retry(context: Context, address: WidgetAddress, product: Int, delay: Long) {
        if (!WidgetStore.open(context).hasInstanceFor(address)) return
        val tag = retryTag(address)
        val request = OneTimeWorkRequestBuilder<WeatherWidgetRefreshWorker>()
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setInputData(Data.Builder()
                .putString(WeatherWidgetRefreshWorker.KEY_SOURCE, address.sourceIdentifier)
                .putInt(WeatherWidgetRefreshWorker.KEY_RETRY, product).build())
            .setInitialDelay(delay.coerceAtMost(TimeUnit.DAYS.toMillis(1)), TimeUnit.MILLISECONDS)
            .addTag(tag).addTag(workTag).build()
        try {
            observe(context, WorkManager.getInstance(context).enqueueUniqueWork(
                "$tag-$product", ExistingWorkPolicy.REPLACE, request))
        } catch (_: RuntimeException) {
            recover(context)
        }
    }

    /**
     * A cache-only redraw at a future boundary, so the screen can turn stale or
     * flip day/night without a network round trip.
     *
     * Non-exact by construction: WorkManager may deliver it late, and it is only
     * an optimisation on top of the periodic redraw. Nothing depends on it
     * having run.
     *
     * The delay is passed through uncapped. The earlier version clamped it to 60
     * seconds, which turned every boundary — however far away — into a redraw
     * every minute, and each redraw read the store and re-inflated three
     * `RemoteViews`.
     */
    fun scheduleLocalRerender(context: Context, delayMilliseconds: Long, since: Long? = null) {
        val request = OneTimeWorkRequestBuilder<WeatherWidgetRefreshWorker>()
            .setInitialDelay(delayMilliseconds.coerceAtLeast(0), TimeUnit.MILLISECONDS)
            .setInputData(
                Data.Builder()
                    .putBoolean(WeatherWidgetRefreshWorker.KEY_LOCAL_ONLY, true)
                    .putLong(WeatherWidgetRefreshWorker.KEY_BOUNDARY, since ?: -1)
                    .build(),
            )
            .addTag(workTag)
            .build()

        WorkManager.getInstance(context).enqueueUniqueWork(
            localRerenderWorkName,
            ExistingWorkPolicy.REPLACE,
            request,
        )
    }

    /**
     * Everything this Widget has queued, and nothing else.
     *
     * Called when the last instance is removed. The per-source one-time work is
     * cancelled by tag because its names are addresses, and enumerating them
     * afterwards is impossible — the instance rows that named them are gone.
     */
    @Synchronized
    fun cancelAll(context: Context) {
        val workManager = WorkManager.getInstance(context)
        workManager.cancelUniqueWork(periodicWorkName)
        workManager.cancelUniqueWork(allSourcesWorkName)
        workManager.cancelUniqueWork(localRerenderWorkName)
        workManager.cancelAllWorkByTag(workTag)
    }

    fun cancelPeriodic(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(periodicWorkName)
    }
}
