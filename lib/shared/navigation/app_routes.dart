/// Central registry of route names and paths.
///
/// Every route identifier lives here so the router and any feature can navigate
/// by name (`context.goNamed` / `pushNamed`) without importing another feature's
/// page widget — that import would couple features together and the layering
/// gate rejects it. `path` is the URL registered in the router; `name` is the
/// stable identifier used to navigate.
abstract final class AppRoutes {
  const AppRoutes._();

  // Bottom-navigation branches, in shell order.
  static const String home = 'home';
  static const String homePath = '/home';

  static const String events = 'events';
  static const String eventsPath = '/events';

  /// One event card with every report it has had — pushed over the shell
  /// from the Events tab and the home sheet. Takes the card id as an `:id`
  /// path parameter and, optionally, a `?region=` township code whose text
  /// the reports carry (the nationwide text without one).
  static const String eventDetail = 'eventDetail';
  static const String eventDetailPath = '/event/:id';

  /// One event card on a plain map of its own: its area drawn, a back chip,
  /// and its detail in the bottom sheet. Pushed with an `EventMapRequest` as
  /// `extra` (the detail request that also gives the area); without one — a
  /// restored or typed link — it opens [eventDetail] instead.
  static const String eventMap = 'eventMap';
  static const String eventMapPath = '/event/:id/map';

  static const String map = 'map';
  static const String mapPath = '/map';

  /// Bottom-nav "資料" hub (was the Earthquake slot).
  static const String data = 'data';
  static const String dataPath = '/data';

  /// Earthquake report catalogue — nested under [dataPath].
  static const String earthquake = 'earthquake';
  static const String earthquakePath = 'earthquake';

  /// A single report's detail (震度/規模 breakdown) — nested under
  /// [earthquakePath] with an `:id` path parameter (the report id).
  static const String earthquakeReport = 'earthquakeReport';
  static const String earthquakeReportPath = ':id';

  /// RTS + EEW replay from a report's "重播" chip — nested under
  /// [earthquakeReportPath]. Takes the replay start instant as a required
  /// `?t=` query parameter (Unix ms); the `:id` param above is unused by the
  /// replay page itself, just inherited from the parent route.
  static const String earthquakeReplay = 'earthquakeReplay';
  static const String earthquakeReplayPath = 'replay';

  /// Live EEW monitor — nested under [dataPath].
  static const String eew = 'eew';
  static const String eewPath = 'eew';

  /// Weather observation ranking — nested under [dataPath].
  /// Optional `?tab=` —
  /// `rain|temperature|tempExtremes|wind|gust|humidity|pressure`.
  static const String weatherRanking = 'weatherRanking';
  static const String weatherRankingPath = 'weather-ranking';

  /// Lunar phase — nested under [dataPath]. Local computation only.
  static const String moon = 'moon';
  static const String moonPath = 'moon';

  /// Phone seismometer — nested under [dataPath].
  static const String seismometer = 'seismometer';
  static const String seismometerPath = 'seismometer';

  /// Daylight, twilight and the solar terms — nested under [dataPath].
  static const String sun = 'sun';
  static const String sunPath = 'sun';

  /// The planets tonight — nested under [dataPath].
  static const String planets = 'planets';
  static const String planetsPath = 'planets';

  /// Tonight's observing window and what is up — nested under [dataPath].
  static const String tonight = 'tonight';
  static const String tonightPath = 'tonight';

  /// 農曆 and upcoming eclipses — nested under [dataPath].
  static const String almanac = 'almanac';
  static const String almanacPath = 'almanac';

  /// The naked-eye sky chart — nested under [dataPath].
  static const String skyChart = 'skyChart';
  static const String skyChartPath = 'sky-chart';

  /// Astronomical tidal forcing — nested under [dataPath].
  static const String tide = 'tide';
  static const String tidePath = 'tide';

  static const String more = 'more';
  static const String morePath = '/more';

  /// The AI assistant, pushed over the shell from Home's region bar.
  static const String ai = 'ai';
  static const String aiPath = '/ai';

  /// The AI chat's service setup (URL, key, model), pushed over the shell.
  static const String aiSettings = 'aiSettings';
  static const String aiSettingsPath = '/ai-settings';

  // First-launch onboarding (intro → terms → permissions), shown before the
  // shell until completed.
  static const String onboarding = 'onboarding';
  static const String onboardingPath = '/onboarding';

  /// One-time full-page update highlights inserted once before Home after
  /// updating to a new release cycle. Replay lives at [releaseHighlights].
  static const String releaseHighlightsIntro = 'releaseHighlightsIntro';
  static const String releaseHighlightsIntroPath = '/whats-new';

  // Full-screen routes pushed over the shell.
  static const String experimental = 'experimental';
  static const String experimentalPath = '/experimental';

  static const String developer = 'developer';
  static const String developerPath = '/developer';

  // Appearance / language settings, pushed over the shell from the More tab.
  static const String display = 'display';
  static const String displayPath = '/display';

  static const String language = 'language';
  static const String languagePath = '/language';

  /// Default Map-tab overlay (also drives bottom-nav icon/label).
  static const String defaultMapLayer = 'defaultMapLayer';
  static const String defaultMapLayerPath = '/default-map-layer';

  /// Which agencies' EEW alerts the monitor/replay/list show.
  static const String eewSource = 'eewSource';
  static const String eewSourcePath = '/eew-source';

  /// Whether the monitor speaks the estimated intensity before the warning
  /// sound — a page of its own rather than a switch in the menu, so the
  /// trade it makes has somewhere to be explained.
  static const String spokenIntensity = 'spokenIntensity';
  static const String spokenIntensityPath = '/spoken-intensity';

  static const String log = 'log';
  static const String logPath = '/log';

  /// LoRa mesh (Meshtastic) BLE test page — scan/connect/chat against a radio.
  static const String meshtastic = 'meshtastic';
  static const String meshtasticPath = '/meshtastic';

  /// App release notes (GitHub releases).
  static const String changelog = 'changelog';
  static const String changelogPath = '/changelog';

  /// This build's own release note — the version card's detail page.
  static const String versionNotes = 'versionNotes';
  static const String versionNotesPath = '/version-notes';

  /// This release's highlights — the version card's second detail page
  /// (一般用戶 / 深入技術).
  static const String releaseHighlights = 'releaseHighlights';
  static const String releaseHighlightsPath = '/release-highlights';

  // Saved-region management: the manage page (view/remove saved townships)
  // opens the picker to add. Saved townships feed the Home region bar.
  static const String regionManage = 'regionManage';
  static const String regionManagePath = '/region';

  // Region picker: the city list, then the township list within a city
  // (`:city` path parameter).
  static const String regionSelect = 'regionSelect';
  static const String regionSelectPath = '/region-select';

  static const String regionSelectCity = 'regionSelectCity';
  static const String regionSelectCityPath = ':city';

  /// Permission checklist (權限檢查) — the same rows onboarding shows, kept
  /// reachable afterwards because a missing alert is usually a missing grant.
  static const String permissions = 'permissions';
  static const String permissionsPath = '/permissions';

  // Per-channel push notification settings.
  static const String notifySettings = 'notifySettings';
  static const String notifySettingsPath = '/notify-settings';

  /// Sample alerts, fired locally. A child of the settings page because it is
  /// the same subject seen from the other side: settings decide what gets sent,
  /// this shows what the phone does with it.
  static const String notifyTest = 'notifyTest';
  static const String notifyTestPath = 'test';

  /// Where the location comes from: the GPS (the default), or one township
  /// set by hand behind a warning.
  static const String locationMode = 'locationMode';
  static const String locationModePath = '/location-mode';

  /// The township picker of [locationMode]; pops with the chosen `Town`.
  static const String locationModeTown = 'locationModeTown';
  static const String locationModeTownPath = 'town';

  /// The ExpTech account: signing in, and what is signed in.
  static const String account = 'account';
  static const String accountPath = '/account';

  // Support / in-app-purchase page.
  static const String sponsor = 'sponsor';
  static const String sponsorPath = '/sponsor';

  /// The read-only bug-tracker mirror, pushed from the More list.
  static const String bugTracker = 'bugTracker';
  static const String bugTrackerPath = '/bug-tracker';

  /// The year-in-review story, pushed full-screen over the shell from the More
  /// tab's banner. Takes the year as an optional `?year=` query parameter (the
  /// current year when it is missing); a year without a review opens More.
  static const String yearReview = 'yearReview';
  static const String yearReviewPath = '/year-review';

  /// One bug thread with its replies.
  static const String bugThread = 'bugThread';
  static const String bugThreadPath = 'thread/:id';
}
