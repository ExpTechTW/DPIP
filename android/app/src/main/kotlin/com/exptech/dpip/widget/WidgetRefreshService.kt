package com.exptech.dpip.widget

import android.content.Context

/** The outcome of one refresh, mirroring `CurrentWeatherWidgetRefreshResult`. */
enum class WidgetRefreshResult {
    Refreshed,
    Cached,
    Unchanged,
    NotRequested,
    Ineligible,
    Invalidated,
    Superseded,
    NoObservation,
    Unavailable,
    Failed,

    /**
     * The run was stopped before it could land anything.
     *
     * Its own result, not `Superseded`: nothing was attempted, so there is no
     * ordering to report — and the worker must not treat it as a transient
     * failure worth retrying, because the replacement run is the retry.
     */
    Cancelled,
}

internal data class WidgetProductResults(val current: WidgetRefreshResult, val forecast: WidgetRefreshResult)

/** Where an address's query point comes from, or why it has none. */
sealed interface LocationResolution {
    data class Resolved(val location: ResolvedWeatherLocation) : LocationResolution

    /** The position cannot be trusted now; keep the snapshot and say why. */
    data class Degraded(val degradation: WidgetLocationDegradation) : LocationResolution

    /** Nothing to say about the position — a missing catalog entry, say. */
    data object Unavailable : LocationResolution
}

/** Synchronous worker-thread acquisition. Each product can succeed independently. */
class WidgetRefreshService(
    private val context: Context,
    private val store: WidgetStore,
    private val resolveAddress: (WidgetAddress) -> LocationResolution,
    private val synchronizeClock: () -> Boolean,
    private val snapshotTime: () -> WidgetSnapshotTime?,
    private val fetchWeather: (Double, Double) -> RemoteCurrentWeather?,
    private val fetchForecast: (String) -> RemoteForecast,
    private val nowMilliseconds: () -> Long,
    /** The trusted clock, read at commit time so a receipt is dated when it arrives. */
    private val calibratedNowMilliseconds: () -> Long? = { WidgetClock.calibratedNowMilliseconds() },
) {
    /** Direct callers explicitly request an observation. Workers use both outcomes below. */
    fun refresh(
        address: WidgetAddress,
        includeForecast: Boolean,
        answeredDemandVersion: Long? = null,
        isCancelled: () -> Boolean = { false },
    ): WidgetRefreshResult {
        val result = refreshProducts(address, includeForecast, answeredDemandVersion,
            manual = true, isCancelled = isCancelled)
        return if (result.current == WidgetRefreshResult.Unchanged) WidgetRefreshResult.Refreshed else result.current
    }

    internal fun refreshProducts(
        address: WidgetAddress,
        includeForecast: Boolean,
        answeredDemandVersion: Long? = null,
        products: Int = WidgetDemand.BOTH,
        manual: Boolean = false,
        isCancelled: () -> Boolean = { false },
        targetValid: () -> Boolean = { true },
        eligible: (Int) -> Boolean = { true },
        failed: (Int, Long, WidgetWriteToken) -> Unit = { _, _, _ -> },
    ): WidgetProductResults {
        val current = products and WidgetDemand.CURRENT != 0
        val forecast = includeForecast && products and WidgetDemand.FORECAST != 0
        fun unavailable(reason: WidgetRefreshResult) = WidgetProductResults(
            if (current) reason else WidgetRefreshResult.NotRequested,
            if (forecast) reason else WidgetRefreshResult.NotRequested,
        )
        fun valid() = !isCancelled() && targetValid()
        fun rejected() = if (isCancelled()) WidgetRefreshResult.Cancelled else WidgetRefreshResult.Invalidated
        if (!valid()) return unavailable(rejected())
        if (!current && !forecast) return unavailable(WidgetRefreshResult.NotRequested)
        val allowCurrent = current && eligible(WidgetDemand.CURRENT)
        val allowForecast = forecast && eligible(WidgetDemand.FORECAST)
        if (!allowCurrent && !allowForecast) return unavailable(WidgetRefreshResult.Ineligible)

        // Both reservations precede the first network or location wait. No
        // transaction spans either wait. A replacement must revalidate inside
        // that transaction even if it was stopped waiting for the store lock.
        // Resolving Current Location may invalidate both products. Reserve
        // before the fix, but widen the requested mask only after an actual move.
        val mobile = address == WidgetAddress.CurrentLocation
        val tokens = store.beginRefreshWrites(address, allowForecast || (mobile && includeForecast), ::valid)
            ?: return unavailable(if (valid()) WidgetRefreshResult.Failed else rejected())
        fun failure(product: Int, delay: Long) {
            val token = if (product == WidgetDemand.CURRENT) tokens.currentWeather else checkNotNull(tokens.forecast)
            failed(product, delay, token)
        }
        val cached = store.readCurrentWeather(address)?.snapshot
        val cachedForecast = if (allowForecast) store.readForecast(address) else null
        val before = calibratedNowMilliseconds()
        val needsClock = before == null || manual ||
            (allowCurrent && WidgetDeadlines.observationDue(cached, before)) ||
            (allowForecast && WidgetDeadlines.forecastDue(cachedForecast, cached?.regionCode, before))
        val trusted = !needsClock || synchronizeClock()
        if (!valid()) return unavailable(rejected())
        val location = when (val resolution = resolveAddress(address)) {
            is LocationResolution.Resolved -> resolution.location
            is LocationResolution.Degraded -> {
                if (!valid()) return unavailable(rejected())
                store.writeLocationState(address, resolution.degradation, tokens.currentWeather.generation,
                    nowMilliseconds(), ::valid, tokens.currentWeather)
                if (resolution.degradation != WidgetLocationDegradation.Permission &&
                    resolution.degradation != WidgetLocationDegradation.Disabled) {
                    if (allowCurrent) failure(WidgetDemand.CURRENT, 0)
                    if (allowForecast) failure(WidgetDemand.FORECAST, 0)
                }
                return unavailable(WidgetRefreshResult.Unavailable)
            }
            LocationResolution.Unavailable -> return unavailable(WidgetRefreshResult.Unavailable)
        }
        if (location.address != address) return unavailable(WidgetRefreshResult.Invalidated)
        WidgetLog.info(context, "position resolved source=${address.sourceIdentifier} region=${location.regionCode}")
        val now = if (trusted) calibratedNowMilliseconds() else null
        val sameRegion = cached?.regionCode == location.regionCode
        val moved = mobile && !sameRegion
        if (mobile && sameRegion) store.confirmLocation(tokens.currentWeather, location.regionCode, ::valid)
        fun fetch(product: Int, operation: () -> WidgetRefreshResult): WidgetRefreshResult {
            if (!valid()) return rejected()
            val result = try {
                operation()
            } catch (error: Exception) {
                // Keep the server's hold even if WorkManager stopped the request
                // while a non-cooperative transport was returning the headers.
                val delay = (error as? WidgetHttpException)?.retryAfter ?: 0L
                if (delay > 0 || valid()) failure(product, delay)
                WidgetLog.warning(context, "product=$product failed error=${error.logName()}")
                return if (valid()) WidgetRefreshResult.Failed else rejected()
            }
            if (valid() && result in listOf(WidgetRefreshResult.Failed, WidgetRefreshResult.NoObservation,
                    WidgetRefreshResult.Unavailable)) failure(product, 0)
            return result
        }

        val observation = when {
            !current && !moved -> WidgetRefreshResult.NotRequested
            !(if (current) allowCurrent else eligible(WidgetDemand.CURRENT)) -> WidgetRefreshResult.Ineligible
            !manual && sameRegion && !WidgetDeadlines.observationDue(cached, now) &&
                store.readLocationState(address) == null -> WidgetRefreshResult.Cached
            else -> fetch(WidgetDemand.CURRENT) {
                val remote = fetchWeather(location.latitude, location.longitude)
                    ?: return@fetch WidgetRefreshResult.NoObservation
                if (!valid()) return@fetch rejected()
                val time = if (trusted) snapshotTime() else null
                if (remote.time !in 1..253402300799L ||
                    (time != null && remote.time > time.calibratedNowUnixMilliseconds / 1000 + 120)
                ) return@fetch WidgetRefreshResult.Failed
                val value = snapshot(remote, location, time ?: WidgetSnapshotTime(remote.time * 1_000, 0))
                val result = store.commitCurrentWeather(
                    token = tokens.currentWeather,
                    snapshot = value,
                    writtenAt = nowMilliseconds(),
                    locationStateAfterCommit = if (address is WidgetAddress.CurrentLocation) {
                        LocationStateWrite.Set(null)
                    } else LocationStateWrite.Keep,
                    pairedForecast = tokens.forecast,
                    isStillValid = ::valid,
                )
                when {
                    result != WidgetWriteResult.Written && !valid() -> rejected()
                    result == WidgetWriteResult.Written && sameRegion && cached.observationTime == remote.time ->
                        WidgetRefreshResult.Unchanged
                    else -> result.outcome()
                }
            }
        }
        val hourly = when {
            !forecast && !(moved && includeForecast) -> WidgetRefreshResult.NotRequested
            !(if (forecast) allowForecast else eligible(WidgetDemand.FORECAST)) -> WidgetRefreshResult.Ineligible
            moved && observation != WidgetRefreshResult.Refreshed && cached != null ->
                WidgetRefreshResult.Invalidated
            !valid() -> rejected()
            !trusted || calibratedNowMilliseconds() == null -> {
                failure(WidgetDemand.FORECAST, 0)
                WidgetRefreshResult.Unavailable
            }
            else -> fetch(WidgetDemand.FORECAST) {
                refreshForecast(location, checkNotNull(tokens.forecast), answeredDemandVersion, ::valid)
            }
        }
        return WidgetProductResults(observation, hourly)
    }

    private fun WidgetWriteResult.outcome() = when (this) {
        WidgetWriteResult.Written -> WidgetRefreshResult.Refreshed
        WidgetWriteResult.Failed -> WidgetRefreshResult.Failed
        WidgetWriteResult.Superseded -> WidgetRefreshResult.Superseded
    }

    private fun refreshForecast(
        location: ResolvedWeatherLocation,
        token: WidgetWriteToken,
        demand: Long?,
        valid: () -> Boolean,
    ): WidgetRefreshResult {
        val cached = store.readForecast(location.address)
        if (!WidgetDeadlines.forecastDue(cached, location.regionCode, calibratedNowMilliseconds())) {
            if (demand != null) {
                store.clearAnsweredForecastDemand(location.address, demand, nowMilliseconds(), valid, token)
            }
            return WidgetRefreshResult.Cached
        }
        if (!valid()) return WidgetRefreshResult.Cancelled
        val remote = fetchForecast(location.regionCode)
        if (!valid()) return WidgetRefreshResult.Cancelled
        val received = calibratedNowMilliseconds() ?: return WidgetRefreshResult.Unavailable
        val expires = WidgetDeadlines.forecastExpiry(remote.updateTime, received)
        if (remote.points.isEmpty() || remote.updateTime > received + 120_000 || expires <= received) {
            return WidgetRefreshResult.Failed
        }
        // Replaying the same publication across a Taipei hour cannot extend
        // the original receipt's validity.
        // The API may still serve the same publication just after the hour.
        // A genuine new response can revalidate its points, but only until
        // publication + 30 minutes. Never extend a cached receipt on redraw.
        val unchanged = cached?.regionCode == location.regionCode && remote.updateTime == cached.forecast.updateTime
        val wall = nowMilliseconds()
        val snapshot = ForecastSnapshot(
            schemaVersion = WidgetSnapshotDecoder.forecastSchemaVersion,
            sourceIdentifier = token.sourceIdentifier,
            regionCode = location.regionCode,
            updateTime = remote.updateTime,
            receivedAt = wall,
            points = remote.points,
        )
        val result = store.commitForecast(token, snapshot, received, expires, wall, demand, valid)
        return if (unchanged && result == WidgetWriteResult.Written) WidgetRefreshResult.Unchanged else result.outcome()
    }

    fun snapshot(
        observation: RemoteCurrentWeather,
        location: ResolvedWeatherLocation,
        time: WidgetSnapshotTime,
    ): CurrentWeatherSnapshot {
        val isNight = WidgetSolarTime.isNightAt(
            unixMilliseconds = time.calibratedNowUnixMilliseconds,
            latitude = location.latitude,
            longitude = location.longitude,
        )
        // Seconds, which is the unit `nextDayNightTransitionTime` is stored in
        // on both platforms.
        val nextTransition = WidgetSolarTime.nextDayNightTransitionSecondsAt(
            unixMilliseconds = time.calibratedNowUnixMilliseconds,
            latitude = location.latitude,
            longitude = location.longitude,
        )

        return CurrentWeatherSnapshot(
            schemaVersion = WidgetSnapshotDecoder.currentWeatherSchemaVersion,
            sourceIdentifier = location.address.sourceIdentifier,
            regionCode = location.regionCode,
            regionName = location.regionName,
            observationTime = observation.time,
            stationName = observation.stationName,
            weather = observation.weather,
            weatherCode = observation.weatherCode,
            condition = observation.condition,
            isNight = isNight,
            nextDayNightTransitionTime = nextTransition,
            calibratedTimeOffsetMilliseconds = time.calibratedTimeOffsetMilliseconds,
            temperature = observation.temperature,
            humidity = observation.humidity,
            rain = observation.rain,
            windDirection = observation.windDirection,
            windSpeed = observation.windSpeed,
            apparentTemperature = currentApparentTemperature(
                temperature = observation.temperature,
                humidity = observation.humidity,
                windSpeed = observation.windSpeed,
            ),
        )
    }

    companion object {
        /**
         * The production wiring: real store, real location, real clock, real
         * HTTP. Every collaborator is behind a lambda so a test can replace the
         * one it needs without a device or a network.
         */
        fun create(context: Context): WidgetRefreshService {
            val applicationContext = context.applicationContext
            val store = WidgetStore.open(applicationContext)
            return WidgetRefreshService(
                context = applicationContext,
                store = store,
                resolveAddress = { address -> resolve(applicationContext, store, address) },
                synchronizeClock = { WidgetClock.synchronize() },
                snapshotTime = { WidgetClock.snapshotTime() },
                fetchWeather = { latitude, longitude ->
                    WidgetHttp.fetchCurrentWeather(latitude, longitude)
                },
                fetchForecast = { regionCode -> WidgetHttp.fetchForecast(regionCode) },
                nowMilliseconds = { System.currentTimeMillis() },
            )
        }

        /**
         * The address's query point.
         *
         * A saved town comes from the published catalog and needs no permission.
         * A Current Location is a fix whose age and accuracy were validated, then
         * a township resolved from the whole uncertainty circle; every failure
         * mode becomes a named degradation rather than a substitute location.
         */
        private fun resolve(
            context: Context,
            store: WidgetStore,
            address: WidgetAddress,
        ): LocationResolution {
            return when (address) {
                is WidgetAddress.Saved -> {
                    val catalog = store.findCatalogLocation(address.regionCode)
                    if (catalog == null) {
                        WidgetLog.warning(context, "saved location missing region=${address.regionCode}")
                        LocationResolution.Unavailable
                    } else {
                        ResolvedWeatherLocation.create(
                            address = address,
                            regionCode = catalog.regionCode,
                            regionName = catalog.displayName,
                            latitude = catalog.latitude,
                            longitude = catalog.longitude,
                        )?.let { LocationResolution.Resolved(it) }
                            ?: LocationResolution.Unavailable
                    }
                }

                WidgetAddress.CurrentLocation -> when (val fix = WidgetLocationFix.acquire(context)) {
                    is WidgetLocationFixResult.Acquired -> {
                        val resolver = WidgetTownshipResolver.load(context)
                        val resolved = resolver?.resolve(fix.fix)
                        if (resolved == null) {
                            // In no township, or the uncertainty crosses a
                            // boundary: no township can be claimed for it.
                            WidgetLog.warning(
                                context,
                                "township unresolved accuracy=${fix.fix.accuracyMeters.toInt()}m",
                            )
                            LocationResolution.Degraded(
                                WidgetLocationDegradation.UnresolvedTownship,
                            )
                        } else {
                            WidgetLog.info(
                                context,
                                "position fix accepted region=${resolved.regionCode} " +
                                    "accuracy=${fix.fix.accuracyMeters.toInt()}m " +
                                    "age=${fix.fix.ageMilliseconds / 1_000}s",
                            )
                            LocationResolution.Resolved(resolved)
                        }
                    }

                    else -> LocationResolution.Degraded(fix.degradation!!)
                }
            }
        }
    }
}
