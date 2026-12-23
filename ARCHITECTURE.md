# DPIP Architecture

A clean, **feature-first + layered** architecture. The goal is that any feature
can be understood, tested, and changed in isolation, and that cross-cutting
concerns live in exactly one place.

## Top-level layout

```
lib/
├── main.dart              # entry point → bootstrap()
├── bootstrap.dart         # init platform services (Firebase, prefs, SNTP, DI) then runApp
├── app/                   # app shell: wiring, not features
│   ├── app.dart           # root MaterialApp.router + providers
│   ├── router/            # go_router route table (central AppRoutes registry)
│   ├── shell/             # bottom-nav shell (StatefulShellRoute)
│   └── theme/             # Material 3 tokens (spacing/radius/motion/colour/glass)
├── core/                  # cross-cutting, feature-agnostic building blocks
│   ├── di/                # SharedDeps assembly + coreProviders (provider wiring)
│   ├── error/             # Result + Failure hierarchy
│   ├── geo/               # location services, township directory/boundaries
│   ├── logging/           # the Log facade
│   ├── meshtastic/        # LoRa mesh: BLE transport, link keeper, DPIP data plane
│   ├── models/            # shared value types (LatLng, …)
│   ├── network/           # ApiClient + ApiTier + ApiPaths, region failover,
│   │                      # SSE, ETag cache, meteor delta decode
│   ├── notifications/     # FCM/APNs + awesome channels, tap routing seam
│   ├── platform/          # native-first device_info / compass / battery / tier /
│   │                      # gallery image saver
│   ├── realtime/          # polling spine (channel/state/clock/staleness/SSE)
│   ├── settings/          # typed Prefs facade + persisted/ephemeral controllers
│   ├── storage/           # SQLite stores (ETag cache, network usage)
│   └── weather/           # weather-condition / icon mapping
├── features/              # one folder per feature, each self-contained
│   │                      # changelog · disaster_map · earthquake · events ·
│   │                      # home · location · log · map · meshtastic · more ·
│   │                      # notification · onboarding · settings · sponsor ·
│   │                      # typhoon · weather
│   └── <feature>/
│       ├── data/          # datasources, repository impls, JSON→model mapping
│       ├── domain/        # @freezed entities, repository interfaces (pure Dart)
│       └── presentation/  # pages/, widgets/, controllers (state)
└── shared/                # reused across ≥2 features
    ├── map/               # the reusable MapLibre surface (BaseMap, layers, timeline)
    ├── navigation/        # AppRoutes (route names/paths)
    ├── seismic/           # intensity/report colour scales
    └── widgets/           # AsyncView/RealtimeView, region bar, …
```

## Layer rules

- **presentation** depends on **domain**; never on **data** directly.
- **data** implements **domain** repository interfaces and maps exceptions to
  `core/error` `Failure`s.
- **domain** is pure Dart (no Flutter, no Dio) — the most testable layer.
- **core** and **shared** must not import from **features**.
- Features must not import each other's internals; share via `shared/` or a
  `domain` contract.
- App-wide state several features consume lives outside any one of them —
  `core/settings/` for `ExperimentalSettings`, for instance.

All five are enforced by `tool/check/layering.sh`, which CI runs first.

## Conventions

- Route names/paths live in `shared/navigation/app_routes.dart` (`AppRoutes`);
  pages don't declare their own path. The router (`app/router/`) is the only
  place that imports a page widget — navigate by name
  (`context.pushNamed(AppRoutes.log)`), never by importing another feature's
  page to reach its route. The layering gate rejects it.
- Models use `@freezed` / `@JsonSerializable`; run
  `dart run build_runner build` after changing them.
- One public declaration = one clear responsibility; extract private widgets
  (`_Foo`) rather than deeply nesting `build`.

## Adding a feature

1. `lib/features/<name>/{data,domain,presentation}`.
2. Define the `domain` `@freezed` entity + `Repository` interface returning
   `Result<T>` (pure Dart — the gate forbids Flutter/Dio/data imports here).
3. Implement `data`: a thin datasource calling `core/network`'s `ApiClient`
   (with its own `ApiTier`) + a repository impl that maps errors via
   `guardResult`.
4. Build `presentation` (page + controller); add the route to `AppRoutes` and
   the table in `app/router`.

## Native config

Platform integration (Firebase, APNs critical-alerts, signing, permissions) is
restored per-need in `android/` and `ios/`. Firebase initializes from the
generated `lib/firebase_options.dart` (`DefaultFirebaseOptions`) — not the
native plists — so init never depends on a bundle resource; Android also keeps
`google-services.json` for the GMS plugin.

---

# Contracts

Each of these is a rule the code is expected to follow, not a description of
what it happens to do. They live here so there is one copy: `CLAUDE.md` and
`AGENTS.md` point at this file rather than restating it.

## Native report-image renderer

`ReportPicture` in `lib/shared/seismic/report_picture/` accepts UTF-8 Share
Render Input v3. It checks the ABI (major 1, minor 4 or later), the v3
capability and the profile's symbols before loading fonts. Each render checks
the selected format capability. The 16:9 map, 4:5 information card and 9:16
Story return 1920×1080, 1080×1350 and 1080×1920 PNGs respectively through
`eqr_render_share_png_v3`. QA-only entry points cannot unlock app formats. Legacy
verification tools can explicitly open the v2 renderer. The service returns a
`Result<Uint8List>` with an app-owned copy or a structured
`ReportPictureFailure`. The upstream Dart bindings copy native bytes and
release the original buffer in the same isolate. Native initialization and
each render run in background isolates. One handle serves the renderer's
queued requests. Await `dispose()` to drain those requests and release the
handle. Ignoring a request Future does not cancel native work.

### Earthquake report source evidence

The region-pinned Core v2 detail endpoint is fetched as bytes. A complete 200
or a 304 confirming the pinned binary cache entry supplies the body. A
`CoreEarthquakeReportSnapshot` retains immutable content-decoded bytes, the
full report ID, SHA-256, the exact JSON number tokens and HTTP provenance.
The detail page and share sheet use the same response. A displayable report
may still open when the stricter evidence check rejects sharing.

`adaptEarthquakeShareSnapshotV3` uses JSON Pointers for observations and
validates exact number tokens. The Core v2 detail contract selects the scale
by verified origin time. Before 2020-01-01 00:00 Taipei (1577808000000 ms),
`dpip:core-v2:cwa-legacy:v1` requires `cwa-legacy`. County and station codes
0–6 retain their values, 9 becomes 7 and ambiguous raw 7 or 8 blocks sharing.
From the boundary onward, `cwa-2020` retains codes 0–9. Missing and null
intensities remain unknown. Neither becomes zero. Core detail has no
published national maximum. The renderer uses the highest known observation
or county value. The image represents the retrieved snapshot, including its
place names, and cannot reconstruct the original bulletin.

The per-sheet PNG cache and queued renders use the same key. It includes
schema, full report ID, body SHA-256, canonical content SHA-256 (including
scale and normalized readings), renderer revision, manifest digest, profile,
format, mode, theme and locale. Only successfully decoded images enter the
cache. Replacing a snapshot clears the sheet's entries and renegotiates the
available formats before lookup.

### Native build inputs

DPIP vendors the production artifacts from the independently versioned
eq-report-pic library. Android and iOS builds verify the checked-in package
identity and use it directly. See the [QA guide](tool/qa/README.md) for the
pinned source, package verification and manual update procedure.

- iOS Runner selects one verified static archive for the active SDK.
  `Debug-storyqa` selects the QA archive. Production configurations select
  the production archive. Force-load, linker roots and export-dynamic keep
  the selected C ABI visible to `DynamicLibrary.process()`. At archive time,
  the Runner target retains the manifest's exports through symbol stripping.
- Android Gradle flavors select their own JNI source sets. Story QA is
  debug-only, with a distinct application ID and library SONAME; the
  production flavor uses the original application ID. The NDK pin is
  `28.2.13676358` and the supported ABIs are arm64-v8a and x86_64.
- The approved manifest digest binds the exact bytes inspected against the
  pinned Rust tree. Production and QA share one set of font and notice assets.
  Explicit local QA staging runs the pinned upstream verifier.
- Both profiles expose ABI 1.4 with 16:9, 4:5 and 9:16 through the public
  v3 entry point. Production reports `0x2f1f` and QA reports `0x3f1f`.
  Legacy input requires bit 13 at format negotiation and FFI dispatch.
  Modern reports do not require bit 13. QA retains the two legacy QA exports. Older libraries need bit 10 to
  negotiate formal Story. The legacy v2 API keeps its existing format limits.
- A map viewport outside verified coverage clears the preview and locks
  exports. The user can explicitly select the 4:5 card using the same
  source snapshot.
- Both profiles pass the same verified fonts to the renderer in order:
  M PLUS 2p Bold, Gen Shin Gothic Bold, then Noto Sans TC Black.
  The final-app verifier checks the bundled fonts and notices, the iOS
  archive link map and export trie, or the Android ELF bytes, AAB page
  alignment policy and ZIP alignment of the standalone and derived APKs.

Debug info reads the library version through `eqr_version()` after checking
ABI compatibility. The source revision and ABI remain separate from the
reported library version. All three formats label the applicable CWA
intensity scale next to the source credit.

### Installed and offline QA

The ordinary report detail page loads the original Core v2 report response.
The supported report ID, original bytes, source identity, intensity scale
and magnitude evidence are checked before rendering; a revised body requires
new verification. The alternate smoke targets under `tool/qa/` exercise the
same snapshot adapter and worker with the verified offline fixtures.
The production app entry point does not import them.

Run `tool/dev/test_report_picture.sh` on macOS or Linux for host-side ABI
and lifecycle tests. It compiles small C test doubles with `cc` and uses
the pinned Flutter toolchain; CI runs it in the `checks` job, so it needs no
Rust or mobile artifacts. Use the mobile smoke test above to verify the
real Rust library and mobile packaging.

## Logging

Always log through `Log` (`lib/core/logging/log.dart`):
`Log.debug / info / warning / error / handle`. **Never `print` or
`debugPrint`** — `avoid_print` is an error in `analysis_options.yaml`, so it
fails analysis.

Uncaught Flutter/async errors are captured automatically
(`Log.installErrorHandlers()` in `bootstrap.dart`). The log is **persisted** to
the `logs` table with a rolling 24-hour retention (`core/logging/log_store.dart`)
and a row-count backstop under it, so no clock event can empty it. Writes are
buffered and flushed on a timer, on a burst, and when the app backgrounds — a
log call never costs a database round trip, and the store never throws (it is
called from error handlers, where a failure would replace a diagnostic with a
crash).

In-app viewer: the **App 日誌** page (More tab → `LogPage`), which replays the
last 24 hours from the table on open, so it covers the launch that crashed
rather than only the current one.

**Crash reports leave the device from prerelease builds only** — debug,
profile, and a release build `release.yml` stamped
`--dart-define=DPIP_PRERELEASE=true` (a snapshot). Everything else is
production, including a release build with no mark at all. Crashlytics is
linked into every build with collection off by default (AndroidManifest.xml,
Info.plist); `PrereleaseDiagnostics.start` (`core/diagnostics/`) turns it on
for a prerelease and, because the SDK remembers the switch across launches,
turns it off again on every production launch. `ReportingCrashSink` then
drops transport failures, repeats, and anything past eight reports a session.
Only errors and explicitly set keys are sent — never `Log` lines, some of which
carry coordinates. A profile or release prerelease also files one launch
summary per session (`startup_report.dart`): the bootstrap phase marks plus
20 s of frame timings taken while Home or the map tab is on screen, as a single
non-fatal `StartupPerformanceReport` with the numbers in custom keys.

## State management

`provider`. `bootstrap()` assembles the shared
infrastructure into a `SharedDeps` (`core/di/shared_deps.dart`) and hands it
to each feature's `*Providers(deps)` aggregate (wired through
`core/di/core_providers.dart`); feature state lives in the feature's
`presentation`.

## Networking

never call hosts directly — use the region-aware `ApiClient`
(`core/network/api_client.dart`) with an `ApiTier` from
`core/network/api_region.dart` (LB vs Core, exclusive vs multi-active) and
path constants from `core/network/api_paths.dart`. No DNS-balanced bare
hosts. See `api.md`. `ApiClient` fails over to the next region **only** on
transient/server faults (connection drop, timeout, 5xx) and logs each
failover; a 4xx or a cancellation throws immediately (it would recur on every
region). Pass a `CancelToken` to abort a superseded request. SSE streams go
through `ApiClient.openStream` + `core/network/sse_client.dart`, and every
live feed shares one connection through `core/network/sse_mux.dart` — never
open a second one for a new topic. Fatal and
handled errors forward to the `CrashSink` set on `Log` — Crashlytics, in a
prerelease build (see [Logging](#logging)).

Redundancy is a property of the **tier**, not of the feature: `lbApi`,
`lbStatic`, `coreApi` and `coreStatic` name both regions and fail over, the
`*Exclusive` tiers and `legacyApi` name one origin. Which family lives where is
the backend's decision and changes without a client release, so the tier is
chosen per datasource from what the endpoint actually does — an endpoint that
speaks SSE stays on `lbApi` (only the `lb-*` nodes terminate it), the archive
and static families follow whichever regions have a copy (see
`api.md#curl-可用性2026-11-20-實測http-狀態碼` and the multi-active table).

Two families fit that model only in part. **Map tiles** are fetched by
MapLibre, not `ApiClient`, so a style names one host — the selected region's
(`staticLbOrigin(regions.lb)` for basemap/OSM/terrain, the first `coreStatic`
host for radar, QPESUMS and DPM). MapLibre never reports a failed download, so
`MapTileCache` takes a tile over when native asks for it again, or when the
app's own last request to that host failed, and fetches it through
`ApiClient.getTileBytes` — the tier's own failover and retryable split, each
host once, with a host that failed in the last 30 s asked last. A cancel the
app issues (`MapTileCache.cancelFetches`) is not a failure; MapLibre's own
cancels never reach Dart. A frame one core region lacks comes back as 500, not
404, so it fails over as a 5xx; `notFoundFailsOver` is set for the frame tiles
anyway, while a basemap 404 is the same answer on every LB host. Every tile row
is keyed by `tileCacheKey`, which maps each region host to one
region-independent URL — the bare `static.lb.exptech.dev` and
`static.core-tnn1`, the names installs cached under before the pin — so
neither a failover nor a region switch downloads the map again. And
notify/location run as a **hot standby**: one core region is primary and the
other answers `307` naming it — the primary has moved between regions, and
tnn1, the host the app asks, has been the one redirecting — so they stay
`coreExclusiveApi` and rely on Dio following the redirect. The backend also
rate-limits them **per client address**, one limiter for `/v2/location` and the
`/v2/notify` routes together (one request a second, twenty a minute), so every
one of them goes through the single `NotifyRequestLane`
(`core/network/notify_request_lane.dart`, `SharedDeps.notifyLane`): one
request in flight, each starting at least 1.1 s after the previous one ended.
`LocationApi` and `NotifyApi` take the lane in their constructors, so no caller
can reach those routes around it. The Live Activity token report is
`NotifyRequestPriority.deferred`: it goes behind every location, registration
or settings request waiting in the lane, and behind one still being prepared —
a registration check, or the launch's location work, holds deferred requests
until it has queued its own (`holdDeferred`).

## Data & errors

models are `@freezed` value types with generated
`fromJson`/`toJson` (`@JsonKey` for wire names; `boolishInt`/`intFromBool` for
0/1 bools) — template: `features/earthquake/domain/eew.dart`. A feature exposes
a `Repository` **interface in `domain/`** returning `Result<T>`
(`core/error/result.dart`); the impl lives in `data/`, owns JSON→model mapping,
and converts transport/decode errors to a typed `Failure`
(`core/error/failure.dart`) via `mapException` — never leak raw JSON or a
`DioException` above the data layer, and never `try/catch`-swallow into a blank
UI. `strict-casts`/`strict-raw-types` are on. Run `build_runner` after model
changes; add a `fromJson` round-trip test.

A list that is still true when old (past reports, event history) may opt into
**stale-if-error**: its data source calls `getOrSaved` (an `ApiClient`
extension in `core/network/stale_if_error.dart`), and when every region host
fails the ETag cache's last body comes back as an `Ok` with `stale` set — why,
and since when the server last vouched for it. Never for an alert feed, and
never shown without that marker: `AsyncView` and `FreshnessBanner` render it.

## Realtime feeds

live feeds (EEW now, RTS later) flow through
the polling spine in `core/realtime/`. A `RealtimeChannel<T>` polls a
`RealtimeSource<T>` (returns `Result<T>`) on a fixed cadence and exposes
`Stream<RealtimeState<T>>` with a `connecting`/`live`/`stale`/`offline`
status. Freshness is a pure, golden-pinned function (`staleness.dart`) measured
against a corrected `ServerClock` — a feed ages to stale/offline on its own
when polls stop, and a failed poll keeps the last data (never blanks). Add a
feed by implementing `RealtimeSource` (in `data/`) and subclassing
`RealtimeNotifier` (in `presentation/`) — no engine change; the transport
lives entirely behind the source seam. EEW and RTS stream over **SSE**
(`sse_realtime_source.dart` holds one connection, buffers the latest event,
and answers each poll from that buffer — `Ok` while connected, `Err` while
reconnecting — so the channel/state/staleness are untouched); the `data:`
payload, once inflated, is the same JSON the GET returned. Both ride **one**
connection: `SseMux` (`core/network/sse_mux.dart`) opens the shared stream
with every registered topic, routes each frame to its topic by event name,
and hands each source a lease that behaves like a connection of its own — so
the source's reconnect, silence and lifecycle rules are unchanged. The socket
is open while any source holds a lease and closed when none does; a source
reconnecting on its own joins it and is replayed the greeting and its
topic's latest snapshot, and a change of RTS speed hands the shared
connection over without a gap. A bursty feed (EEW, silent between
events) uses connection-open liveness; a continuous feed (RTS, ~1 Hz) uses
event-recency. Neither trusts an open socket on its own: the servers write a
`: ping` comment on an idle stream, the parser surfaces it, and a connection
that receives nothing at all for `sseSilenceLimit` (2.2 × the ping interval,
`sse_client.dart`) is half-open — a handover or NAT timeout that never sent a
FIN — so the source answers `Err` and replaces it, and silence never reads as
calm. A change of network (`core/platform/network_changes.dart`: Android's
default-network callback, iOS's `NWPathMonitor`) is fanned out by
`RealtimeService` to every source, and an SSE source drops its connection at
once and reopens after a random 1–2 s settle with its backoff reset, rather
than waiting out the silence limit; the backoff itself is jittered ±50 % so a
region's audience does not reconnect in lockstep. While the EEW stream is down
(past a 3 s grace), its source polls the one-shot GET every 10 s through the
same decode and agency filters and answers from that snapshot, flagged as a
fallback (`RealtimeSource.servingFallback`): the channel shows it but never
classifies it better than `stale` (`classifyStatus(fallback:)`), since a
snapshot every ten seconds cannot keep `live`'s promise, and polling stops the
moment the stream answers. `RealtimeService` + `AppLifecycleListener`
pause polling on background and resume (recompute status → resync clock →
refetch) on foreground; background alerting is push's job. A safety-critical
feed that is `stale`/`offline` must never be presented as current.

## Calibrated time

the `ServerClock` corrects device time via real **SNTP**
(`ntp_time_source.dart` → `flutter_ntp`, UDP/123, `time.exptech.com.tw` primary
/ `time.apple.com` backup), anchored to a monotonic clock so a device-clock or
timezone change can't move it (only a resync does).

When both SNTP hosts fail, `fallback_time_source.dart` drops to
`https://api.lb-<region>.exptech.dev/ntp` (`http_time_source.dart`; the
widgets mirror it in `WidgetHTTPTimeSource.swift` and `WidgetClock.kt`, fixed to
`tpe1` then `khh1` as they have no region setting) — corporate Wi-Fi, hotel and
campus networks block UDP/123, and there the alternative is no calibration at
all. The order is precision, not preference: SNTP resolves "now" to about a
millisecond, one HTTPS round trip only to ±RTT/2.

The hosts are the app's own region pair, its own region first
(`HttpTimeSource.hostsFor(regions.lbOrder)`), so the fallback follows the region
the user picked instead of leaving the choice to Cloudflare — that bare name
was retired: the `lb-*` pool it hides contains backends 15.7 seconds slow, and
it has since stopped answering at all. It is not an `ApiTier`: no `ApiClient`, no tier failover, and a per-host
retry of its own when the body disagrees with the response's `Date` header. The
body is never trusted on its own but checked against that header, which
Cloudflare stamps at the edge and which is what catches a backend whose clock
is wrong — see [api.md](api.md) for the measurement.
`RealtimeService` resyncs it every 60s (paused in background, resynced on
resume). Read corrected time anywhere via the global `AppTime` facade
(`AppTime.utc` / `AppTime.utc8`, the fixed-offset Taipei wall clock) — never
`DateTime.now()` for anything the server timestamps.
`tool/check/wall_clock.sh` holds every device-clock read in `lib/` to that:
each one carries `// wall-clock: <reason>`, on its line or in the comment
directly above, saying why device time is right there — a store that only
compares its own stamps, an OS stamp aged by the clock that made it, the clock
being calibrated.

### iOS WidgetKit clock

`WidgetServerClock.shared` owns the extension's SNTP and regional HTTPS calibration. Its
sample pairs effective time with device time and identifies fresh calibration, restored
calibration, and wall-time fallback. Both calibrated sources can have exactly zero offset.
WidgetKit dates use the device-time domain. To schedule an effective-time boundary, add its
duration from the sampled effective time to the sampled device time.

The v2 `WidgetSnapshots/server-clock.json` anchor is bounded, atomically replaced under
cross-process coordination and usable for 24 hours on the same boot. The sleep-inclusive
Darwin monotonic clock projects elapsed time. Persistence requires a readable boot UUID.
Missing boot identity leaves calibration process-local. Older requests and equal-start
requests leave the first valid committed anchor in place. If synchronization fails, the weather
coordinator uses device time with zero correction and the same two-minute future tolerance.
Reading the clock sample itself performs no network I/O.

## Async-state UI

render async/realtime state through the shared
views in `shared/widgets/`, never a hand-rolled `FutureBuilder`/`Consumer` that
drops the error or stale case into a blank screen. `AsyncView<T>` maps a
one-shot `Future<Result<T>>` to loading/data/empty/error (with retry), and a
saved copy (`Ok.stale`) to data under a `FreshnessBanner` with its age;
`RealtimeView<T>` maps a `RealtimeState<T>`, adding connecting/stale/offline and
the same banner so aged safety data is never shown as current. Building
blocks: `LoadingView` / `ErrorView` / `EmptyView`. Template consumer:
`features/earthquake/presentation/pages/earthquake_page.dart`.

## Push notifications

(`core/notifications/`): `awesome_notifications_fcm` owns the
remote-push transport (token + message receipt) on both platforms;
`awesome_notifications` renders the rich per-channel notification and routes
taps. `firebase_messaging` is not a dependency — upstream says the two must
not coexist, and its jobs are covered: awesome_notifications_fcm's token
handlers replace its refresh stream, and on iOS the app's own
notification-centre delegate decides foreground presentation. Keep Firebase
pinned (`firebase_core`; a newer major raises the min iOS target). The push
token is the **raw APNs device token** on iOS, read from the app delegate
(`ApnsTokenPlugin`), and the **FCM registration token** on Android;
`NotificationService` stores only the platform's own kind, because the
backend keys on it and registering the other one fails silently. Backend
sends **data** messages (`channel`/`id`/`title`/`body`, or the same fields
packed into a JSON `content` string); `onFcmSilentData` displays them via
awesome so each honours its channel. A `notification`-payload message in the
background is shown by the OS — on Android against the plain channel ids
`PlainChannels` mirrors, so it still gets its channel's sound. Those ids are
created **before** awesome registers anything: the first creator of a channel
fixes its sound and volume for good, awesome would put every one on the
notification volume, and only a `DefaultRingtoneType.Alarm` channel belongs on
the alarm volume. On iOS, a push
published straight to APNs is one awesome cannot present in the foreground;
`NotificationDelegateProxy` in `AppDelegate.swift` presents it and forwards
everything else to awesome. Alert categories live in
`notification_channels.dart` — bump `version` when one changes so Android
re-creates it. Permission requests go through
`NotificationService`, which asks the plugin to prompt **only** when the OS
status is `notDetermined`: once iOS has been told "no", awesome opens the
settings page itself and parks its completion until the app returns, so the
awaited Future can simply never come back. A decided state therefore returns
`PermissionOutcome.needsSettings` without calling the plugin, and every
request carries a timeout so a button can never be inert. Channels register
as one batch; if that
batch is rejected the service falls back to registering them individually, so
one bad channel costs only itself and is named in the log instead of leaving
the app with no channels *and* no push transport. (`initialize` needs at
least one channel, so the fallback seeds itself with the first one that is
accepted.) `tool/check/notification_sounds.sh` catches an unresolvable
`resource://raw/<name>` before it ships. Taps funnel through `NotificationTaps` (core carries the channel
key; `app/` maps it to an `AppRoutes` tab). Notification permission is asked
for from onboarding and from 更多 → 權限檢查 (`PermissionChecklist`), never at
launch. **External, not code:** push only works on a physical device; on
Android, FCM registration needs the app's signing SHA-1 in the Firebase
console; the backend publishes iOS pushes straight to APNs, so the APNs auth
key in the Firebase console matters only to a message sent through FCM. The
push token registers through the location feature
(`/v2/location`, `DeviceLocationReporter` in `core/geo/`) on meaningful moves,
and `DeviceRegistration` reports once more whenever the stored token changes
and once a day without a successful report — a device that never moves would
otherwise never tell the server its new token. A fix the reporter decided to
send is **pending until a 2xx** (`SettingKeys.pendingLocationReport`): kept
through a 429, a 5xx, a timeout or a restart, replaced by a newer fix, retried
on a timer and on every launch and resume, and dropped only by a refusal for
good or a newer report from the native background path itself. A change of
placement (a township pinned by hand, or back to the GPS) becomes the pending
fix through `reportWhenAllowed`, and while a township is pinned, what is
pending and sent is that township's point, never a GPS fix. The
distance-filtered stream does not offer the same place twice, so a dropped fix
used to leave alerts targeted at the township the device had left.

**Report heartbeat.** The backend counts a device as active from these
reports, and a township pinned by hand, or a phone that never moves, sends
none. So native keeps one record of the device's last successful report —
when, in device time, and the point it sent — written by every path: the
background reporters, the heartbeat, and each Dart 2xx through `recordReport`
on the background-location channel. Once that record is older than three days
plus a per-install jitter in [0, 24 h), drawn once and kept, the heartbeat
reports once. It never takes a fix: it sends the pinned township's point while
one is pinned, else the record's own point, with the token and version Dart
handed over (`ReportHeartbeatSync` → `setReportIdentity`, `setManualPoint`,
`clearManualPoint`), and `stop` clears none of it. No record means nothing to
resend; a 429 or a failure leaves the record as it was, so the next run
retries. Android runs it as a daily, network-bound, unique WorkManager job
(`ReportHeartbeat.kt`), enqueued on every app start and by
`LocationBootReceiver` on a reboot or an app update, in every mode, so an
update that is never opened still gets it. iOS runs it as a
`BGAppRefreshTask` (`ReportHeartbeat.swift`, `com.exptech.dpip.report-heartbeat`
in `BGTaskSchedulerPermittedIdentifiers`, the `fetch` background mode),
registered before launch finishes and rescheduled on every launch and after
every run for the moment the device comes due — or an hour on when that has
passed, a day on with no record. **iOS decides when an app refresh actually
runs**: the date is only the earliest, the system favours apps the user opens,
and an app that is seldom opened — or has Background App Refresh off — may be
refreshed rarely or never, so on iOS the heartbeat is best effort.

**Delivery breadcrumbs (iOS).** `ios/NotificationService` is a Notification
Service Extension that records one line per push it sees — the alert's id, its
channel and the APNs request id, never the text — into the app group's native
log ring, which bootstrap drains into `Log` (`importNativeLogs`). It hands the
content back unchanged within 200 ms whatever the write does. **iOS runs it
only for a push whose `aps` has `"mutable-content": 1`** alongside an alert;
until the backend sets that field, the extension is installed and never
started, and pushes behave exactly as before.

**Daily ping.** At 08:00 the notify server sends every device a push with
nothing in it for the app — data-only `{"type":"ping"}` at normal priority on
Android, `content-available` alone at priority 5 on iOS — so that APNs and FCM
report the tokens of uninstalled apps dead. The app answers it with nothing:
no notification, no Live Update or Live Activity, no request, no write.
`isPingPush` (`core/notifications/ping_push.dart`) drops it at the top of
`onPushData` and `onFcmSilentData`, on either engine. On iOS it never gets
that far: `PingPushGate` (`ios/Runner/PingPush.swift`) is registered ahead of
every pub plugin and answers it `.noData` before awesome_notifications_fcm can
start a Flutter engine for it — a plugin delegate, not an `AppDelegate`
override, because an override would change how GoogleUtilities' app-delegate
proxy routes every other background push. And a process iOS launched for the
ping holds `bootstrap` until the app first comes to the foreground
(`PingLaunch`, `core/platform/ping_launch.dart` and its Swift side), so a
background launch for it starts no requests; native seeing the foreground,
Flutter's `resumed`, or 30 s lets it go.

**Alert volume (Android).** Android fixes a channel's volume — alarm or
notification — when the channel is created, so the user's choice of volume
per alert category (通知設定, one per row) is a choice of channel. Every
audible alert channel has a twin on the other volume
(`NotificationChannels.volumeTwins`: `<key>.alarm` or `<key>.notify`, named
`…・鬧鐘音量` / `…・通知音量`); the catalogue channel keeps its key, name and
volume, so nothing an install has is re-created, and no choice is exactly
the old behaviour. The choice is a `SettingKey` (`AlertVolumes`), and pushes
go to shared topics, so the app moves them itself: `AlertVolumes` hands the
native side a table of where each channel's pushes go, on every start and
change, and `DpipFcmService` — awesome_notifications_fcm's `DartFcmService`
with one step in front, registered in its place in AndroidManifest.xml —
rewrites the push's channel (`gcm.n.android_channel_id`, its
`gcm.notification.` spelling, `content.channelKey`, `channel`) before awesome
reads it (`AlertVolumeRemap.kt`). It moves a push only to a twin that exists
and is on, and leaves anything it cannot read exactly as it came; a push Play
services proxies as the notification delegate never reaches it and plays on
the server's channel. Alerts the app posts itself, the test page's and the
mesh's included, ask `AlertVolumes.channelKeyFor`; taps and samples key on
`NotificationChannels.logicalKeyOf`, so a twin routes as its channel. Never
rename a catalogue channel to say its volume: awesome answers a new name by
creating `<key>_<digest>` on the notification volume and posting there.

**Channels an older build left on the wrong volume (Android).** The freeze
outlives updates, and deleting a channel then creating its id again brings
the deleted one back as it was — so an install keeps the volumes of whichever
build created its plain ids: every audible channel on the notification volume
up to 26.1 (awesome), every one with a sound file on the alarm volume from
26.2 to 26w49c (the first plain mirror). Such a channel is **replaced** at
start, before awesome registers anything: `PlainChannels.replacedAmong` reads
each audible channel's usage from the system and takes every one off the
catalogue's (`PlainChannels.usageOf`), and `ensure` creates its replacement —
`NotificationChannels.replacementOf`, the twin suffix on the catalogue's *own*
volume, so it never collides with the twin — with the old channel's
importance (off stays off), vibration, lights, lock-screen visibility, badge,
Do Not Disturb, group and, unless it is this app's own, its sound. From then
on the replaced channel is never registered again — the lists handed to
`ensure` and to awesome carry the replacement in its place
(`androidChannelsReplacing`) — and the replacement's existence is the lasting
mark: only this migration creates one, so an install that has it counts its
channel as replaced on every later start. `channelKeyFor` and the routes send
the channel's alerts to its replacement whenever the user's choice is its own
volume, and to the twin otherwise; the native table also names the
replacement, which a push for the replaced channel takes even when it is off
or the chosen twin is — the old channel is gone, and awesome refuses a push
for a channel that does not exist. The old channel, and any
`<key>_<digest>` copy of it, is deleted only after that table reached the
native side, so a start interrupted in between finishes on the next one.

**Live Update (Android 16).** A push whose data carries `lu` —
`<source t|c>|<event id>|<action u|e>|<ts>|<report>`, `ts` the sending time
in unix seconds, the report a `|`-separated
string in notify-server-go's `docs/LIVE_ACTIVITY_PAYLOAD.md` format, and no
`title`, `body` or `content`, so an older version finds nothing to draw and
drops it silently — is one EEW report for a promoted ongoing notification
shown **beside** the ordinary alert, never in its place. Every data push
enters through `onPushData` (`app/push/push_entry.dart`, handed to
`NotificationService` by bootstrap), which drops the daily ping, reads `lu`
next and passes anything else to `onFcmSilentData` unchanged. Everything the notification
says is decided in Dart (`core/notifications/live_update/`: the parser, the
spec's §3 rules, the words through `AppLocalizations` in the device's
language), with the local intensity and the S-wave arrival from the app's
own `estimateLocalShaking` over the travel-time table — the earthquake
feature's, handed in as a `LiveUpdateLocalEstimator`, at the position the
native location stores hold (`LiveUpdateObserver.kt`). It is only drawn
natively (`liveupdate/LiveUpdateNotifier.kt`): one notification per source
and event on a silent channel, nothing below Android 16 or with promotion
turned off, and a swiped one never brought back. The server keeps a live card
current until it ends the event — new reports, a redraw at the arrival, a
keepalive every 60 s — and sends `e` 250 s after the last TREM report (240 s
for CWA), so a live card times out only when pushes stop: 200 s after the
latest one (`liveUpdateTimeout`), past two lost keepalives. On `e` the card
stays — the same notification, its last content — but is no longer ongoing
or promoted, so it leaves the status bar the way the iOS Dynamic Island goes,
has no timeout, and waits in the shade for the user to swipe it away: seeing
it is how they learn there was an earthquake. Without a chip there, the
chip's word (`抵達`) leads its header. A push for an earthquake more than 30
minutes old (`liveUpdateMaxAge`) is not drawn at all. Pushes
are ordered by `ts` alone, which the sender keeps strictly increasing per
event: the two sending sites throttle independently, so an update can arrive
after a newer one or after its event's end, and the report number cannot
tell an end from a restart sent after it. `LiveUpdateStore.kt` keeps the last
`ts` applied per source and event, in SharedPreferences committed
synchronously so it survives the process, and drops (and logs) any `u` or
`e` whose `ts` is not greater; an `e` records its `ts` too, so an update
older than the end stays dropped while a restart sent after it is drawn.
Entries are pruned an hour after their last write — any push for an event
that old is past `liveUpdateMaxAge` and refused first, so pruning never lets a
late `u` revive an ended card or one the user swiped away. On Android 16 it is BigTextStyle;
on Android 17, when it will be promoted, `MetricStyle` with three fixed
metrics — local intensity, arrival (the status-bar chip), maximum estimate
(`LiveUpdateLayout.kt`) — because unpromoted that style collapses into
unlabelled values. Android 16+ devices tell the
backend whether they can show it (`LiveUpdateRegistration`, see api.md), or
it never subscribes them to the topics `lu` pushes go to; that report shares
the iOS Live Activity token report's machinery (`NotifyReportRegistration`).
The native channel is not
registered in MainActivity: a push for a terminated app runs on
awesome_notifications_fcm's own background engine, which registers nothing
but plugins, so `DpipApplication` hands it to the `dpip_engine_channels`
plugin package (`packages/`), which attaches it to every engine. The format
is pinned by `test/fixtures/live_activity/payload_vectors.json`, shared with
the server and the iOS widget and regenerated by
`tool/gen/live_activity_vectors.sh`.

## LoRa mesh

the off-grid path. Three layers, each with
one job. `MeshtasticService` (domain) is the **transport** — connect/scan,
packet streams, `sendData`, and the radio's channel/region config; its BLE
impl lives in `data/` over the vendored `third_party/meshtastic_flutter`
(locally forked — see its CHANGELOG). `MeshLink` (created in `bootstrap`, not
by a page) owns the **session**: the chosen radio is persisted and *is* the
intent to stay connected, so it survives page changes, drops and app
restarts; only `detach()` stops it. It also provisions the radio after every
connect. `DpipMeshGateway` is the **data plane**: DPIP disaster payloads ride
`PRIVATE_APP` (256) inside a 5-byte versioned envelope (`dpip_mesh.dart`) on
the fixed `DPIP` channel (PSK `AQ==`, region `TW`) — never on
`TEXT_MESSAGE_APP`, which belongs to the user's chat. A feed broadcasts by
handing over a `DpipMeshPacket` and receives by listening to `inbound`; it
never sees Bluetooth. Wire codes and the envelope layout are pinned by tests
— changing one is a protocol break, so bump the version instead. Mesh
delivery is **best-effort** (lossy, duty-cycle limited, unacknowledged): a
safety-critical feed may add it as a path, never rely on it as the only one.
Radio writes go through local admin messages (`from == 0` exempts them from
the remote-admin session key); a channel write is read back before it counts,
and a region change is confirmed by the user because the firmware reboots the
radio and takes every other channel with it.

## Native-first

prefer platform channels / built-ins over third-party
plugins where practical (e.g. `core/platform/` device_info, compass).

### iOS weather imagery widgets

The WidgetKit data core uses the fixed nationwide XYZ grid (z6, x52–54,
y26–28, 256 px per tile) for B13 and radar. The products share bounded
URLSession transfers, exact delta decoding, and validated WebP decoding.
Each product owns its endpoints, observation identity and empty-tile rules.
The radar client pins the list and all tiles for a frame to Tainan (tnn1).
A nationwide radar mosaic requires nine distinct validated positions with the same
source node and Unix-second identifier. It copies straight RGBA samples
and preserves them in a bounded 768 × 768 RGBA8 PNG. The radar cache
reads its own fixed PNG representation to retain straight samples when
platform decoders premultiply alpha. The `isEmpty` flag records
that every alpha value in that complete grid is zero. It describes the
rendered observation within the product's coverage and detection limits.

The local radar core has no production WidgetKit entry or GPS acquisition.
`LocalRadarViewport` projects the exact GPS or township center to fractional
XYZ coordinates at z9 (z8 for comparison). The shared 160 × 128 km source
uses the Mercator scale at that latitude. Family width and pixel aspect
determine the centered crop. Reject crops extending beyond the source.
Identity includes the source kind, township code where applicable, center,
zoom, family and raster dimensions. GPS coordinates never snap to a town.

`LocalRadarOperation` uses the same transport, permits, budgets, validation
and expiry as nationwide radar. Request only the latest eligible frame.
Check every position in the half-open source grid before sampling pixel
centers by nearest neighbor directly into PNG rows. Only a complete crop
can report visible echoes or no visible echoes. Missing observations,
invalid frames and unsupported coverage remain distinct. A fitted scan
footprint cannot establish station health or whether it is raining.

`LocalRadarBasemap` projects land and county vectors plus existing township
geometry through that same crop. Generate `LocalRadarGeography.json` with
`tool/gen/satellite_masks.py LAND.zip COUNTY.zip OUTPUT.json --local-vectors`
using the pinned archives credited in `SatelliteAssets/Attribution.txt`.
Keep township administrative boundaries separate from physical coastlines.

### Local radar acquisitions

The configuration authority passes the complete active set to
`LocalRadarStore.reconcile` on each change. A UUID identifies a configuration.
Only a saved `WidgetLocationTarget` in the current `WidgetLocationCatalog`,
resolved by `SavedWidgetLocationResolver` and matched by exact directory
and boundary code, can obtain a lease. Use the directory center. Never
fall back to another location. Bind each lease to its own generation,
the app's per-target `WeatherPublicationFence` epoch and the shared slot
epoch. Check the app fence at lookup and final rename, including when the
app removed and re-added a location between extension invocations. Changes
to a widget must be reconciled even if its final choice matches its initial
choice. Refresh cannot grant access. Current location is denied until it
has independent authorization, revocation and publication generations.

For each continuously owned township, one z9 acquisition serves all
families. Store the native pixel envelope of the fractional source window,
rounded outward. DPL1 binds center, XYZ origin, dimensions, grid revision,
zoom, township, slot epoch, node and exact observation second to straight
RGBA8 PNG bytes with SHA-256. The header uses the DPRO length convention.
Sample from that origin using the original world pixel centers. Calculate
echo visibility on the output crop. Neither family dimensions nor decoded
buffers are persisted. Retry eligibility, display age and expiry are
independent. Reading or resizing never changes observation time.

At most eight distinct saved towns and 64 configurations can hold leases.
Existing valid owners have priority, then configuration UUID order. Ignore
overflow until the next reconciliation. Evict retired slots under their
nonblocking writer lock, skipping busy writers. Reassignment changes the
epoch even if stale bytes remain. Lock both the validated town and the
slot in Application Support so a move between slots cannot duplicate a
transfer. Keep lock inodes across eviction. Under the short registry lock,
recover a single shared pending file and atomically replace the older or
invalid slot. Check live subscriber ownership at rename. Hold no registry
or weather fence across network calls or PNG processing.

The nationwide two slots and staging need at most 3 MiB. Inside the
remaining 1 MiB of the radar observation budget, `LocalRadarWidget` uses
16 records plus one pending record at 60 KiB each (1,020 KiB total).
Reject larger records and keep the previous valid one. Six local z9 replay
samples produced source PNGs of 1,168–38,236 bytes. This is an admission
policy, not a bound on future compression. Coordination files are separate
as for nationwide radar. Bound registry JSON to 32 KiB and each refresh
or hold ledger to 4 KiB, each with one temporary replacement.

### Nationwide observation storage

Both stores expose `loadRecent()` with at most two validated observations
in descending timestamp order. Satellite retains its DPSO v1 records,
`SatelliteWidget/v1` directories, stable lock and attempt state. Radar
uses `RadarWidget/v1` under App Group `Library/Caches` and a stable
`refresh.lock` under `Library/Application Support/RadarWidget/v1`.
Radar's DPRO v1 has four-byte magic, a big-endian UInt32 JSON length,
bounded JSON, PNG, and a trailing SHA-256 over the header, metadata and
PNG. Its metadata includes the product, source node, exact timestamp,
grid revision, completed/committed times, length, and empty flag. Each
product caps a record at 1 MiB and its observations at 4 MiB including
staging, for up to 8 MiB plus coordination files. A writer revalidates
both slots while it owns the product lock, then publishes by atomic
rename. A reader can fall back to the other slot after corruption. The
next writer removes any pending file left by an interrupted write.

The nationwide radar widget asks for a refresh every 20 minutes, classifies
observations as stale at 30 minutes, and stops showing them at 60 minutes.
The timeline schedules both transitions in device time using calibrated time
when available. WidgetKit controls when it delivers entries and reloads.
The gallery reads eligible cached observations, and the placeholder renders
the basemap. A complete transparent observation retains its exact time.
Radar requests only the newest eligible time at the pinned node. If it cannot
complete that grid, it keeps the last complete observation. Its persistent
attempt reservation and local backoff use the radar writer lock.

Server-directed relative and absolute holds also apply to all tnn1 radar
targets, including nationwide. List and tile endpoints are both required
for a frame. Without a narrower upstream contract, a restriction on either
pauses both, potentially delaying a healthy list. Satellite, weather and
other nodes do not consult this ledger. Import an existing nationwide
server restriction once, without its local backoff. Merge received headers
even on cancellation or timeout, preserving trusted dates and same-boot
elapsed time across out-of-order samples. Use a second bounded ledger if
the primary writer is unavailable during handoff. Check both before
reserving and again inside each transfer permit. Previously admitted
requests may finish. A local timeline checkpoint may occur during a shared
hold and cannot admit a transfer. Loss of both persistent writers cannot
guarantee durable handoff.

Both products share three FIFO transfer permits per process. Time waiting for
a permit counts against the operation and network deadlines. Each acquisition
owns its request, byte and retry budgets, timing policy, and single-flight
subscribers. Other processes have their own permits, so one radar writer and
one satellite writer in different processes can overlap up to six transfers.
The product and source locks still prevent duplicate cross-process writers.

Radar draws the shared basemap, nearest-neighbor radar echoes, and shared
geographic outlines as separate images. Only the echoes retain full color in
accented WidgetKit appearances. Its widget link `dpip:///map?layer=radar`
uses the nationwide map handoff and honors saved layer visibility.

Satellite and radar ship as standalone widgets. Combined satellite-radar
imagery remains a backlog item.

## Persistence

everything persisted lives in **SQLite**. Flutter's stores are split
into two files by *durability*: `dpip.db` in application-support (settings,
`tle`, `mesh_*`) and `http_etag_cache.db` in the platform cache directory
(`http_cache`, `net_bucket`). The split is the point — the OS may empty the
cache directory whenever it wants space, so nothing that cannot be re-fetched
may live there, and `AppDatabase.clearCache()` holds no handle to the durable
file, which makes "clear cache deleted my settings" unavailable rather than
merely avoided. Tables are one-per-category and each is owned by exactly one
store (`core/storage/app_database.dart` documents the map).

Android's home-screen Widget keeps its own native-owned `dpip_widget.db` in the
app's database directory, opened only by `WidgetStore`. The boundary runs both
ways — Dart reaches it only through `WidgetSnapshotChannel` and never opens the
file; native code never opens Flutter's databases. Widget instance choices and
the published location catalog are durable and exist nowhere else: Dart cannot
rebuild them, so schema rebuilds and snapshot clears must never drop them;
snapshots, forecasts, ordering and demand state are rebuildable.
`AppDatabase.clearCache()` does not reach this file; any native clear goes
through the channel under the same split. The table map, ordering fences and
reconcile behaviour live with the code that enforces them
(`android/app/src/main/kotlin/com/exptech/dpip/widget/WidgetStore.kt`).

### iOS weather widget publication

The App Group keeps the existing per-target observation and forecast JSON. Runner and the
widget extension serialize identity checks and file replacement on the permanent
`WidgetSnapshots/weather-publication.lock` inode. The v1 `weather-publication.json` receipt
stores cache epochs, per-target tombstones and pending deletions. A pending deletion is
replayed before serving another request. Lock contention, a malformed fence, and failed
recovery cause publication to fail closed.

An observation write token carries the cache epoch, target epoch and the existing per-target
ordering sequence. Clearing the cache rotates the epoch. Removing or changing a saved target
rotates only that target's epoch, removes its records and suppresses legacy global fallback
for the deleted identity. Observation sidecars retain their existing fingerprint and
pending-commit recovery. The optional region-change generation in sidecar v2 rejects work
started before a current-location round trip. Older readers still understand the observation,
forecast and sidecar JSON. The guarantees apply to cooperating versions of Runner and the
extension that use the lock and receipt.

A forecast request captures the target, observation fingerprint, applicable location
generation and cache epochs. Its final transaction checks this identity and the API
publication timestamp under the same lock. A fresh location fix or confirmed permission
loss fences earlier forecast work before another observation arrives. Display can still use
its last eligible cache. Home selection alone has no effect on native catalog membership.

`WidgetPublicationAuthorization` is a per-operation monotonic deadline and revocation
handle. Network awaits stay outside storage and authorization locks. After validating
identity and ordering, a synchronous writer acquires the authorization lock and checks its
deadline just before mutating the publication. This admission is the linearization point
against revocation. Admitted transactions can finish before revocation returns. Responses
that arrive after timeout or cancellation have no new admission, even when their transport
ignores cancellation.

### iOS weather widget refresh

The WidgetKit timeline path uses one process-local `WeatherWidgetRefreshCoordinator`.
Placeholders and snapshots stay offline. Validate the configured target or current
permission first. Decide separately for observations and, on Medium and Large,
forecasts. Observations become due at the normal reload interval (20 minutes,
one minute in Debug) and stale at 30 minutes. Forecasts become due at their
30-minute stale boundary and expire at 120 minutes. Use `WidgetServerClock.shared`
and project effective time into device dates for presentation. The timeline plan
exposes the sample, admission state, outcome and next eligible device date for
each product. WidgetKit decides when a requested reload actually runs.

After refresh, read the matching snapshots and sample the clock again. Recompute
cache ages and remaining URL cooldowns against this pair. The report retains
the original admission and outcome, with final projected eligibility. Ignore
historical offsets for timeline presentation and leave stored timestamps intact.
Request the earlier product date with a five-minute floor (one minute in Debug)
and a one-hour recheck for longer holds. Busy, cancelled, unavailable and
superseded work without a deadline can recover at the floor. A presentation
transition never admits a request.

Keep the first state, observation and forecast stale boundaries, forecast expiry
and the snapshot's next solar change within one day. Before expiry, compare
the actual five columns across each Taipei hour. A fresh observation can pin
the reference across the hour until its own stale boundary. Coalesce equal
dates, retain exact expiry and keep valid entries after the requested reload.
The forecast window can intersect at most three hours with the skew allowance,
so at most eight states are needed.

The design adapts the target checks and concurrent product fetches from PR #692
(`878a348b`). The existing stores own publication. Concurrent calls for the same
target and epochs can share a location fix and one observation generation. Each
caller owns a 12-second sleep-inclusive authorization starting before cache reads.
The validated request URL identifies a transfer (township coordinates for an
observation, region for a forecast). Its first subscriber caps its lifetime.
Subscribers cancel independently. Four active transfers drain a FIFO of up to
24 distinct pending requests. A cancelled transfer occupies its slot until it
returns. An existing observation can authorize a forecast immediately. A cold
forecast may follow only the observation generation committed by its own round.

A separate, locked App Group receipt (`weather-retry.json`) keys failures by
request URL digest. Keep the normal reload interval as the retry floor instead
of adopting the historical 10/20/30-minute progression. Longer Retry-After
instructions delivered to URLSession's task delegate survive cancellation.
Only task completion releases the permit. A response already due at receipt
also enters cooldown. Without HTTP Date or trusted time, retain the absolute
instruction for reinterpretation when calibrated, with a one-day fallback
when calibration stays unavailable. Measure remaining delay in elapsed time and
restart the delay on boot identity change or elapsed rollback. Without boot
identity, use nondecreasing elapsed time as a lower bound. Malformed state
imposes one global cooldown. Storage outages use a process-local fallback.
Publication fences and durable retry decisions span processes. Transfers and
permits are local to the extension process, so Runner may independently fetch
the same data.

Settings go through the typed `SettingsStore` facade
(`core/settings/settings_store.dart`), keyed by a `SettingKey<T>` from the
`SettingKeys` registry (`core/settings/setting_keys.dart`) — **never a raw
string**. `SettingKey`'s constructor is private, so a key can only be minted
in the registry; `SettingsStore` has no `String`-taking overload, so an
ad-hoc key can't reach storage — the compiler rejects it, not review. Reads
are synchronous (the table is loaded into memory once at bootstrap); writes
are async and log rather than throw. Add a setting = add one `SettingKey<T>`;
never change an existing key string without a migration. `shared_preferences`
is **not a dependency** — nothing may import it — and only a table's owning
store may import `sqflite`; both enforced by `tool/check/storage.sh`.

The device's movement history is a third file, `location_track.db` in
application-support, outside that split because Dart does not own it: the
native background-location path writes it (`LocationTrackStore` on both
platforms, every background fix, delta-encoded, 50 MB with oldest-first
eviction) and Dart only reads it, through a read-only connection
(`core/geo/location_track.dart`). **It never leaves the device.** Nothing
uploads a position from it — a diagnostics dump the user sends carries only
its fix count and size — it is excluded from backups (iOS
`isExcludedFromBackup`, Android `allowBackup="false"`), and uninstalling the
app or clearing its data deletes it. Recording has no switch of its own — it
follows the background-location grant — and the map's 軌跡 layer, which shows
it, says all of this in its sheet; its clear goes through the native side,
never a file delete from Dart.

Secrets the user hands the app — today only the API key of their own AI
service, for the AI assistant — are the one thing persisted outside SQLite,
and on purpose: `dpip.db` sits in application-support, which iOS copies into
backups, and the AI page promises the key does not leave the phone. They go
through `SecretStore` (`core/platform/secret_store.dart`), keyed by a
`SecretKey` enum for the same reason settings take a `SettingKey`: an iOS
Keychain item with `AfterFirstUnlockThisDeviceOnly`, and on Android an
AES-GCM key generated in the Android Keystore with only the ciphertext on
disk, in `noBackupFilesDir`.
The AI service's base URL and model are ordinary settings. The AI
conversation itself is not persisted at all — it lives in memory and ends
with the process.
- Every file starts with a doc comment; one public declaration = one clear
responsibility.
