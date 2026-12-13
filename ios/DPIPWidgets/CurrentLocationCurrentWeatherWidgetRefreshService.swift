struct CurrentLocationCurrentWeatherWidgetRefreshService: Sendable {
    typealias AcquireLocation = @MainActor @Sendable () async
        -> WidgetCurrentLocationResult
    typealias ResolveTownship = @Sendable (
        WidgetCurrentLocation
    ) -> WidgetResolvedWeatherLocation?
    typealias BeginWrite = @Sendable (
        CurrentWeatherSnapshotAddress,
        WidgetPublicationAuthorization
    ) throws -> CurrentWeatherSnapshotWriteToken

    typealias RecordLocation = @Sendable (
        String?, CurrentWeatherSnapshotWriteToken, WidgetPublicationAuthorization
    ) throws -> Void

    private let recordLocation: RecordLocation
    private let acquireLocation: AcquireLocation
    private let resolveTownship: ResolveTownship
    private let beginWrite: BeginWrite
    private let pipeline: CurrentWeatherWidgetRefreshPipeline

    init(
        acquireLocation: @escaping AcquireLocation,
        resolver: WidgetTownshipResolver,
        weatherClient: CurrentWeatherClient,
        clock: WidgetServerClock,
        writer: CurrentWeatherWidgetSnapshotWriter
    ) {
        self.init(
            acquireLocation: acquireLocation,
            resolveTownship: { currentLocation in
                resolver.resolve(currentLocation)
            },
            beginWrite: { address, authorization in
                try writer.beginWrite(for: address, authorization: authorization)
            },
            recordLocation: { region, token, authorization in
                try CurrentWeatherSnapshotStorage(containerURL: writer.containerURL)
                    .recordCurrentLocation(region, using: token, authorization: authorization)
            },
            pipeline: CurrentWeatherWidgetRefreshPipeline(
                weatherClient: weatherClient,
                clock: clock,
                writer: writer
            )
        )
    }

    init(
        acquireLocation: @escaping AcquireLocation,
        resolveTownship: @escaping ResolveTownship,
        beginWrite: @escaping BeginWrite,
        recordLocation: @escaping RecordLocation = { _, _, _ in },
        pipeline: CurrentWeatherWidgetRefreshPipeline
    ) {
        self.acquireLocation = acquireLocation
        self.resolveTownship = resolveTownship
        self.beginWrite = beginWrite
        self.recordLocation = recordLocation
        self.pipeline = pipeline
    }

    func refresh() async -> CurrentWeatherWidgetRefreshResult {
        await WidgetPublicationAuthorization.run(
            budgetNanoseconds: WidgetPublicationAuthorization.weatherRefreshBudget, unavailable: .failed
        ) { authorization in
            await refresh(authorization: authorization)
        }
    }

    private func refresh(authorization: WidgetPublicationAuthorization) async -> CurrentWeatherWidgetRefreshResult {
        let writeToken: CurrentWeatherSnapshotWriteToken
        do {
            writeToken = try beginWrite(.currentLocation, authorization)
        } catch {
            return .failed
        }

        #if DEBUG
        WidgetWeatherRefreshDiagnostics.log(
            "current location acquisition started"
        )
        #endif

        guard authorization.isEligible else { return .failed }
        let currentLocationResult = await acquireLocation()
        guard authorization.isEligible else { return .failed }
        let currentLocation: WidgetCurrentLocation
        switch currentLocationResult {
        case .acquired(let acquiredLocation):
            currentLocation = acquiredLocation
        case .unavailable:
            // Preserve display cache while preventing future publication from
            // a fix obtained before authorization was withdrawn.
            do {
                try recordLocation(nil, writeToken, authorization)
                return .unavailable
            } catch {
                return .failed
            }
        case .timedOut:
            return .unavailable
        case .failed:
            return .failed
        }

        #if DEBUG
        WidgetWeatherRefreshDiagnostics.log("township resolution started")
        #endif
        guard let location = resolveTownship(currentLocation),
              location.address == .currentLocation
        else {
            #if DEBUG
            WidgetWeatherRefreshDiagnostics.log(
                "township resolution unavailable"
            )
            #endif
            return .unavailable
        }
        #if DEBUG
        WidgetWeatherRefreshDiagnostics.log(
            "township resolved regionCode=\(location.regionCode)"
        )
        #endif

        do {
            try recordLocation(location.regionCode, writeToken, authorization)
        } catch {
            return .failed
        }
        return await pipeline.refresh(
            location: location,
            writeToken: writeToken,
            authorization: authorization
        )
    }
}
