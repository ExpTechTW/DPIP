package com.exptech.dpip.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.os.SystemClock
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.time.LocalDateTime
import java.time.ZoneOffset
import java.util.concurrent.CountDownLatch
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * The refresh's ordering, on the real store.
 *
 * The rule "a late response must not overwrite a newer one" is only worth
 * anything if the *token* is taken before the work that can be overtaken, and
 * that is not visible in a pure function — it is visible here, by letting a
 * refresh's own fetch clear the cache underneath it.
 */
@RunWith(RobolectricTestRunner::class)
class WidgetRefreshServiceTest {
    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private lateinit var store: WidgetStore

    private val currentLocation = WidgetAddress.CurrentLocation
    private val taipei = ZoneOffset.ofHours(8)

    private fun atTaipei(hour: Int, minute: Int): Long =
        LocalDateTime.of(2026, 10, 12, hour, minute).toInstant(taipei).toEpochMilli()

    private fun resolved(regionCode: String, name: String = "第${regionCode}區") =
        ResolvedWeatherLocation.create(
            address = WidgetAddress.CurrentLocation,
            regionCode = regionCode,
            regionName = name,
            latitude = 24.181,
            longitude = 120.645,
        )!!

    private fun observation(time: Long = 1_791_454_316) = RemoteCurrentWeather(
        stationName = "西屯",
        time = time,
        weather = "多雲有雨",
        weatherCode = 206,
        temperature = 27.5,
        humidity = 78,
        rain = 0.4,
        windDirection = "北北西",
        windSpeed = 1.3,
    )

    private fun forecastUpdate(updateTime: Long = 1_791_454_316_000L) = RemoteForecast(
        updateTime = updateTime,
        points = listOf(ForecastPoint("15:00", 27.0, "多雲", 200, 20)),
    )

    private fun service(
        resolve: (WidgetAddress) -> LocationResolution = { LocationResolution.Resolved(resolved("407")) },
        synchronizeClock: () -> Boolean = { true },
        snapshotTime: () -> WidgetSnapshotTime? = { WidgetSnapshotTime(1_791_454_400_000L, 0) },
        fetchWeather: (Double, Double) -> RemoteCurrentWeather? = { _, _ -> observation() },
        fetchForecast: (String) -> RemoteForecast = { forecastUpdate() },
        now: () -> Long = { 1L },
        // The forecast's receipt is dated by this, read after its response; the
        // default follows the injected snapshot time so a test that sets one gets
        // a consistent clock.
        calibratedNow: () -> Long? = { snapshotTime()?.calibratedNowUnixMilliseconds },
    ) = WidgetRefreshService(
        context = context,
        store = store,
        resolveAddress = resolve,
        synchronizeClock = synchronizeClock,
        snapshotTime = snapshotTime,
        fetchWeather = fetchWeather,
        fetchForecast = fetchForecast,
        nowMilliseconds = now,
        calibratedNowMilliseconds = calibratedNow,
    )

    @Before
    fun setUp() {
        context.deleteDatabase(WidgetStore.DATABASE_NAME)
        WidgetStore.resetForTest()
        store = WidgetStore.openUncached(context)
        store.writeCatalog(
            listOf(
                WidgetCatalogLocation.create("407", "西屯區", "臺中市", 24.181, 120.645)!!,
                WidgetCatalogLocation.create("100", "中正區", "臺北市", 25.032, 121.518)!!,
            ),
            1L,
        )
    }

    @After
    fun tearDown() {
        context.deleteDatabase(WidgetStore.DATABASE_NAME)
        WidgetStore.resetForTest()
        WidgetUpdater.resetOptionsProvider()
        WidgetClock.invalidate()
        WidgetLog.resetForTest()
    }

    /**
     * A current-weather row for a township, as the store would hold it.
     *
     * Only the identity and the observation time matter to the ordering rules
     * these tests exercise.
     */
    private fun currentSnapshot(
        regionCode: String,
        observationSeconds: Long = 1_791_454_316,
    ) = CurrentWeatherSnapshot(
        schemaVersion = 7,
        sourceIdentifier = WidgetAddress.CurrentLocation.sourceIdentifier,
        regionCode = regionCode,
        regionName = "第${regionCode}區",
        observationTime = observationSeconds,
        stationName = "西屯",
        weather = "多雲有雨",
        weatherCode = 206,
        condition = WeatherCondition.Rain,
        isNight = false,
        nextDayNightTransitionTime = 0,
        calibratedTimeOffsetMilliseconds = 0,
        temperature = 27.5,
        humidity = 78,
        rain = 0.4,
        windDirection = "北北西",
        windSpeed = 1.3,
        apparentTemperature = 30.2,
    )

    private fun seedForecast(
        regionCode: String,
        updateTime: Long,
        expiresAt: Long,
    ) {
        store.commitForecast(
            token = store.beginForecastWrite(currentLocation)!!,
            forecast = ForecastSnapshot(
                schemaVersion = 1,
                sourceIdentifier = currentLocation.sourceIdentifier,
                regionCode = regionCode,
                updateTime = updateTime,
                receivedAt = updateTime,
                points = listOf(ForecastPoint("15:00", 27.0, "多雲", 200, 20)),
            ),
            receivedCalibratedMilliseconds = updateTime,
            expiresAtMilliseconds = expiresAt,
            writtenAt = 1L,
        )
    }

    @Test
    fun `the token is reserved before the fetch, so a clear during it wins`() {
        // The fetch clears the cache underneath the refresh before answering.
        // If the token were reserved after the fetch — as it was — the commit
        // would be accepted and the cleared data would reappear.
        val result = service(
            fetchWeather = { _, _ ->
                store.clearCurrentWeather()
                observation()
            },
        ).refresh(currentLocation, includeForecast = false)

        assertEquals(WidgetRefreshResult.Superseded, result)
        assertNull(store.readCurrentWeather(currentLocation))
    }

    @Test
    fun `the token is reserved before the clock, so a clear during it wins`() {
        val result = service(
            synchronizeClock = {
                store.clearCurrentWeather()
                true
            },
        ).refresh(currentLocation, includeForecast = false)

        assertEquals(WidgetRefreshResult.Superseded, result)
        assertNull(store.readCurrentWeather(currentLocation))
    }

    @Test
    fun `an older township cannot overwrite a newer one that landed while it waited`() {
        val inFlight = CountDownLatch(1)
        val released = CountDownLatch(1)

        // The first refresh reserves, resolves to township 407, and parks inside
        // its fetch.
        CheckedTestThreads().use { threads ->
            try {
                val slow = threads.start("older township refresh") {
                    service(
                        resolve = { LocationResolution.Resolved(resolved("407")) },
                        fetchWeather = { _, _ ->
                            inFlight.countDown()
                            assertTrue("older fetch was not released", released.await(10, TimeUnit.SECONDS))
                            observation(time = 1_791_454_400)
                        },
                    ).refresh(currentLocation, includeForecast = false).also {
                        assertEquals(WidgetRefreshResult.Superseded, it)
                    }
                }
                assertTrue(inFlight.await(10, TimeUnit.SECONDS))

                // The device moves to township 100 and a second refresh completes.
                val fast = service(
                    resolve = { LocationResolution.Resolved(resolved("100")) },
                    fetchWeather = { _, _ -> observation(time = 1_791_454_300) },
                ).refresh(currentLocation, includeForecast = false)
                assertEquals(WidgetRefreshResult.Refreshed, fast)

                released.countDown()
                threads.await(slow)

                // The older acquisition must not replace the newer township.
                val stored = store.readCurrentWeather(currentLocation)!!
                assertEquals("100", stored.snapshot.regionCode)
            } finally {
                released.countDown()
            }
        }
    }

    @Test
    fun `a clear during the current-weather fetch fences the forecast too`() {
        // Only the forecast cache is cleared: the current weather still lands,
        // and its refresh's forecast token was reserved with it, so the forecast
        // commit is refused as well.
        val result = service(
            fetchWeather = { _, _ ->
                store.clearForecast()
                observation()
            },
        ).refresh(currentLocation, includeForecast = true)

        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertNull(store.readForecast(currentLocation))
    }

    @Test
    fun `a forecast lands with the same refresh identity`() {
        val result = service().refresh(currentLocation, includeForecast = true)
        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertEquals("407", store.readForecast(currentLocation)!!.forecast.regionCode)
    }

    @Test
    fun `a failed clock keeps a newer observation without guessing forecast validity`() {
        assertEquals(
            WidgetRefreshResult.Refreshed,
            service().refresh(currentLocation, includeForecast = false),
        )

        val result = service(synchronizeClock = { false }, snapshotTime = { null },
            fetchWeather = { _, _ -> observation(1_791_454_317) },
            fetchForecast = { error("No trusted receipt") })
            .refresh(currentLocation, includeForecast = true)

        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertNull(store.readForecast(currentLocation))
        assertEquals(1_791_454_317L, store.readCurrentWeather(currentLocation)!!.snapshot.observationTime)
    }

    @Test fun stoppingTheClockOwnerDoesNotStopAnotherSource() = cancelDuringClock(cancelOwner = true)

    @Test fun stoppingAClockWaiterDoesNotStopTheOwner() = cancelDuringClock(cancelOwner = false)

    private fun cancelDuringClock(cancelOwner: Boolean) {
        val started = CountDownLatch(1)
        val release = CountDownLatch(1)
        val stopped = AtomicBoolean()
        val calls = AtomicInteger()
        val clock = CalibratedClock({ 0L }, { 0L })
        val sync = WidgetClockSync(clock, { 0L }, {
            calls.incrementAndGet()
            started.countDown()
            check(release.await(10, TimeUnit.SECONDS))
            null
        }, { calls.incrementAndGet(); null }, clock::installAt)
        val owner = WidgetAddress.Saved("407")
        val waiter = WidgetAddress.Saved("100")
        val cancelled = if (cancelOwner) owner else waiter
        val live = if (cancelOwner) waiter else owner
        val service = service(
            resolve = { address ->
                check(address == live)
                LocationResolution.Resolved(resolved(live.regionCode).copy(address = live))
            },
            synchronizeClock = sync::synchronize,
            snapshotTime = clock::snapshotTime,
            fetchForecast = { error("No trusted receipt") },
        )
        fun refresh(address: WidgetAddress) {
            val result = service.refreshProducts(address, true, isCancelled = { address == cancelled && stopped.get() })
            val expected = if (address == cancelled) {
                WidgetProductResults(WidgetRefreshResult.Cancelled, WidgetRefreshResult.Cancelled)
            } else {
                WidgetProductResults(WidgetRefreshResult.Refreshed, WidgetRefreshResult.Unavailable)
            }
            assertEquals(expected, result)
        }
        CheckedTestThreads().use { threads ->
            val first = threads.start("clock owner") { refresh(owner) }
            val second: Thread
            try {
                assertTrue(started.await(10, TimeUnit.SECONDS))
                second = threads.start("clock waiter") { refresh(waiter) }
                threads.awaitBlockedIn(second, WidgetClockSync::class.java.name, "synchronize")
                stopped.set(true)
            } finally {
                release.countDown()
            }
            threads.await(first)
            threads.await(second)
        }
        assertEquals(4, calls.get())
        assertNull(store.readCurrentWeather(cancelled))
        assertEquals(observation().time, store.readCurrentWeather(live)?.snapshot?.observationTime)
        assertNull(store.readForecast(live))
    }

    @Test
    fun `a failed fetch leaves the previous snapshot alone`() {
        service().refresh(currentLocation, includeForecast = false)

        val result = service(fetchWeather = { _, _ -> throw WidgetHttpException("boom") })
            .refresh(currentLocation, includeForecast = false)

        assertEquals(WidgetRefreshResult.Failed, result)
        assertEquals(1_791_454_316L, store.readCurrentWeather(currentLocation)!!.snapshot.observationTime)
    }

    @Test
    fun `no observation is its own outcome and writes nothing`() {
        val result = service(fetchWeather = { _, _ -> null })
            .refresh(currentLocation, includeForecast = false)
        assertEquals(WidgetRefreshResult.NoObservation, result)
        assertNull(store.readCurrentWeather(currentLocation))
    }

    @Test
    fun `a degraded position records the reason and keeps the snapshot`() {
        service().refresh(currentLocation, includeForecast = false)

        val result = service(
            resolve = { LocationResolution.Degraded(WidgetLocationDegradation.Disabled) },
        ).refresh(currentLocation, includeForecast = false)

        assertEquals(WidgetRefreshResult.Unavailable, result)
        assertEquals(
            WidgetLocationDegradation.Disabled,
            store.readLocationState(currentLocation),
        )
        // The last known observation is still on screen.
        assertEquals(1_791_454_316L, store.readCurrentWeather(currentLocation)!!.snapshot.observationTime)
    }

    @Test
    fun `a fix that cannot be trusted records its own reason`() {
        val result = service(
            resolve = { LocationResolution.Degraded(WidgetLocationDegradation.UnresolvedTownship) },
        ).refresh(currentLocation, includeForecast = false)

        assertEquals(WidgetRefreshResult.Unavailable, result)
        assertEquals(
            WidgetLocationDegradation.UnresolvedTownship,
            store.readLocationState(currentLocation),
        )
    }

    @Test
    fun `the degradation is only cleared by a commit that lands`() {
        store.writeLocationState(currentLocation, WidgetLocationDegradation.Permission, 1L, 1L)

        // The position resolves and the clock is fine, but the fetch returns
        // nothing, so no commit lands and the notice must stay.
        assertEquals(
            WidgetRefreshResult.NoObservation,
            service(fetchWeather = { _, _ -> null }).refresh(currentLocation, false),
        )
        assertEquals(
            WidgetLocationDegradation.Permission,
            store.readLocationState(currentLocation),
        )

        // Only a landed observation clears it.
        assertEquals(
            WidgetRefreshResult.Refreshed,
            service().refresh(currentLocation, false),
        )
        assertNull(store.readLocationState(currentLocation))
    }

    @Test
    fun `a later refresh recovers a temporary location failure without app intervention`() {
        for (degradation in listOf(WidgetLocationDegradation.Unavailable, WidgetLocationDegradation.UnusableFix,
            WidgetLocationDegradation.UnresolvedTownship)) {
            val cached = store.readCurrentWeather(currentLocation)
            assertEquals(
                WidgetRefreshResult.Unavailable,
                service(resolve = { LocationResolution.Degraded(degradation) })
                    .refresh(currentLocation, includeForecast = false),
            )
            assertEquals(degradation, store.readLocationState(currentLocation))
            assertEquals(cached, store.readCurrentWeather(currentLocation))

            assertEquals(
                WidgetRefreshResult.Refreshed,
                service().refresh(currentLocation, includeForecast = false),
            )
            assertNull(store.readLocationState(currentLocation))
            assertEquals("407", store.readCurrentWeather(currentLocation)!!.snapshot.regionCode)
        }
    }

    @Test
    fun `the snapshot records a transition in seconds, not milliseconds`() {
        service().refresh(currentLocation, includeForecast = false)

        val snapshot = store.readCurrentWeather(currentLocation)!!.snapshot
        // A Unix-seconds value for 2026 is around 1.79e9; milliseconds would be
        // three orders of magnitude larger.
        assertTrue(
            "transition is not Unix seconds: ${snapshot.nextDayNightTransitionTime}",
            snapshot.nextDayNightTransitionTime in 1_700_000_000L..2_200_000_000L,
        )
        assertTrue(
            "observation is not Unix seconds: ${snapshot.observationTime}",
            snapshot.observationTime in 1_700_000_000L..2_200_000_000L,
        )
        // And the day/night transition belongs to the same day as the
        // observation, which a 1000× error would not be.
        val delta = snapshot.nextDayNightTransitionTime - snapshot.observationTime
        assertTrue("transition should be within a day, was ${delta}s", delta in -86_400..86_400)
    }

    @Test
    fun `the forecast receipt is dated when its response arrives`() {
        // The response lands after the Taipei hour has turned. Dating the receipt
        // from the moment the weather fetch started would put it in the previous
        // hour, and the deadline — the earlier of publication + 30 min and the
        // next hourly boundary — would then be an hour too early.
        val publish = atTaipei(14, 50)
        var clock = atTaipei(14, 58)
        val service = service(
            fetchWeather = { _, _ -> observation() },
            fetchForecast = {
                // Reading the clock inside the fetch stands in for the wall time
                // the response takes.
                clock = atTaipei(15, 2)
                RemoteForecast(
                    updateTime = publish,
                    points = listOf(ForecastPoint("16:00", 27.0, "多雲", 200, 20)),
                )
            },
            calibratedNow = { clock },
        )

        assertEquals(WidgetRefreshResult.Refreshed, service.refresh(currentLocation, true))

        assertEquals(
            "the deadline must be taken from the receipt, not from before the request",
            atTaipei(15, 20),
            store.readForecast(currentLocation)!!.expiresAtMilliseconds,
        )
    }

    @Test
    fun `an expired forecast stays expired when the device clock is moved`() {
        // Accepted at 14:55 calibrated, published at 14:50: the next Taipei hour
        // (15:00) is nearer than publication + 30 minutes, so that is the
        // deadline the commit records.
        val accepted = atTaipei(14, 55)
        val publish = atTaipei(14, 50)
        service(
            snapshotTime = { WidgetSnapshotTime(accepted, 0) },
            fetchWeather = { _, _ -> observation() },
            fetchForecast = {
                RemoteForecast(
                    updateTime = publish,
                    points = listOf(ForecastPoint("15:00", 27.0, "多雲", 200, 20)),
                )
            },
        ).refresh(currentLocation, includeForecast = true)

        assertEquals(atTaipei(15, 0), store.readForecast(currentLocation)!!.expiresAtMilliseconds)

        // The user moves the device clock back forty minutes; the next weather
        // refresh records a new offset, and its forecast fetch fails, so the
        // stored forecast is still the one from before.
        val movedOffset = 40 * 60 * 1_000L
        val later = service(
            snapshotTime = { WidgetSnapshotTime(atTaipei(15, 5), movedOffset) },
            fetchWeather = { _, _ -> observation(time = 1_791_454_700) },
            fetchForecast = { throw WidgetHttpException("offline") },
        )
        assertEquals(
            WidgetRefreshResult.Refreshed,
            // The forecast is asked for again and its fetch fails, so the entry
            // from before is the one still on screen — which is the case a
            // recomputed deadline would have expired-and-revived.
            later.refresh(currentLocation, includeForecast = true),
        )

        assertEquals(
            "the recorded deadline must not move",
            atTaipei(15, 0),
            store.readForecast(currentLocation)!!.expiresAtMilliseconds,
        )
        assertEquals(
            movedOffset,
            store.readCurrentWeather(currentLocation)!!.snapshot.calibratedTimeOffsetMilliseconds,
        )

        // And the screen agrees: five minutes past the deadline it is gone.
        val presentation = WidgetPresenter.present(
            sizeClass = WidgetSizeClass.Medium,
            strings = WidgetUpdater.strings(context),
            address = currentLocation,
            locationName = "西屯區",
            stored = store.readCurrentWeather(currentLocation),
            forecast = store.readForecast(currentLocation),
            locationDegradation = null,
            isCatalogMember = true,
            calibratedNowMilliseconds = atTaipei(15, 5),
            latitude = 24.181,
            longitude = 120.645,
            availableHeightDp = 250,
        )
        assertTrue(
            "a forecast past its recorded deadline must not be drawn",
            presentation.forecast.isEmpty(),
        )
    }

    @Test
    fun `a resolved position is logged without its coordinates`() {
        val log = RecordingLog()
        WidgetLog.overrideSink = { log }

        service().refresh(currentLocation, includeForecast = false)

        assertTrue("expected a resolved line in ${log.lines}", log.contains("position resolved source=current-location region=407"))
        // The diagnostic carries the region, the accuracy and the age — never the
        // coordinate, which would turn a log into a location record.
        assertTrue(
            "coordinates leaked into ${log.lines}",
            log.lines.none { it.contains("24.1") || it.contains("120.6") },
        )
    }

    @Test
    fun `many refreshes of one source keep one ordering counter`() {
        val counter = AtomicInteger()
        repeat(3) {
            assertEquals(
                WidgetRefreshResult.Refreshed,
                service(now = { counter.incrementAndGet().toLong() })
                    .refresh(currentLocation, includeForecast = false),
            )
        }
        // The newest observation is the one on screen, and the counter only ever
        // moved forward.
        assertEquals(1_791_454_316L, store.readCurrentWeather(currentLocation)!!.snapshot.observationTime)
    }

    // ── A run that was stopped leaves nothing for the run that replaced it ──

    @Test
    fun `a run stopped before it starts touches nothing`() {
        var resolved = false
        val result = service(
            resolve = { resolved = true; LocationResolution.Resolved(resolved("407")) },
        ).refresh(currentLocation, includeForecast = true, isCancelled = { true })

        assertEquals(WidgetRefreshResult.Cancelled, result)
        assertFalse("a stopped run must not spend a location fix", resolved)
        assertNull(store.readCurrentWeather(currentLocation))
    }

    @Test
    fun `a run stopped while its weather fetch is in flight lands nothing`() {
        val stop = AtomicBoolean(false)
        var forecastFetches = 0
        store.setForecastDemand(currentLocation, demand = true, updatedAt = 1L)
        val demandVersion = store.readForecastDemandVersion(currentLocation)

        val result = service(
            fetchWeather = { _, _ ->
                // The replacement cancels this run while its fetch is parked.
                stop.set(true)
                observation()
            },
            fetchForecast = { forecastFetches++; forecastUpdate() },
        ).refresh(
            currentLocation,
            includeForecast = true,
            answeredDemandVersion = demandVersion,
            isCancelled = { stop.get() },
        )

        assertEquals(WidgetRefreshResult.Cancelled, result)
        assertNull(store.readCurrentWeather(currentLocation))
        assertNull(store.readForecast(currentLocation))
        assertEquals("a stopped run must not fetch the forecast", 0, forecastFetches)
        assertTrue(
            "a stopped run must not clear the demand its replacement will answer",
            store.hasForecastDemand(currentLocation),
        )
    }

    @Test
    fun `a run stopped while its forecast fetch is in flight keeps the demand raised`() {
        val stop = AtomicBoolean(false)
        store.setForecastDemand(currentLocation, demand = true, updatedAt = 1L)
        val demandVersion = store.readForecastDemandVersion(currentLocation)

        val result = service(
            fetchForecast = { stop.set(true); forecastUpdate() },
        ).refresh(
            currentLocation,
            includeForecast = true,
            answeredDemandVersion = demandVersion,
            isCancelled = { stop.get() },
        )

        // The observation landed before the stop, so that part stands.
        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertNotNull(store.readCurrentWeather(currentLocation))
        assertNull("a stopped run must not commit its forecast", store.readForecast(currentLocation))
        assertTrue(
            "a stopped run must not answer the demand it never committed",
            store.hasForecastDemand(currentLocation),
        )
    }

    // ── The forecast is decided against the township this round resolved ──

    @Test
    fun `a fresh forecast for the township the device just left does not stop this round's fetch`() {
        // The cache names township A and its forecast is fresh, but this round's
        // position resolves to B. The reservation is made before the resolve, so
        // the fetch can only be decided here — against B.
        store.commitCurrentWeather(
            token = store.beginCurrentWeatherWrite(currentLocation)!!,
            snapshot = currentSnapshot("407"),
            writtenAt = 1L,
        )
        seedForecast(
            regionCode = "407",
            updateTime = 1_791_454_400_000L,
            expiresAt = 1_791_457_200_000L,
        )

        val fetched = ArrayList<String>()
        val result = service(
            resolve = { LocationResolution.Resolved(resolved("100")) },
            fetchForecast = { region -> fetched.add(region); forecastUpdate() },
        ).refresh(currentLocation, includeForecast = true)

        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertEquals("the same round must fetch the township it resolved to", listOf("100"), fetched)
        assertEquals("100", store.readForecast(currentLocation)!!.forecast.regionCode)
    }

    @Test
    fun `a fresh forecast for the resolved township is not fetched again`() {
        store.commitCurrentWeather(
            token = store.beginCurrentWeatherWrite(currentLocation)!!,
            snapshot = currentSnapshot("407"),
            writtenAt = 1L,
        )
        seedForecast(
            regionCode = "407",
            updateTime = 1_791_454_400_000L,
            expiresAt = 1_791_457_200_000L,
        )

        var forecastFetches = 0
        val result = service(
            fetchForecast = { forecastFetches++; forecastUpdate() },
        ).refresh(currentLocation, includeForecast = true)

        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertEquals("a forecast for the same township inside its deadline needs no fetch", 0, forecastFetches)
        assertEquals("407", store.readForecast(currentLocation)!!.forecast.regionCode)
    }

    @Test
    fun `a kept forecast retires the demand that asked for it`() {
        // The leak: this path returns before `commitForecast`, the only other
        // place the demand clears. Left raised it is permanent — `wantsForecast`
        // reads it on every later options change, so each one reserves a ticket
        // and re-fetches a forecast that is already stored, including after a
        // resize back down to a size that draws none.
        store.commitCurrentWeather(
            token = store.beginCurrentWeatherWrite(currentLocation)!!,
            snapshot = currentSnapshot("407"),
            writtenAt = 1L,
        )
        seedForecast(
            regionCode = "407",
            updateTime = 1_791_454_400_000L,
            expiresAt = 1_791_457_200_000L,
        )
        store.setForecastDemand(currentLocation, demand = true, updatedAt = 1L)
        val demandVersion = store.readForecastDemandVersion(currentLocation)

        var forecastFetches = 0
        val result = service(
            fetchForecast = { forecastFetches++; forecastUpdate() },
        ).refresh(
            currentLocation,
            includeForecast = true,
            answeredDemandVersion = demandVersion,
        )

        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertEquals(0, forecastFetches)
        assertFalse(
            "the cache is the answer, so the demand must not outlive it",
            store.hasForecastDemand(currentLocation),
        )
    }

    @Test
    fun `a demand raised while the run was deciding survives a kept forecast`() {
        // The version fence, on this path too: a resize that asked for a forecast
        // after this run read its arguments is a question the cache has not been
        // checked against, so it must stay raised for the next run.
        store.commitCurrentWeather(
            token = store.beginCurrentWeatherWrite(currentLocation)!!,
            snapshot = currentSnapshot("407"),
            writtenAt = 1L,
        )
        seedForecast(
            regionCode = "407",
            updateTime = 1_791_454_400_000L,
            expiresAt = 1_791_457_200_000L,
        )
        store.setForecastDemand(currentLocation, demand = true, updatedAt = 1L)
        val staleVersion = store.readForecastDemandVersion(currentLocation)
        store.setForecastDemand(currentLocation, demand = true, updatedAt = 2L)

        val result = service().refresh(
            currentLocation,
            includeForecast = true,
            answeredDemandVersion = staleVersion,
        )

        assertEquals(WidgetRefreshResult.Refreshed, result)
        assertTrue(
            "a newer ask is not answered by the run that never saw it",
            store.hasForecastDemand(currentLocation),
        )
    }

    // ── Calibration does not depend on getting a background fix ──

    @Test
    fun `a foreground-only position still calibrates the clock and the screen shows the fresh observation`() {
        WidgetClock.invalidate()
        val now = atTaipei(14, 20)
        // The app published a fresh observation while it was in the foreground;
        // the headless refresh cannot get a fix, but that must not stop the clock.
        store.writeInstance(7, WidgetAddress.CurrentLocation, null, 1L)
        store.commitCurrentWeather(
            token = store.beginCurrentWeatherWrite(WidgetAddress.CurrentLocation)!!,
            snapshot = currentSnapshot("407", observationSeconds = atTaipei(14, 18) / 1_000),
            writtenAt = 1L,
        )

        val result = service(
            resolve = { LocationResolution.Degraded(WidgetLocationDegradation.Permission) },
            synchronizeClock = {
                WidgetClock.installForTest(now, SystemClock.elapsedRealtime())
                true
            },
        ).refresh(WidgetAddress.CurrentLocation, includeForecast = false)

        assertEquals(WidgetRefreshResult.Unavailable, result)
        assertNotNull(
            "a degraded fix must still leave the clock anchored",
            WidgetClock.calibratedNowMilliseconds(),
        )
        assertEquals(
            WidgetLocationDegradation.Permission,
            store.readLocationState(WidgetAddress.CurrentLocation),
        )

        // The real production presentation, at the metadata's own minimum size.
        WidgetUpdater.optionsProvider = { _, id ->
            android.os.Bundle().apply {
                if (id == 7) {
                    putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110)
                    putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110)
                }
            }
        }
        val presentation = WidgetUpdater.presentation(context, 7, 110, 110)

        assertFalse(
            "an anchored clock must let a fresh observation be shown as fresh",
            presentation.isStale,
        )
        assertEquals(WidgetDisplayState.NeedsApp, presentation.state)
        assertNotNull("the observation time must still be drawn", presentation.observationTimeMillis)
        assertEquals(
            WidgetUpdater.strings(context).needsApp,
            presentation.badgeText,
        )
    }

    @Test fun admitAndRetryOnlyTheMissingProduct() {
        var observations = 0
        var forecasts = 0
        val failures = mutableListOf<Pair<Int, Long>>()
        val sut = service(
            fetchWeather = { _, _ -> observations++; observation() },
            fetchForecast = {
                if (++forecasts == 1) throw WidgetHttpException("throttled", 90000)
                forecastUpdate()
            },
        )
        val start = System.nanoTime()
        val first = sut.refreshProducts(currentLocation, true, failed = { p, d, _ -> failures.add(p to d) })
        assertEquals(WidgetProductResults(WidgetRefreshResult.Refreshed, WidgetRefreshResult.Failed), first)
        assertEquals(listOf(WidgetDemand.FORECAST to 90000L), failures)
        assertEquals(WidgetRefreshResult.Ineligible, sut.refreshProducts(currentLocation, true,
            eligible = { it != WidgetDemand.FORECAST }).forecast)
        assertEquals(WidgetRefreshResult.Refreshed, sut.refreshProducts(currentLocation, true,
            products = WidgetDemand.FORECAST).forecast)
        repeat(24) {
            assertEquals(WidgetProductResults(WidgetRefreshResult.Cached, WidgetRefreshResult.Cached),
                sut.refreshProducts(currentLocation, true))
        }
        println("PHASE33 cold+hold+retry+24cache current=$observations forecast=$forecasts ms=${(System.nanoTime() - start) / 1e6}")
        assertEquals(1, observations)
        assertEquals(2, forecasts)
        val manual = sut.refreshProducts(currentLocation, true, manual = true)
        assertEquals(WidgetRefreshResult.Unchanged, manual.current)
        assertEquals(2, observations)
        assertEquals(2, forecasts)
    }

    @Test fun failedObservationDoesNotDiscardAnIndependentForecast() {
        val sut = service(fetchWeather = { _, _ -> throw WidgetHttpException("offline") })
        assertEquals(WidgetProductResults(WidgetRefreshResult.Failed, WidgetRefreshResult.Refreshed),
            sut.refreshProducts(currentLocation, true))
        assertNotNull(store.readForecast(currentLocation))
        assertNull(store.readCurrentWeather(currentLocation))
    }

    @Test fun locationRoundTripRejectsBothOldResponsesEvenWithNewerTimestamps() {
        fun publish(region: String) {
            assertEquals(WidgetWriteResult.Written, store.commitCurrentWeather(
                store.beginCurrentWeatherWrite(currentLocation)!!, currentSnapshot(region), 1))
        }
        publish("407")
        val result = service(fetchWeather = { _, _ ->
            publish("100")
            publish("407")
            observation(1_791_454_399L)
        }).refreshProducts(currentLocation, true, manual = true)
        assertEquals(WidgetRefreshResult.Superseded, result.current)
        assertEquals(WidgetRefreshResult.Superseded, result.forecast)
        assertNull(store.readForecast(currentLocation))
    }

    @Test fun cancelledDegradationAndMissingTargetCannotAcquireAuthority() {
        var stopped = false
        val sut = service(resolve = {
            stopped = true
            LocationResolution.Degraded(WidgetLocationDegradation.Permission)
        })
        assertEquals(WidgetRefreshResult.Invalidated,
            sut.refreshProducts(currentLocation, true, targetValid = { false }).current)
        assertEquals(WidgetRefreshResult.Cancelled,
            sut.refreshProducts(currentLocation, true, isCancelled = { stopped }).current)
        assertNull(store.readLocationState(currentLocation))
        assertNull(store.beginRefreshWrites(currentLocation, true) { false })
        assertEquals(2, store.beginCurrentWeatherWrite(currentLocation)!!.generation.toInt())
    }

    @Test fun cancelledHttpResponsePreservesServerHoldAndCannotPublish() {
        var stopped = false
        var delay = 0L
        val result = service(fetchWeather = { _, _ ->
            stopped = true
            throw WidgetHttpException("429", 120000)
        }).refreshProducts(currentLocation, true, isCancelled = { stopped }, failed = { _, d, _ -> delay = d })
        assertEquals(120000L, delay)
        assertEquals(WidgetRefreshResult.Cancelled, result.current)
        assertNull(store.readCurrentWeather(currentLocation))
        assertNull(store.readForecast(currentLocation))
    }

    @Test fun retryIsolationMonotonicAndMissingBoot() {
        val product = WidgetDemand.CURRENT
        val start = RetryTime("7", 100, 1000)
        store.recordFailure(currentLocation, product, start, 90000)
        val reopened = WidgetStore.openUncached(context)
        assertNull(reopened.retry(currentLocation, WidgetDemand.FORECAST, start))
        assertNull(reopened.retry(WidgetAddress.Saved("407"), product, start))
        fun remaining(now: RetryTime) = reopened.retry(currentLocation, product, now)!!.remaining(now)
        assertEquals(89000L, remaining(RetryTime("7", 1100, 999999999)))
        assertEquals(88000L, remaining(RetryTime("7", 2100, 10)))
        assertEquals(89000L, remaining(RetryTime("8", 900000, 2000)))
        assertEquals(88000L, remaining(RetryTime("process-a", 910000, 3000)))
        assertEquals(88000L, remaining(RetryTime("process-b", 0, 10)))
        assertEquals(0L, remaining(RetryTime("process-b", 88000, 0)))
        assertEquals(90000L, WidgetHttp.retryAfter("90", null))
        assertEquals(30000L, WidgetHttp.retryAfter("Thu, 01 Jan 1970 00:00:30 GMT", 0))
        assertEquals(0L, WidgetHttp.retryAfter("invalid", null))
    }

    @Test fun concurrentRequestsShareOnlyIdenticalProducts() {
        val flights = WidgetHttpFlights()
        val started = CountDownLatch(1)
        val release = CountDownLatch(1)
        val readers = java.util.concurrent.Executors.newFixedThreadPool(2)
        val key = WidgetApi.forecastUrl("407")
        try {
            val owner = readers.submit<String> {
                flights.get(key) {
                    started.countDown()
                    check(release.await(5, TimeUnit.SECONDS))
                    "407"
                }
            }
            assertTrue(started.await(5, TimeUnit.SECONDS))
            val waiter = java.util.concurrent.atomic.AtomicReference<Thread>()
            val joined = readers.submit<String> {
                waiter.set(Thread.currentThread())
                flights.get(key) { error("duplicate GET") }
            }
            assertEquals("100", flights.get(WidgetApi.forecastUrl("100")) { "100" })
            val limit = System.nanoTime() + TimeUnit.SECONDS.toNanos(3)
            while (waiter.get()?.state != Thread.State.WAITING && System.nanoTime() < limit) Thread.yield()
            release.countDown()
            assertEquals("407", joined.get(5, TimeUnit.SECONDS))
            assertEquals("407", owner.get(5, TimeUnit.SECONDS))
            assertEquals("new", flights.get(key) { "new" })
        } finally {
            release.countDown()
            readers.shutdownNow()
        }
    }

    @Test fun crossingTownshipReevaluatesEitherSingleProduct() {
        var target = "407"
        val service = service(resolve = { LocationResolution.Resolved(resolved(target)) })
        service.refresh(currentLocation, true)
        for ((product, code) in listOf(WidgetDemand.FORECAST to "100", WidgetDemand.CURRENT to "407")) {
            target = code
            val result = service.refreshProducts(currentLocation, true, products = product)
            assertEquals(WidgetRefreshResult.Refreshed, result.current)
            assertEquals(WidgetRefreshResult.Refreshed, result.forecast)
            assertEquals(code, store.readCurrentWeather(currentLocation)?.snapshot?.regionCode)
            assertEquals(code, store.readForecast(currentLocation)?.forecast?.regionCode)
        }
        val stable = service.refreshProducts(currentLocation, true, products = WidgetDemand.FORECAST)
        assertEquals(WidgetRefreshResult.NotRequested, stable.current)
        target = "100"
        val held = service.refreshProducts(currentLocation, true, products = WidgetDemand.CURRENT,
            eligible = { it == WidgetDemand.CURRENT })
        assertEquals(WidgetRefreshResult.Ineligible, held.forecast)
    }

    @Test fun futureObservationCannotPoisonOrderingAfterCalibration() {
        val now = 1_791_454_400_000L
        service(synchronizeClock = { false }, fetchWeather = { _, _ -> observation(now / 1000 + 86400) },
            calibratedNow = { null }).refresh(currentLocation, false)
        store = WidgetStore.openUncached(context)
        WidgetClock.installForTest(now, android.os.SystemClock.elapsedRealtime())
        try {
            val outcome = service().refreshProducts(currentLocation, false)
            assertEquals(WidgetRefreshResult.Refreshed, outcome.current)
            assertEquals(1_791_454_316L, store.readCurrentWeather(currentLocation)?.snapshot?.observationTime)
        } finally {
            WidgetClock.invalidate()
        }
    }

    @Test fun movedPointDoesNotReuseOldStationOrHighWaterMark() {
        val saved = WidgetAddress.Saved("407")
        fun write(token: WidgetWriteToken, time: Long) = store.commitCurrentWeather(
            token, currentSnapshot("407", time).copy(sourceIdentifier = saved.sourceIdentifier), 1)
        assertEquals(WidgetWriteResult.Written, write(store.beginCurrentWeatherWrite(saved)!!, 900))
        val old = store.beginCurrentWeatherWrite(saved)!!
        store.writeCatalog(listOf(WidgetCatalogLocation.create("407", "西屯區", "臺中市", 24.17, 120.64)!!), 2)
        assertNull(store.readCurrentWeather(saved))
        assertEquals(WidgetWriteResult.Superseded, write(old, 950))
        assertEquals(WidgetWriteResult.Written, write(store.beginCurrentWeatherWrite(saved)!!, 800))
    }

    @Test fun homeMayHaveAlreadyReachedTheResolvedTownWhileGpsWasPending() {
        service().refresh(currentLocation, true)
        val home = store.beginRefreshWrites(currentLocation, true)!!
        val result = service(resolve = {
            assertEquals(WidgetWriteResult.Written, store.commitCurrentWeather(
                home.currentWeather, currentSnapshot("100"), 2, pairedForecast = home.forecast))
            LocationResolution.Resolved(resolved("100"))
        }, fetchWeather = { _, _ -> error("forecast-only hit must not fetch an observation") })
            .refreshProducts(currentLocation, true, products = WidgetDemand.FORECAST)
        assertEquals(WidgetRefreshResult.NotRequested, result.current)
        assertEquals(WidgetRefreshResult.Refreshed, result.forecast)
        assertEquals("100", store.readForecast(currentLocation)?.regionCode)
        assertEquals(home.currentWeather.generation + 1, store.readCurrentWeather(currentLocation)?.locationGeneration)
    }

    @Test fun earlierHomeMoveDuringLocationResolutionCannotTurnANewerFixIntoACacheHit() {
        service().refresh(currentLocation, true)
        val home = store.beginRefreshWrites(currentLocation, true)!!
        val result = service(resolve = {
            assertEquals(WidgetWriteResult.Written, store.commitCurrentWeather(
                home.currentWeather, currentSnapshot("100"), 2, pairedForecast = home.forecast))
            LocationResolution.Resolved(resolved("407"))
        }).refreshProducts(currentLocation, true, products = WidgetDemand.CURRENT)
        assertEquals(WidgetRefreshResult.Refreshed, result.current)
        assertEquals("407", store.readCurrentWeather(currentLocation)?.snapshot?.regionCode)
    }

    @Test fun newerCachedFixRejectsOppositeHomeTownship() {
        val service = service()
        service.refresh(currentLocation, true)
        for (mask in listOf(WidgetDemand.CURRENT, WidgetDemand.FORECAST)) {
            val home = store.beginCurrentWeatherWrite(currentLocation)!!
            service.refreshProducts(currentLocation, true, products = mask)
            assertEquals(WidgetWriteResult.Superseded, store.commitCurrentWeather(home, currentSnapshot("100"), 2))
            assertEquals("407", store.readCurrentWeather(currentLocation)?.snapshot?.regionCode)
        }
    }

    @Test fun lateFailureOfFencedGenerationDoesNotDelayNewTownship() {
        val token = store.beginCurrentWeatherWrite(currentLocation)!!
        store.clearCurrentWeatherSource(currentLocation)
        val now = RetryTime.now(context)
        assertNull(store.recordFailure(currentLocation, WidgetDemand.CURRENT, now, 0, token))
        assertNotNull(store.recordFailure(currentLocation, WidgetDemand.CURRENT, now, 90000, token))
    }

    @Test fun confirmedBadTimeStaysInvalidEvenAfterLosingClock() {
        val now = 1_791_454_400_000L
        service(synchronizeClock = { false }, fetchWeather = { _, _ -> observation(now / 1000 + 600) },
            calibratedNow = { null }).refresh(currentLocation, false)
        WidgetClock.installForTest(now, android.os.SystemClock.elapsedRealtime())
        try {
            assertNull(store.readCurrentWeather(currentLocation))
        } finally {
            WidgetClock.invalidate()
        }
        assertNull(WidgetStore.openUncached(context).readCurrentWeather(currentLocation))
    }

    @Test fun catalogRemovalAndReadditionCannotRebindEarlierStation() {
        val address = WidgetAddress.Saved("407")
        store.writeInstance(11, address, "407", 1)
        val snapshot = currentSnapshot("407").copy(sourceIdentifier = address.sourceIdentifier)
        store.commitCurrentWeather(store.beginCurrentWeatherWrite(address)!!, snapshot, 1)
        store.writeCatalog(emptyList(), 2)
        val affected = mutableSetOf<WidgetAddress>()
        store.writeCatalog(listOf(WidgetCatalogLocation.create("407", "西屯區", "臺中市", 24.17, 120.64)!!), 3, affected)
        assertEquals(setOf(address), affected)
        assertNull(store.readCurrentWeather(address))
    }

    @Test fun appCommitDuringWorkerFetchOwnsTheReceiptRegardlessOfTicketOrder() {
        val published = atTaipei(10, 40)
        val received = atTaipei(10, 50)
        val now = atTaipei(11, 1)
        store.commitCurrentWeather(store.beginCurrentWeatherWrite(currentLocation)!!,
            currentSnapshot("407", received / 1000), 1)
        val app = ForecastSnapshot(1, currentLocation.sourceIdentifier, "407", published, received - 1,
            forecastUpdate().points)
        for (appFirst in listOf(true, false)) {
            assertTrue(store.clearForecast())
            val early = if (appFirst) store.beginForecastWrite(currentLocation)!! else null
            val fetching = CountDownLatch(1)
            val resume = CountDownLatch(1)
            val failures = AtomicInteger()
            val worker = FutureTask {
                service(calibratedNow = { now }, fetchForecast = {
                    fetching.countDown()
                    check(resume.await(5, TimeUnit.SECONDS))
                    forecastUpdate(published)
                }).refreshProducts(currentLocation, true, products = WidgetDemand.FORECAST,
                    failed = { _, _, _ -> failures.incrementAndGet() }).forecast
            }
            Thread(worker).start()
            try {
                assertTrue(fetching.await(5, TimeUnit.SECONDS))
                val token = early ?: store.beginForecastWrite(currentLocation)!!
                assertEquals(WidgetWriteResult.Written, store.commitForecast(
                    token, app, received, atTaipei(11, 0), received))
                store.setForecastDemand(currentLocation, true, now)
            } finally {
                resume.countDown()
            }
            val expected = if (appFirst) WidgetRefreshResult.Failed else WidgetRefreshResult.Superseded
            assertEquals(expected, worker.get(5, TimeUnit.SECONDS))
            assertEquals(if (appFirst) 1 else 0, failures.get())
            assertEquals(StoredForecast(app, received, atTaipei(11, 0)), store.readForecast(currentLocation))
            assertTrue(store.hasForecastDemand(currentLocation))
        }
    }

    @Test fun repeatedPublicationStaysExpiredAndBacksOffUntilNewDataArrives() {
        var now = atTaipei(10, 50)
        var publication = atTaipei(10, 40)
        var fetches = 0
        val product = WidgetDemand.FORECAST
        store.commitCurrentWeather(store.beginCurrentWeatherWrite(currentLocation)!!,
            currentSnapshot("407", now / 1000), 1)
        val service = service(calibratedNow = { now }, now = { now + 500 },
            fetchForecast = { fetches++; forecastUpdate(publication) })
        fun clock() = RetryTime("boot", now, now)
        fun refresh() = service.refreshProducts(currentLocation, true,
            store.readForecastDemandVersion(currentLocation), products = product,
            eligible = { (store.retry(currentLocation, it, clock())?.remaining(clock()) ?: 0L) == 0L },
            failed = { kind, delay, token ->
                assertEquals(product, kind)
                store.recordFailure(currentLocation, kind, clock(), delay, token)
            }).forecast
        fun visible() = WidgetPresenter.present(
            sizeClass = WidgetSizeClass.Medium, strings = WidgetUpdater.strings(context),
            address = currentLocation, locationName = "西屯區", stored = store.readCurrentWeather(currentLocation),
            forecast = store.readForecast(currentLocation), locationDegradation = null, isCatalogMember = true,
            calibratedNowMilliseconds = now, latitude = 24.181, longitude = 120.645, availableHeightDp = 250,
        ).forecast.isNotEmpty()

        assertEquals(WidgetRefreshResult.Refreshed, refresh())
        val first = store.readForecast(currentLocation)!!
        assertEquals(now + 500, first.forecast.receivedAt)
        assertEquals(now, first.receivedCalibratedMilliseconds)
        assertEquals(atTaipei(11, 0), first.expiresAtMilliseconds)
        assertTrue(visible())
        now = atTaipei(10, 59)
        assertEquals(WidgetRefreshResult.Cached, refresh())
        assertEquals(1, fetches)
        store.setForecastDemand(currentLocation, true, now)
        for (minute in 0..1) {
            now = atTaipei(11, minute)
            val result = refresh()
            assertEquals(first, store.readForecast(currentLocation))
            assertFalse(visible())
            assertEquals(WidgetRefreshResult.Failed, result)
            assertTrue(store.hasForecastDemand(currentLocation))
            assertEquals(30_000L shl minute, store.retry(currentLocation, product, clock())!!.remaining(clock()))
            assertEquals(WidgetRefreshResult.Ineligible, refresh())
            assertEquals(2 + minute, fetches)
        }
        now = atTaipei(11, 2)
        publication = atTaipei(11, 1)
        assertEquals(WidgetRefreshResult.Refreshed, refresh())
        val next = store.readForecast(currentLocation)!!
        assertEquals(now + 500, next.forecast.receivedAt)
        assertEquals(now, next.receivedCalibratedMilliseconds)
        assertEquals(atTaipei(11, 31), next.expiresAtMilliseconds)
        assertFalse(store.hasForecastDemand(currentLocation))
        assertTrue(visible())
    }
}
