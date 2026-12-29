/// The single registry of every setting the app persists.
///
/// Keys used to live as private literals inside each settings object, so the
/// whole persisted surface could not be seen in one place — which makes
/// collisions and migrations easy to get wrong. They are centralised here (one
/// file to audit); each store keeps owning its own read/write logic and just
/// references a key from here.
///
/// A key is a typed [SettingKey], not a bare `String`. Its constructor is
/// private, so a `SettingKey` can only be minted in this library — every
/// instance is one of the `static const` fields below. Combined with the
/// [SettingsStore] facade (whose methods take a `SettingKey`, never a
/// `String`), an ad-hoc key physically cannot reach storage: the compiler
/// rejects it, not code review.
///
/// **Never change an existing string** without a migration: it is the storage
/// address of already-saved user data. New keys follow `<area>.<name>`.
library;

/// A typed handle to one persisted setting.
///
/// `T` is the value type stored under it (a phantom type — there is no field of
/// type `T`); it is what lets [SettingsStore] reject a type-mismatched read/write at
/// compile time. The private constructor is the closure: no code outside this
/// library can construct a `SettingKey`.
final class SettingKey<T> {
  const SettingKey._(this.name);

  /// The on-disk storage address. Public so [SettingsStore] (a separate
  /// library) can read it; harmless because no [SettingsStore] method accepts
  /// a raw `String`, so a name can never be fed back in to mint an ad-hoc key.
  final String name;
}

/// The typed key registry — the only source of [SettingKey]s in the app.
abstract final class SettingKeys {
  const SettingKeys._();

  /// First-launch onboarding completion flag. See `OnboardingStore`.
  static const SettingKey<bool> onboardingComplete = SettingKey<bool>._(
    'onboarding.complete',
  );

  /// The release-highlights version already stepped through (`'27.1'`).
  /// Returning users updating to a newer version see the full-page highlights
  /// once before Home; replay remains in More → Version Notes. See
  /// `ReleaseHighlightsStore`.
  static const SettingKey<String> seenReleaseHighlights = SettingKey<String>._(
    'releaseHighlights.seenVersion',
  );

  /// Selected UI language override (locale tag; empty/absent = system). See
  /// `LocaleController`.
  static const SettingKey<String> locale = SettingKey<String>._('app.locale');

  /// Selected theme mode (`light` / `dark`; empty/absent = follow system). See
  /// `ThemeController`.
  static const SettingKey<String> themeMode = SettingKey<String>._(
    'app.themeMode',
  );

  /// UI text scale (`small` / `large` / `huge`; absent = the OS size alone).
  /// Multiplies the accessibility size the user already set at OS level rather
  /// than replacing it. See `DisplaySettings`.
  static const SettingKey<String> textScale = SettingKey<String>._(
    'app.textScale',
  );

  /// UI text weight (`medium` / `bold`; absent = normal). See `DisplaySettings`.
  static const SettingKey<String> textWeight = SettingKey<String>._(
    'app.textWeight',
  );

  /// Colour-scheme contrast (`medium` / `high`; absent = standard). See
  /// `DisplaySettings`.
  static const SettingKey<String> contrast = SettingKey<String>._(
    'app.contrast',
  );

  /// Which colour-vision deficiency the app corrects for, or absent for none.
  /// See `core/a11y/color_vision.dart` and `ColorVisionController`.
  static const SettingKey<String> colorVision = SettingKey<String>._(
    'app.colorVision',
  );

  /// Default map overlay when opening the Map tab. See
  /// `DefaultMapLayerController` (`radar` / `satellite` / … / `dpm`).
  static const SettingKey<String> defaultMapLayer = SettingKey<String>._(
    'map.defaultLayer',
  );

  /// Whether every entry to the Map tab from the nav bar re-frames the whole
  /// island (absent = false: only the first open frames it, and a return
  /// keeps the last camera). See `DefaultMapLayerController`.
  static const SettingKey<bool> mapRecenterTaiwan = SettingKey<bool>._(
    'map.recenterTaiwan',
  );

  /// User-customised layer order in the map layer picker (layer ids,
  /// most-preferred first; empty = the surface's declared order). See
  /// `MapLayerOrderController`.
  static const SettingKey<List<String>> mapLayerOrder =
      SettingKey<List<String>>._('map.layerOrder');

  /// User-customised category order in the map layer picker (category names,
  /// most-preferred first; empty = the declared category order). See
  /// `MapLayerOrderController`.
  static const SettingKey<List<String>> mapLayerCategoryOrder =
      SettingKey<List<String>>._('map.layerCategoryOrder');

  /// Map layer ids the user hid from the picker (empty = every layer shown).
  /// See `MapLayerVisibilityController`.
  static const SettingKey<List<String>> mapLayerHiddenIds =
      SettingKey<List<String>>._('map.layerHiddenIds');

  /// Whether the OSM street/building overlay is on (absent = off, except the
  /// disaster-prevention layer's own forced default). See
  /// `GsiOverlayController`.
  static const SettingKey<bool> mapGsiEnabled = SettingKey<bool>._(
    'map.gsiEnabled',
  );

  /// Enabled OSM overlay sub-layer groups ([GsiLayerGroup] names; absent =
  /// every group except the ones [gsiDefaultDisabledGroups] starts off). See
  /// `GsiOverlayController`.
  static const SettingKey<List<String>> mapGsiEnabledGroups =
      SettingKey<List<String>>._('map.gsiEnabledGroups');

  /// Whether the base map's terrain-relief hillshade is shown (absent =
  /// true). See `MapScaffold`.
  static const SettingKey<bool> mapShowTerrain = SettingKey<bool>._(
    'map.showTerrain',
  );

  /// Whether the base map's township-name labels are shown (absent = true).
  /// See `MapScaffold`.
  static const SettingKey<bool> mapShowTownLabels = SettingKey<bool>._(
    'map.showTownLabels',
  );

  /// The four reference-chrome toggles a raster layer (radar, QPESUMS,
  /// satellite, wind forecast) redraws over itself — one shared preference
  /// for every layer, all absent = true. See `MapReferenceOutlineController`.
  static const SettingKey<bool> mapShowGlobalOutline = SettingKey<bool>._(
    'map.showGlobalOutline',
  );
  static const SettingKey<bool> mapShowCountyOutline = SettingKey<bool>._(
    'map.showCountyOutline',
  );
  static const SettingKey<bool> mapShowTownOutline = SettingKey<bool>._(
    'map.showTownOutline',
  );
  static const SettingKey<bool> mapShowScanRange = SettingKey<bool>._(
    'map.showScanRange',
  );

  /// Whether the radar echo also draws the lightning strikes of the frame it is
  /// showing (absent = false — it is extra data over the echo, not chrome, so
  /// it is opt-in). See `RadarMapLayer`.
  static const SettingKey<bool> mapRadarShowLightning = SettingKey<bool>._(
    'map.radarShowLightning',
  );

  /// Whether the radar echo also draws the station wind arrows of the frame it
  /// is showing (absent = false, for the same reason as the lightning one).
  /// Mutually exclusive with [mapRadarShowLightning] — the two sets of marks
  /// cover each other, so `RadarMapLayer` turns one off when the other goes on
  /// and both may be saved off, never both on.
  static const SettingKey<bool> mapRadarShowWind = SettingKey<bool>._(
    'map.radarShowWind',
  );

  /// Radar echo colour palette (`highContrast` / `redGreen` / `custom`; absent
  /// = CWA standard). The legacy `jma` token is still read as `highContrast`.
  /// See `RadarPaletteController` and `RadarMapLayer`.
  static const SettingKey<String> mapRadarPalette = SettingKey<String>._(
    'map.radarPalette',
  );

  /// User-edited radar ramp colours, one `#RRGGBB` per custom dBZ anchor in
  /// `RadarPaletteTransform.customDbz` order. Absent = the default custom
  /// ramp. See `RadarPaletteController`.
  static const SettingKey<List<String>> mapRadarPaletteCustom =
      SettingKey<List<String>>._('map.radarPalette.custom');

  /// Saved Home township codes (ordered list). See `RegionStore`.
  static const SettingKey<List<String>> savedRegionCodes =
      SettingKey<List<String>>._('home.savedRegionCodes');

  /// Experimental weather-animation override. See `ExperimentalSettings`.
  static const SettingKey<String> weatherMode = SettingKey<String>._(
    'experimental.weatherMode',
  );

  /// Experimental time-of-day override for the backdrop. See
  /// `ExperimentalSettings`.
  static const SettingKey<String> skyTimeMode = SettingKey<String>._(
    'experimental.skyTimeMode',
  );

  /// Whether the hidden experimental options are unlocked. Hidden behind ten
  /// taps on the Developer page's version row so accidental users never see
  /// them. See `ExperimentalSettings`.
  static const SettingKey<bool> experimentalUnlocked = SettingKey<bool>._(
    'experimental.unlocked',
  );

  /// Whether the Data tab lists the phone seismometer (absent = false). An
  /// Experimental features option, off until the user turns it on. See
  /// `ExperimentalSettings`.
  static const SettingKey<bool> experimentalSeismometer = SettingKey<bool>._(
    'experimental.seismometer',
  );

  /// The station the spectrogram layer last showed, network first (`ET.TNN1`).
  /// See `WaveformController`.
  static const SettingKey<String> waveformStation = SettingKey<String>._(
    'waveform.station',
  );

  /// Whether the LoRa mesh (Meshtastic) surfaces exist (absent = false). An
  /// Experimental features option, off until the user accepts the warning:
  /// the More entry, its route and the map layer all appear only then. See
  /// `ExperimentalSettings`.
  static const SettingKey<bool> experimentalMeshtastic = SettingKey<bool>._(
    'experimental.meshtastic',
  );

  /// Last push token — the FCM registration token on Android, the raw APNs
  /// device token on iOS (backend registration keys on whichever this
  /// platform actually uses). See `NotificationService`.
  static const SettingKey<String> pushToken = SettingKey<String>._(
    'notification.pushToken',
  );

  /// Notification-channel catalogue version (forces Android re-create). See
  /// `NotificationService`.
  static const SettingKey<int> channelVersion = SettingKey<int>._(
    'notification.channelVersion',
  );

  /// The volume chosen per alert category on Android, one
  /// `<category>=<alarm|notification>` per category that is not on its
  /// default (absent = every category on its default). See `AlertVolumes`.
  static const SettingKey<List<String>> alertVolumes =
      SettingKey<List<String>>._('notification.alertVolumes');

  /// The township code the user pinned as their location by hand; absent while
  /// the location comes from the device (GPS). See `LocationMode`.
  static const SettingKey<String> manualLocationTown = SettingKey<String>._(
    'location.manualTown',
  );

  /// When the More page's warning about a township set by hand was last
  /// dismissed (device-clock millis); absent while it has not been dismissed
  /// since the location was last set by hand. See `LocationMode.showsWarning`.
  static const SettingKey<int> manualLocationWarningDismissedAtMs =
      SettingKey<int>._('location.manualWarningDismissedAt');

  /// When the foreground reporter last *attempted* `updateDeviceLocation`,
  /// answered or not (device-clock UTC millis). The next attempt waits until
  /// 60 s after it — the cool-down after a 429 included.
  static const SettingKey<int> deviceLocationUpdatedAtMs = SettingKey<int>._(
    'location.deviceLocationUpdatedAtMs',
  );

  /// SHA-256 of the last push token a `/v2/location` report was answered for
  /// with a 2xx — a hash, because the token itself is already stored under
  /// [pushToken]. See `DeviceRegistration`.
  static const SettingKey<String> registeredTokenHash = SettingKey<String>._(
    'location.registeredTokenHash',
  );

  /// When a `/v2/location` report from the app last got a 2xx (calibrated UTC
  /// millis). Unlike [deviceLocationUpdatedAtMs] this is never written for a
  /// failure, so it can say how stale the server's record is.
  static const SettingKey<int> deviceReportedAtMs = SettingKey<int>._(
    'location.deviceReportedAtMs',
  );

  /// The location report the server has not yet answered with a 2xx, as JSON:
  /// `{"lat": …, "lng": …, "takenAt": <calibrated UTC millis>}`. Absent when
  /// there is none; only a 2xx, a refusal for good or a newer background
  /// report removes it. See `DeviceLocationReporter`.
  static const SettingKey<String> pendingLocationReport = SettingKey<String>._(
    'location.pendingReport',
  );

  /// SHA-256 of the last (push token, push-to-start token, Live Activities
  /// switch) triple the notify backend answered with a 2xx — or refused for
  /// good. A hash, so neither token is stored again. A triple that differs, or
  /// an answer older than six hours, is pending. See `LiveActivityRegistration`.
  static const SettingKey<String> liveActivityReportedHash =
      SettingKey<String>._('notification.liveActivityReportedHash');

  /// When that answer came (calibrated UTC millis).
  static const SettingKey<int> liveActivityReportedAtMs = SettingKey<int>._(
    'notification.liveActivityReportedAtMs',
  );

  /// SHA-256 of the last (push token, Live Update capability) pair the notify
  /// backend answered with a 2xx — or refused for good. A hash, so the token
  /// is not stored again. A pair that differs, or an answer older than six
  /// hours, is pending. Android only. See `LiveUpdateRegistration`.
  static const SettingKey<String> liveUpdateReportedHash = SettingKey<String>._(
    'notification.liveUpdateReportedHash',
  );

  /// When that answer came (calibrated UTC millis).
  static const SettingKey<int> liveUpdateReportedAtMs = SettingKey<int>._(
    'notification.liveUpdateReportedAtMs',
  );

  /// The radio `MeshLink` keeps reconnecting to (BLE id), and its name for
  /// display. Their presence *is* the intent to stay connected — removed by
  /// `MeshLink.detach()`, which is the only thing that stops reconnection.
  static const SettingKey<String> meshDeviceId = SettingKey<String>._(
    'meshtastic.deviceId',
  );
  static const SettingKey<String> meshDeviceName = SettingKey<String>._(
    'meshtastic.deviceName',
  );

  /// Local (never pushed) mesh notifications. Messages default on; new-node
  /// alerts default **off** — a busy mesh introduces neighbours all day. See
  /// `MeshAlerts`.
  static const SettingKey<bool> meshNotifyMessages = SettingKey<bool>._(
    'meshtastic.notifyMessages',
  );
  static const SettingKey<bool> meshNotifyNodes = SettingKey<bool>._(
    'meshtastic.notifyNodes',
  );

  /// Whether the mesh map layer hides MQTT-only nodes. Defaults to **true** —
  /// see `MeshNodeStore.excludeMqtt`.
  static const SettingKey<bool> meshExcludeMqtt = SettingKey<bool>._(
    'map.meshExcludeMqtt',
  );

  /// The slot the DPIP channel was last provisioned at. Display only — the
  /// disconnected chat page defaults to this conversation; nothing ever
  /// *sends* on a remembered slot.
  static const SettingKey<int> meshDpipChannel = SettingKey<int>._(
    'meshtastic.dpipChannel',
  );

  /// The newest release the update dialog has already offered (tag, e.g.
  /// `v3.2.1`). The prompt is once per version, so this is written the moment
  /// the dialog is shown — see `UpdatePrompt`.
  static const SettingKey<String> updatePromptedVersion = SettingKey<String>._(
    'update.promptedVersion',
  );

  /// The build ordinal the update dialog has already offered.
  ///
  /// The ordinal rather than the tag, because that is what decides "newer"
  /// now: a label may be styled however it likes, so remembering the name
  /// cannot answer "have I already offered something at least this new".
  /// [updatePromptedVersion] stays for builds made before the ordinal existed.
  static const SettingKey<int> updatePromptedBuild = SettingKey<int>._(
    'update.promptedBuild',
  );

  /// The App Store version the update prompt last offered (`26.5`), for an
  /// App Store install.
  ///
  /// Apart from [updatePromptedVersion] on purpose. Before the store check,
  /// App Store installs were prompted from GitHub the moment a release was
  /// tagged, so that key already holds versions the store had not yet served —
  /// read here, it would hide the first offer the store can actually honour.
  static const SettingKey<String> storeUpdatePromptedVersion =
      SettingKey<String>._('update.storePromptedVersion');

  /// The Play version code the update prompt last offered, for a Play
  /// install. Apart from [updatePromptedBuild] for the same reason: a GitHub
  /// prompt wrote the same ordinal before Play had the build.
  static const SettingKey<int> storeUpdatePromptedBuild = SettingKey<int>._(
    'update.storePromptedBuild',
  );

  /// When the update prompt last offered a store update (device-clock UTC
  /// millis). The next store prompt waits three days: Play's internal track
  /// receives a snapshot on every push to main, so an internal tester would
  /// otherwise be offered one nearly every day. See `storeCheckHold`.
  static const SettingKey<int> storeUpdatePromptedAtMs = SettingKey<int>._(
    'update.storePromptedAtMs',
  );

  /// When the store was last asked for an update (device-clock UTC millis).
  /// It is asked at most every six hours: Apple's lookup is ~17.6 KB with no
  /// ETag, too much to spend on every cold start of a phone on a metered
  /// plan. See `storeCheckHold`.
  static const SettingKey<int> storeUpdateCheckedAtMs = SettingKey<int>._(
    'update.storeCheckedAtMs',
  );

  /// Whether the live/replay EEW feeds are filtered down to 中央氣象署 (CWA)
  /// alerts only. Defaults to true, matching the legacy app. See
  /// `EewCwaOnlySettings`.
  static const SettingKey<bool> eewCwaOnly = SettingKey<bool>._(
    'earthquake.eewCwaOnly',
  );

  /// Whether the seismic monitor speaks the estimated intensity before the EEW
  /// warning sound. Defaults to false — it delays the sound. See
  /// `EewSpokenAnnouncementSettings`.
  static const SettingKey<bool> eewSpokenAnnouncement = SettingKey<bool>._(
    'earthquake.eewSpokenAnnouncement',
  );

  /// Selected LB / Core API region. See `RegionSelection`.
  ///
  /// Colon-form kept as-is (pre-existing storage address).
  static const SettingKey<String> regionLb = SettingKey<String>._(
    'network:region:lb',
  );
  static const SettingKey<String> regionCore = SettingKey<String>._(
    'network:region:core',
  );

  /// The AI chat's AI service: its OpenAI-compatible base URL and the model
  /// to ask for. The API key is **not** a setting — it lives in the platform's
  /// key storage (`SecretKey.aiApiKey`), because settings are backed up. See
  /// `AiSettingsRepositoryImpl`.
  static const SettingKey<String> aiBaseUrl = SettingKey<String>._(
    'ai.baseUrl',
  );
  static const SettingKey<String> aiModel = SettingKey<String>._('ai.model');

  /// Whether the AI chat's explanation page has been read and dismissed.
  static const SettingKey<bool> aiIntroSeen = SettingKey<bool>._(
    'ai.introSeen',
  );

  /// Whether this install signed in to an ExpTech account. The token itself is
  /// in the platform's key storage (`SecretKey.accountSession`), which on iOS
  /// survives deleting the app; a token without this mark is a leftover. See
  /// `AccountController`.
  static const SettingKey<bool> accountSignedIn = SettingKey<bool>._(
    'account.signedIn',
  );
}
