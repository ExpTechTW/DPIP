// coverage:ignore-file
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fil.dart';
import 'app_localizations_id.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_th.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_yue.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fil'),
    Locale('id'),
    Locale('ja'),
    Locale('ko'),
    Locale('th'),
    Locale('vi'),
    Locale('yue'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    Locale.fromSubtags(
      languageCode: 'zh',
      countryCode: 'HK',
      scriptCode: 'Hant',
    ),
    Locale('zh', 'TW'),
  ];

  /// No description provided for @typhoonValueLat.
  ///
  /// In en, this message translates to:
  /// **'{lat}°N'**
  String typhoonValueLat(String lat);

  /// Body of the skip-permissions confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Without location and notifications, DPIP can\'t alert you to earthquakes and disasters near you in real time. You can still grant them later in Settings.'**
  String get onboardingSkipBody;

  /// No description provided for @rainInterval24h.
  ///
  /// In en, this message translates to:
  /// **'24 h'**
  String get rainInterval24h;

  /// Home rain trend subtitle: heavy rain forecast to stop partway through the hour
  ///
  /// In en, this message translates to:
  /// **'Heavy rain likely to stop in {minutes} minutes'**
  String homeRainTrendHeavyStopping(int minutes);

  /// Label above the map timeline's date (the radar observation time), e.g. Observed / 2026/07/14
  ///
  /// In en, this message translates to:
  /// **'Observed'**
  String get mapTimelineObserved;

  /// Warning above the map timeline when rapid scrubbing outruns its bounded render queue
  ///
  /// In en, this message translates to:
  /// **'Frame updates paused because you\'re scrubbing too fast. Slow down to resume.'**
  String get mapTimelineScrubPaused;

  /// Title of the region picker (city list) page
  ///
  /// In en, this message translates to:
  /// **'Select a region'**
  String get regionSelectTitle;

  /// Label for the skyTimeNoon option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Noon'**
  String get skyTimeNoon;

  /// County-border overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Keeps county borders legible under the radar echo.'**
  String get radarCountyOutlineSubtitle;

  /// Himawari visible-red channel (B03, 0.64 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Red (B03)'**
  String get mapLayerSatelliteB03;

  /// Label for the felt-intensity range filter
  ///
  /// In en, this message translates to:
  /// **'Intensity'**
  String get reportFilterIntensity;

  /// Map layer switcher label for the lightning strike timeline
  ///
  /// In en, this message translates to:
  /// **'Lightning'**
  String get mapLayerLightning;

  /// Restroom type: male restroom
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get restroomTypeMale;

  /// Age of the last received packet
  ///
  /// In en, this message translates to:
  /// **'Last received'**
  String get meshtasticLastReceived;

  /// Tooltip on the area-intensity sort toggle when tapping it switches to an alphabetical county list
  ///
  /// In en, this message translates to:
  /// **'Sort by county'**
  String get reportDetailSortByCounty;

  /// Permission row: unused-app restrictions (Android)
  ///
  /// In en, this message translates to:
  /// **'Keep app active'**
  String get onboardingPermUnusedApp;

  /// Permission row description: unused-app restrictions
  ///
  /// In en, this message translates to:
  /// **'Android pauses apps you haven\'t opened in a while and revokes their permissions — which stops disaster alerts reaching your area.'**
  String get onboardingPermUnusedAppDesc;

  /// Permission row title: whether the OS lets the app run background work at all (Android 'Restricted' battery state / iOS Background App Refresh).
  ///
  /// In en, this message translates to:
  /// **'Background activity'**
  String get onboardingPermBackgroundExec;

  /// Permission row description for background activity.
  ///
  /// In en, this message translates to:
  /// **'Without this the app is never woken to report where you are.'**
  String get onboardingPermBackgroundExecDesc;

  /// Permission row title shown only on manufacturers that add their own battery manager (Samsung, Xiaomi, Huawei, OPPO, vivo...).
  ///
  /// In en, this message translates to:
  /// **'Manufacturer battery settings'**
  String get onboardingPermVendorPower;

  /// Permission row description for the manufacturer battery manager. {brand} is the device manufacturer name.
  ///
  /// In en, this message translates to:
  /// **'{brand} stops background work for apps you have not opened recently. The app cannot detect or change this — please allow it by hand.'**
  String onboardingPermVendorPowerDesc(String brand);

  /// Home rain trend subtitle: peak intensity below the light-rain threshold
  ///
  /// In en, this message translates to:
  /// **'Light showers possible'**
  String get homeRainTrendScattered;

  /// Time since the radio booted
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get meshtasticUptime;

  /// Ranking tab for recorded daily high/low/range (not current temp)
  ///
  /// In en, this message translates to:
  /// **'Daily extremes'**
  String get weatherRankingTempExtremes;

  /// Theme option: always light
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// Hint under the terrain-relief setting
  ///
  /// In en, this message translates to:
  /// **'Show shaded terrain relief on the base map'**
  String get mapTerrainReliefHint;

  /// Placeholder for a text packet with no body
  ///
  /// In en, this message translates to:
  /// **'(empty message)'**
  String get meshtasticEmptyMessage;

  /// Section header on the More page for saved regions
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get moreSectionRegion;

  /// Name of the Himawari infrared layer in the layer picker
  ///
  /// In en, this message translates to:
  /// **'Himawari Infrared (B13)'**
  String get mapLayerSatellite;

  /// AED Saturday opening hours row label
  ///
  /// In en, this message translates to:
  /// **'Saturday hours'**
  String get aedHoursSaturday;

  /// Phase: new moon
  ///
  /// In en, this message translates to:
  /// **'New moon'**
  String get moonPhaseNew;

  /// Notify page section header
  ///
  /// In en, this message translates to:
  /// **'Earthquake early warning'**
  String get notifySectionEew;

  /// Map compass tooltip: re-points the camera to north-up
  ///
  /// In en, this message translates to:
  /// **'Reset north'**
  String get mapResetNorth;

  /// No description provided for @rainInterval2d.
  ///
  /// In en, this message translates to:
  /// **'2 d'**
  String get rainInterval2d;

  /// Hint under the township-names setting
  ///
  /// In en, this message translates to:
  /// **'Show township names when zoomed in'**
  String get mapTownLabelsHint;

  /// Dismisses a dialog without acting
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Tsunami warnings only'**
  String get notifyOptTsunamiWarning;

  /// Himawari night fog / low-cloud brightness-temperature-difference layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Night Fog'**
  String get mapLayerSatelliteBtdFog;

  /// Section header on the More page grouping advanced/developer entries
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get moreSectionAdvanced;

  /// More page section header: Meshtastic mesh network
  ///
  /// In en, this message translates to:
  /// **'Mesh network'**
  String get moreSectionMesh;

  /// Chip to rank by daily high minus low
  ///
  /// In en, this message translates to:
  /// **'Diurnal range'**
  String get weatherRankingExtremeRange;

  /// Title of the standalone permission checklist page
  ///
  /// In en, this message translates to:
  /// **'Permission check'**
  String get permissionsTitle;

  /// Screen-reader label for the permission warning dot
  ///
  /// In en, this message translates to:
  /// **'Permissions need attention'**
  String get permissionsAttention;

  /// Intro line on the permission checklist page
  ///
  /// In en, this message translates to:
  /// **'DPIP needs these permissions to alert you in time. A missing one is the usual reason an alert never arrived.'**
  String get permissionsBody;

  /// More-menu entry that opens the notification-settings page
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get notifySettingsMenu;

  /// Choice-sheet label suffix marking the platform home map app, with the app name
  ///
  /// In en, this message translates to:
  /// **'{app} (default)'**
  String mapAppDefault(String app);

  /// Trend chart range toggle: last 24 hours
  ///
  /// In en, this message translates to:
  /// **'24h'**
  String get trendRange24h;

  /// Explains the JMA cloud-top enhancement band rendering
  ///
  /// In en, this message translates to:
  /// **'Grayscale base, tinted below −40 °C to highlight cloud-top height'**
  String get mapLayerStyleJmaTooltip;

  /// Map layer switcher label for the rainfall station layer
  ///
  /// In en, this message translates to:
  /// **'Rainfall'**
  String get mapLayerRain;

  /// Name of the QPESUMS next-1-hour precipitation forecast layer in the layer picker
  ///
  /// In en, this message translates to:
  /// **'1h Rain Forecast'**
  String get mapLayerQpesums;

  /// Section title in map overlay settings menus: base-map settings
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapOverlaySectionMap;

  /// Map setting: show the base map's hillshade relief
  ///
  /// In en, this message translates to:
  /// **'Terrain relief'**
  String get mapTerrainRelief;

  /// Tooltip on the control that collapses the map legend
  ///
  /// In en, this message translates to:
  /// **'Hide legend'**
  String get mapLegendCollapse;

  /// Title of the new-version dialog
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableTitle;

  /// Body of the new-version dialog
  ///
  /// In en, this message translates to:
  /// **'Version {version} is out.'**
  String updateAvailableBody(String version);

  /// Update dialog body when the store provides an update without a display version
  ///
  /// In en, this message translates to:
  /// **'A new update is available in the store.'**
  String get updateAvailableStoreBody;

  /// No description provided for @updateSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip this one'**
  String get updateSkip;

  /// No description provided for @updateViewChangelog.
  ///
  /// In en, this message translates to:
  /// **'View changes'**
  String get updateViewChangelog;

  /// No description provided for @updateOpenAppStore.
  ///
  /// In en, this message translates to:
  /// **'App Store'**
  String get updateOpenAppStore;

  /// No description provided for @updateOpenTestFlight.
  ///
  /// In en, this message translates to:
  /// **'TestFlight'**
  String get updateOpenTestFlight;

  /// No description provided for @updateOpenPlayStore.
  ///
  /// In en, this message translates to:
  /// **'Play Store'**
  String get updateOpenPlayStore;

  /// No description provided for @updateDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get updateDownload;

  /// Update prompt: the primary button that opens the store listing to update
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get updateNow;

  /// Update prompt: where a sideloaded build updates from (the GitHub release page); a product name
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get updateSourceGitHub;

  /// Update prompt: what a screen reader says for the version chip, e.g. From v26.4 to v26.5
  ///
  /// In en, this message translates to:
  /// **'From {from} to {to}'**
  String updateVersionChange(String from, String to);

  /// Changelog action that reveals pre-release snapshots
  ///
  /// In en, this message translates to:
  /// **'Show snapshots'**
  String get changelogShowSnapshots;

  /// More-menu entry and page title for GitHub release notes
  ///
  /// In en, this message translates to:
  /// **'Changelog'**
  String get changelogTitle;

  /// Sort order: newest / largest first
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get reportFilterOrderDesc;

  /// What an MQTT node is
  ///
  /// In en, this message translates to:
  /// **'Nodes bridged over the internet, not heard by radio'**
  String get meshtasticExcludeMqttSubtitle;

  /// Title of the dialog explaining CWA 新制 vs 舊制 intensity
  ///
  /// In en, this message translates to:
  /// **'Intensity scales'**
  String get reportFilterIntensityInfoTitle;

  /// Layer-switcher label for the typhoon map layer
  ///
  /// In en, this message translates to:
  /// **'Typhoon'**
  String get mapLayerTyphoon;

  /// Tooltip for the radar overlay-options chip beside the layer switcher
  ///
  /// In en, this message translates to:
  /// **'Radar overlay options'**
  String get radarOverlayMenuTooltip;

  /// Mesh nodes section header
  ///
  /// In en, this message translates to:
  /// **'Nodes'**
  String get meshtasticNodes;

  /// Send message button
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get meshtasticSend;

  /// Tooltip for the L7 storm-band radio option
  ///
  /// In en, this message translates to:
  /// **'Level-7 wind field + average circle (purple)'**
  String get typhoonOverlayStormL7Tooltip;

  /// AED venue type row label
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get aedType;

  /// More-menu link title for the Terms of Service
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// Typhoon UI: typhoonLegendCircle25
  ///
  /// In en, this message translates to:
  /// **'Storm circle (L10)'**
  String get typhoonLegendCircle25;

  /// Support page title and the More-menu entry that opens it
  ///
  /// In en, this message translates to:
  /// **'Support DPIP'**
  String get sponsorTitle;

  /// Short Map-tab bottom-nav / default-layer picker label for satellite
  ///
  /// In en, this message translates to:
  /// **'Satellite'**
  String get mapNavSatellite;

  /// Data-update time beside the home rain trend title, Taipei wall clock HH:mm
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String homeRainTrendUpdated(String time);

  /// Onboarding next-step button
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// Chip to keep one extreme station per township
  ///
  /// In en, this message translates to:
  /// **'Township'**
  String get weatherRankingMergeTown;

  /// Map layer switcher label for the real-time seismic monitor (RTS)
  ///
  /// In en, this message translates to:
  /// **'Seismic Monitor'**
  String get mapLayerMonitor;

  /// More-menu link to the ExpTech YouTube channel
  ///
  /// In en, this message translates to:
  /// **'YouTube'**
  String get moreYoutube;

  /// More-menu link to the DPIP Threads account
  ///
  /// In en, this message translates to:
  /// **'DPIP Threads'**
  String get moreThreads;

  /// More-menu link to the DPIP Instagram account
  ///
  /// In en, this message translates to:
  /// **'DPIP Instagram'**
  String get moreInstagram;

  /// More-menu link to the DPIP Facebook page
  ///
  /// In en, this message translates to:
  /// **'DPIP Facebook'**
  String get moreFacebook;

  /// Support page section header for recurring subscription tiers
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get sponsorSubscriptions;

  /// No description provided for @typhoonValueLon.
  ///
  /// In en, this message translates to:
  /// **'{lon}°E'**
  String typhoonValueLon(String lon);

  /// Label for the experimental sky time-of-day override.
  ///
  /// In en, this message translates to:
  /// **'Sky time'**
  String get skyTime;

  /// Label for the weatherModeCloudy option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Cloudy'**
  String get weatherModeCloudy;

  /// Label for the skyTimeDusk option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Dusk'**
  String get skyTimeDusk;

  /// Firmware version
  ///
  /// In en, this message translates to:
  /// **'Firmware'**
  String get meshtasticFirmware;

  /// Explains that endTime covers through the end of that calendar day
  ///
  /// In en, this message translates to:
  /// **'End day: through 24:00 (Taipei)'**
  String get reportFilterDateEndNote;

  /// Sort reports by magnitude
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get reportFilterSortMagnitude;

  /// Legend: node known but not heard recently
  ///
  /// In en, this message translates to:
  /// **'Silent'**
  String get meshtasticSilent;

  /// Section title in map overlay lists: the seismic-monitor overlays
  ///
  /// In en, this message translates to:
  /// **'Earthquakes & tsunami'**
  String get mapLayerCategoryEarthquake;

  /// Himawari ozone-band channel (B12, 9.6 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Ozone (B12)'**
  String get mapLayerSatelliteB12;

  /// Restroom venue category: other
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get restroomCategoryOther;

  /// 24h forecast series high and low air temperatures
  ///
  /// In en, this message translates to:
  /// **'High {high}°C · Low {low}°C'**
  String homeForecastHighLow(String high, String low);

  /// A temperature tick beside the 24h forecast curve (its highest at the top, lowest at the bottom), with the unit.
  ///
  /// In en, this message translates to:
  /// **'{temp}°C'**
  String homeForecastAxisTemp(String temp);

  /// Action on the location banner to open system settings
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get locationBannerFix;

  /// Collapsed map-legend chip label / tooltip — tap to expand
  ///
  /// In en, this message translates to:
  /// **'Legend'**
  String get mapLegendExpand;

  /// Title of the monitor map's list of the townships that shook hardest in the last minute.
  ///
  /// In en, this message translates to:
  /// **'Intensity ranking'**
  String get monitorIntensityRanking;

  /// Calm state of the earthquake monitor when the live feed reports no alert
  ///
  /// In en, this message translates to:
  /// **'No active earthquake early warning'**
  String get eewNone;

  /// Secondary badge on the typhoon sheet hero: the CWA typhoon serial number, e.g. TY 4
  ///
  /// In en, this message translates to:
  /// **'TY {no}'**
  String typhoonTyNo(String no);

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Tsunami advisories and warnings'**
  String get notifyOptTsunamiAll;

  /// Tooltip for the mesh layer's options chip
  ///
  /// In en, this message translates to:
  /// **'Node options'**
  String get meshtasticLayerOptions;

  /// Terms page continue button
  ///
  /// In en, this message translates to:
  /// **'Agree and continue'**
  String get onboardingAgreeContinue;

  /// Button that re-runs a failed request
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// The radio's node number
  ///
  /// In en, this message translates to:
  /// **'Node ID'**
  String get meshtasticNodeId;

  /// Eyebrow label on the detail header for a numbered CWA report
  ///
  /// In en, this message translates to:
  /// **'No. {number} Significant Earthquake'**
  String reportDetailNumbered(String number);

  /// Subtitle under each storm-band option (fill + dashed avg)
  ///
  /// In en, this message translates to:
  /// **'With average circle'**
  String get typhoonOverlayStormBandSubtitle;

  /// Tooltip for the restroom toggle in the disaster-map overlay menu
  ///
  /// In en, this message translates to:
  /// **'Show public restrooms'**
  String get disasterMapOverlayRestroomTooltip;

  /// App bar title for the weather station ranking page
  ///
  /// In en, this message translates to:
  /// **'Observation rankings'**
  String get weatherRankingTitle;

  /// Home rain trend subtitle: heavy rain that keeps up through the hour
  ///
  /// In en, this message translates to:
  /// **'Heavy rain continuing for the next hour'**
  String get homeRainTrendHeavySustained;

  /// Notify page section header
  ///
  /// In en, this message translates to:
  /// **'Tsunami'**
  String get notifySectionTsunami;

  /// Restroom venue category: park
  ///
  /// In en, this message translates to:
  /// **'Park'**
  String get restroomCategoryPark;

  /// Snackbar shown when an external link fails to open in the browser
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link'**
  String get moreLinkOpenFailed;

  /// Theme option: always dark
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Footer action that restores previously bought purchases
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get sponsorRestore;

  /// Creating/verifying the DPIP channel
  ///
  /// In en, this message translates to:
  /// **'Setting up the DPIP channel…'**
  String get meshtasticChannelWorking;

  /// Button applying the DPIP LoRa region
  ///
  /// In en, this message translates to:
  /// **'Switch to TW'**
  String get meshtasticRegionSwitch;

  /// Section: packet counters
  ///
  /// In en, this message translates to:
  /// **'Traffic'**
  String get meshtasticTraffic;

  /// Explains the Dvorak BD band rendering
  ///
  /// In en, this message translates to:
  /// **'Dvorak BD curve — the stepped grayscale for tropical-cyclone intensity analysis'**
  String get mapLayerStyleBdTooltip;

  /// Tooltip for the AED toggle in the disaster-map overlay menu
  ///
  /// In en, this message translates to:
  /// **'Show AED locations'**
  String get disasterMapOverlayAedTooltip;

  /// Map layer switcher label for the humidity layer
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get mapLayerHumidity;

  /// Satellite legend note: the daytime RGB recipes fade out across the terminator and are transparent at night
  ///
  /// In en, this message translates to:
  /// **'Night = transparent, the basemap shows'**
  String get mapLayerSatelliteTransparentNight;

  /// Scan in progress
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get meshtasticScanning;

  /// Snackbar shown when trying to add a region beyond the cap
  ///
  /// In en, this message translates to:
  /// **'You can save up to {max} regions'**
  String regionSelectFull(int max);

  /// Pill on the red unread divider in the mesh chat log
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get meshtasticNewMessages;

  /// Section header over the radio's 24h battery chart
  ///
  /// In en, this message translates to:
  /// **'Battery history'**
  String get meshtasticBatteryHistory;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'avg'**
  String get meshtasticStatAvg;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'peak'**
  String get meshtasticStatPeak;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'drain'**
  String get meshtasticStatDrain;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'lasts'**
  String get meshtasticStatEta;

  /// Estimated time until the pack is full
  ///
  /// In en, this message translates to:
  /// **'full in'**
  String get meshtasticStatFull;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'trend'**
  String get meshtasticStatTrend;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'charging'**
  String get meshtasticStatCharging;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'stable'**
  String get meshtasticStatStable;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'Known'**
  String get meshtasticNodesTotal;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get meshtasticNodesOnline;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get meshtasticRx;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get meshtasticTx;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'Node history'**
  String get meshtasticNodesHistory;

  /// Mesh chart label
  ///
  /// In en, this message translates to:
  /// **'Traffic history'**
  String get meshtasticTrafficHistory;

  /// Battery time-left estimate
  ///
  /// In en, this message translates to:
  /// **'~{n}h'**
  String meshtasticEtaHours(int n);

  /// Battery time-left estimate
  ///
  /// In en, this message translates to:
  /// **'~{n}d'**
  String meshtasticEtaDays(int n);

  /// Meshtastic test page title
  ///
  /// In en, this message translates to:
  /// **'Meshtastic'**
  String get meshtasticTitle;

  /// Title of the tinted card above the More menu that opens the project website
  ///
  /// In en, this message translates to:
  /// **'Official website'**
  String get moreWebsiteTitle;

  /// Bottom-nav label and page title for the More tab
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// Which channel DPIP payloads use
  ///
  /// In en, this message translates to:
  /// **'DPIP channel'**
  String get meshtasticDpipChannel;

  /// Section header for DPM sub-layer toggles in the overlay menu
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get disasterMapOverlaySectionLayers;

  /// Himawari near-infrared channel (B05, 1.6 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Near-Infrared (B05)'**
  String get mapLayerSatelliteB05;

  /// No description provided for @typhoonLabelNe.
  ///
  /// In en, this message translates to:
  /// **'NE'**
  String get typhoonLabelNe;

  /// Toast shown after copying a message
  ///
  /// In en, this message translates to:
  /// **'Message copied'**
  String get meshtasticCopied;

  /// Empty state when the report catalogue has no rows
  ///
  /// In en, this message translates to:
  /// **'No earthquake reports'**
  String get reportListEmpty;

  /// Footer when the report catalogue has no further pages
  ///
  /// In en, this message translates to:
  /// **'End of list'**
  String get reportListEnd;

  /// Himawari True Color RGB composite layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari True Color'**
  String get mapLayerSatelliteTruecolor;

  /// Section header for optional typhoon overlays (probability, warning)
  ///
  /// In en, this message translates to:
  /// **'Overlays'**
  String get typhoonOverlaySectionExtra;

  /// Label for the S-wave arrival countdown tile
  ///
  /// In en, this message translates to:
  /// **'S-wave'**
  String get eewSWave;

  /// Another app holds the BLE link
  ///
  /// In en, this message translates to:
  /// **'Another app is using this radio'**
  String get meshtasticBusyTitle;

  /// Restroom venue category: cultural / leisure activity venue
  ///
  /// In en, this message translates to:
  /// **'Cultural'**
  String get restroomCategoryCultural;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Max. sustained wind near centre'**
  String get typhoonLabelWind;

  /// Hint under the national-border toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Every country\'s outer frame'**
  String get radarGlobalOutlineHint;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Disaster information'**
  String get notifyEvacuation;

  /// Typhoon UI: typhoonLegendCircle15
  ///
  /// In en, this message translates to:
  /// **'Gale circle (L7)'**
  String get typhoonLegendCircle15;

  /// Astronomy section header in the data catalogue
  ///
  /// In en, this message translates to:
  /// **'Astronomy'**
  String get dataSectionAstronomy;

  /// Home rain trend subtitle: light rain that keeps up through the hour
  ///
  /// In en, this message translates to:
  /// **'Light rain continuing for the next hour'**
  String get homeRainTrendLightSustained;

  /// Generic headline when an async request fails
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get commonError;

  /// Phase: waning crescent
  ///
  /// In en, this message translates to:
  /// **'Waning crescent'**
  String get moonPhaseWaningCrescent;

  /// Section: battery and uptime
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get meshtasticPower;

  /// Label on the map timeline when the newest (latest) frame is selected
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get mapTimelineNow;

  /// Displays a selected filter range (intensity, magnitude, depth, or dates)
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String reportFilterRange(String start, String end);

  /// Button that opens the official CWA report page in a browser
  ///
  /// In en, this message translates to:
  /// **'Report page'**
  String get reportDetailOpenReport;

  /// Trend chart range toggle: last 7 days
  ///
  /// In en, this message translates to:
  /// **'7d'**
  String get trendRange7d;

  /// List of counties under a typhoon warning
  ///
  /// In en, this message translates to:
  /// **'Areas: {areas}'**
  String typhoonWarningAreas(String areas);

  /// Section title in the rainfall menu: the accumulation-interval choices
  ///
  /// In en, this message translates to:
  /// **'Time window'**
  String get rainIntervalSection;

  /// Title of the notification-settings page
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifyTitle;

  /// Transmit power
  ///
  /// In en, this message translates to:
  /// **'TX power'**
  String get meshtasticTxPower;

  /// Restroom detail row label for the venue category
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get restroomCategoryLabel;

  /// Snackbar shown when a purchase restore has been requested
  ///
  /// In en, this message translates to:
  /// **'Restoring purchases…'**
  String get sponsorRestoring;

  /// Support page intro paragraph explaining why donations help
  ///
  /// In en, this message translates to:
  /// **'DPIP is dedicated to real-time disaster-prevention information, with no ads or other revenue model. Your support helps us keep the servers running and keep developing.'**
  String get sponsorIntro;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Avg. radius of Beaufort 10 winds'**
  String get typhoonLabelStormAvg;

  /// Restroom venue category: commercial establishment
  ///
  /// In en, this message translates to:
  /// **'Commercial'**
  String get restroomCategoryCommercial;

  /// AED city / district row label
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get aedRegion;

  /// Home rain trend subtitle: light rain forecast to stop partway through the hour
  ///
  /// In en, this message translates to:
  /// **'Light rain likely to stop in {minutes} minutes'**
  String homeRainTrendLightStopping(int minutes);

  /// Section header over origin time / epicenter / magnitude / depth
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get reportDetailInfo;

  /// Short Map-tab bottom-nav / default-layer picker label for wind
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get mapNavWind;

  /// Tooltip for the wind-forecast overlay-options chip beside the layer switcher.
  ///
  /// In en, this message translates to:
  /// **'Wind forecast overlay options'**
  String get windForecastOverlayMenuTooltip;

  /// X-axis tick label on the home rain trend chart, minutes from now
  ///
  /// In en, this message translates to:
  /// **'{minute} min'**
  String homeRainTrendMinute(int minute);

  /// No description provided for @rainInterval6h.
  ///
  /// In en, this message translates to:
  /// **'6 h'**
  String get rainInterval6h;

  /// Restroom type: not specified
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get restroomTypeUnspecified;

  /// Short hint under the strike-probability toggle
  ///
  /// In en, this message translates to:
  /// **'Hides the forecast cone'**
  String get typhoonOverlayProbabilityHint;

  /// Satellite legend row: the country/global border, drawn bright yellow over the imagery
  ///
  /// In en, this message translates to:
  /// **'Country border'**
  String get mapLayerSatelliteGlobalOutline;

  /// Short Map-tab bottom-nav / default-layer picker label for temperature
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get mapNavTemperature;

  /// Typhoon map legend: forecast waypoint
  ///
  /// In en, this message translates to:
  /// **'Forecast point'**
  String get typhoonLegendForecastPoint;

  /// Date section header for reports that originated yesterday (Taipei)
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get reportListYesterday;

  /// Section header on the More page grouping external website links
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get moreSectionLinks;

  /// Banner/headline when a realtime feed has gone offline
  ///
  /// In en, this message translates to:
  /// **'Connection lost'**
  String get feedOffline;

  /// Banner over a list shown from the copy saved last time because the server could not be reached; {age} is a duration such as '5 minutes' (durationMinutes/Hours/Days)
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect · showing data from {age} ago'**
  String freshnessSavedCopy(String age);

  /// Banner over a list shown from a saved copy whose age is unknown, because the server could not be reached
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect · showing saved data'**
  String get freshnessSavedCopyUnknownAge;

  /// A duration in whole minutes, used inside other sentences (e.g. how old saved data is)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String durationMinutes(int count);

  /// A duration in whole hours, used inside other sentences (e.g. how old saved data is)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String durationHours(int count);

  /// A duration in whole days, used inside other sentences (e.g. how old saved data is)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String durationDays(int count);

  /// Status word on the replay page when the replayed instant is older than the RTS retention window: the replay is running, the server just has no shaking snapshot that far back. Never 'offline' — the feed is not broken
  ///
  /// In en, this message translates to:
  /// **'Replaying'**
  String get feedReplaying;

  /// Colour-style option: Dvorak BD curve stepped grayscale
  ///
  /// In en, this message translates to:
  /// **'Dvorak BD'**
  String get mapLayerStyleBd;

  /// Section header on the More page for language and theme
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get moreSectionDisplay;

  /// No description provided for @rainInterval3d.
  ///
  /// In en, this message translates to:
  /// **'3 d'**
  String get rainInterval3d;

  /// Explanatory subtitle on the default-map-layer settings page
  ///
  /// In en, this message translates to:
  /// **'The Map tab opens on this overlay. The bottom-navigation icon and label follow this choice.'**
  String get defaultMapLayerSubtitle;

  /// AED free-text description row label
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get aedDescription;

  /// Tooltip for radar underlay (mutex with IR)
  ///
  /// In en, this message translates to:
  /// **'Radar echo closest to the typhoon bulletin time'**
  String get typhoonOverlayWeatherRadarTooltip;

  /// Permission row description: location
  ///
  /// In en, this message translates to:
  /// **'Target alerts to where you are.'**
  String get onboardingPermLocationDesc;

  /// Himawari CO₂-band channel (B16, 13.3 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari CO₂ (B16)'**
  String get mapLayerSatelliteB16;

  /// Empty state when the realtime event feed has nothing in effect
  ///
  /// In en, this message translates to:
  /// **'No active events'**
  String get homeActiveEventsEmpty;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Centre location'**
  String get typhoonLabelPosition;

  /// Label before highest/lowest (or desc/asc) chips on ranking
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get weatherRankingBy;

  /// CWA class: mild typhoon (past-track colour)
  ///
  /// In en, this message translates to:
  /// **'Mild typhoon'**
  String get typhoonIntensityMild;

  /// Hint under the national-border toggle in the wind-forecast overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Every country\'s outer frame'**
  String get windForecastGlobalOutlineHint;

  /// No description provided for @rainInterval1h.
  ///
  /// In en, this message translates to:
  /// **'1 h'**
  String get rainInterval1h;

  /// Label for the estimated felt intensity at the user's location
  ///
  /// In en, this message translates to:
  /// **'Estimated at my location'**
  String get eewLocalIntensity;

  /// Name of the composite radar reflectivity layer in the layer picker
  ///
  /// In en, this message translates to:
  /// **'Radar Reflectivity'**
  String get mapLayerRadar;

  /// Restroom venue category: religious / ceremonial venue
  ///
  /// In en, this message translates to:
  /// **'Religious'**
  String get restroomCategoryReligious;

  /// Device role (client, router...)
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get meshtasticRole;

  /// Cloud-mask category: cloudy
  ///
  /// In en, this message translates to:
  /// **'Cloudy'**
  String get mapLayerSatelliteCloudCloudy;

  /// Label for the skyTimeSunrise option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get skyTimeSunrise;

  /// Chat button that scrolls back to the newest message
  ///
  /// In en, this message translates to:
  /// **'Jump to latest'**
  String get meshtasticJumpToLatest;

  /// Empty message log while connected
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get meshtasticNoMessages;

  /// Permission row description: notifications
  ///
  /// In en, this message translates to:
  /// **'Deliver earthquake, weather, and disaster alerts the moment they happen.'**
  String get onboardingPermNotifyDesc;

  /// Township-border overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Township borders'**
  String get radarTownOutline;

  /// Section header of the satellite band colour-style menu on the map
  ///
  /// In en, this message translates to:
  /// **'Colour style'**
  String get mapLayerStyleSection;

  /// Tooltip on the disaster-map overlay tune button
  ///
  /// In en, this message translates to:
  /// **'Disaster map layers'**
  String get disasterMapOverlayMenuTooltip;

  /// Google Play store link title (brand name)
  ///
  /// In en, this message translates to:
  /// **'Google Play'**
  String get moreGooglePlay;

  /// Legend: node heard within the online window
  ///
  /// In en, this message translates to:
  /// **'Heard recently'**
  String get meshtasticOnline;

  /// No description provided for @typhoonLabelSw.
  ///
  /// In en, this message translates to:
  /// **'SW'**
  String get typhoonLabelSw;

  /// Forecast lead time for a tapped track point
  ///
  /// In en, this message translates to:
  /// **'Forecast +{hours} h'**
  String typhoonForecastLead(String hours);

  /// Chip label for a stable release
  ///
  /// In en, this message translates to:
  /// **'Stable'**
  String get changelogTypeStable;

  /// Satellite legend note: the cloud-mask clear category is transparent so the basemap shows
  ///
  /// In en, this message translates to:
  /// **'Clear sky = transparent, the basemap shows'**
  String get mapLayerSatelliteTransparentClear;

  /// Section title in map overlay settings menus: the reference overlays
  ///
  /// In en, this message translates to:
  /// **'Reference layers'**
  String get mapOverlaySectionReference;

  /// Himawari visible-green channel (B02, 0.51 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Green (B02)'**
  String get mapLayerSatelliteB02;

  /// Empty state when a ranking list has no rows after filters
  ///
  /// In en, this message translates to:
  /// **'No observations to rank'**
  String get weatherRankingEmpty;

  /// Notify page section header
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get notifySectionOther;

  /// No description provided for @weatherRankingCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get weatherRankingCurrent;

  /// No description provided for @weatherRankingLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get weatherRankingLatest;

  /// No description provided for @weatherRankingPickTime.
  ///
  /// In en, this message translates to:
  /// **'Choose data time'**
  String get weatherRankingPickTime;

  /// Rain tab empty state when the picked data time has no rain snapshot at or before it
  ///
  /// In en, this message translates to:
  /// **'No rain data at this time'**
  String get weatherRankingRainMissingAt;

  /// Snapshot time and station count above a ranking list
  ///
  /// In en, this message translates to:
  /// **'Data time: {time}\n{count} stations'**
  String weatherRankingMeta(String time, int count);

  /// Terms agreement checkbox label
  ///
  /// In en, this message translates to:
  /// **'I have read and agree to the Terms of Service'**
  String get onboardingTermsAgree;

  /// Satellite legend note: NDVI below the bare-soil threshold is transparent
  ///
  /// In en, this message translates to:
  /// **'Below 0.1 = transparent (no vegetation)'**
  String get mapLayerSatelliteTransparentNoVegetation;

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Local intensity 4 or above'**
  String get notifyOptLocalIntensity4;

  /// S-wave arrival countdown state once the wave has arrived
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get eewArrived;

  /// Empty scan result
  ///
  /// In en, this message translates to:
  /// **'No Meshtastic devices found'**
  String get meshtasticNoDevices;

  /// Section title in map overlay lists: everyday-life facility overlays
  ///
  /// In en, this message translates to:
  /// **'Daily life'**
  String get mapLayerCategoryLife;

  /// Sort reports by max intensity
  ///
  /// In en, this message translates to:
  /// **'Intensity'**
  String get reportFilterSortIntensity;

  /// Connection state label
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get meshtasticStateDisconnected;

  /// CWA class: intense typhoon (past-track colour)
  ///
  /// In en, this message translates to:
  /// **'Intense typhoon'**
  String get typhoonIntensityIntense;

  /// Title of the layer-order editor, also the tooltip of the reorder button in the layer picker
  ///
  /// In en, this message translates to:
  /// **'Reorder layers'**
  String get mapLayerOrderTitle;

  /// No description provided for @mapLayerShow.
  ///
  /// In en, this message translates to:
  /// **'Show layer'**
  String get mapLayerShow;

  /// No description provided for @mapLayerHide.
  ///
  /// In en, this message translates to:
  /// **'Hide layer'**
  String get mapLayerHide;

  /// No description provided for @mapLayerShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get mapLayerShowAll;

  /// No description provided for @mapLayerHideAll.
  ///
  /// In en, this message translates to:
  /// **'Hide all'**
  String get mapLayerHideAll;

  /// Affirmative value in the disaster-map detail sheet
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get dpmYes;

  /// Chart placeholder before two samples exist
  ///
  /// In en, this message translates to:
  /// **'Not enough history yet'**
  String get meshtasticNoHistory;

  /// Shown in place of an intensity badge when a location's county isn't in this report's felt-area list at all
  ///
  /// In en, this message translates to:
  /// **'No intensity data'**
  String get reportDetailLocalIntensityUnavailable;

  /// Map layer switcher label for the GFS wind-forecast layer
  ///
  /// In en, this message translates to:
  /// **'GFS'**
  String get mapLayerWindForecastGfs;

  /// Label for the hypocentral-depth range filter
  ///
  /// In en, this message translates to:
  /// **'Depth'**
  String get reportFilterDepth;

  /// Hint shown until the user scrolls to the end
  ///
  /// In en, this message translates to:
  /// **'Scroll down to continue'**
  String get onboardingScrollHint;

  /// Short Map-tab bottom-nav / default-layer picker label for the 1h QPESUMS precipitation forecast
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get mapNavQpesums;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Weather advisories'**
  String get notifyAdvisory;

  /// Clears all filters in the report filter sheet
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reportFilterReset;

  /// Himawari modified normalised-difference water-index layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari MNDWI'**
  String get mapLayerSatelliteMndwi;

  /// Section header for L7/L10 storm-band choices in the overlay menu
  ///
  /// In en, this message translates to:
  /// **'Storm wind'**
  String get typhoonOverlaySectionStorm;

  /// Phase: full moon
  ///
  /// In en, this message translates to:
  /// **'Full moon'**
  String get moonPhaseFull;

  /// Label above a chat message whose body was not text and is shown as a hex dump. {size} is a formatted byte count, e.g. "24 B".
  ///
  /// In en, this message translates to:
  /// **'Binary payload · {size}'**
  String meshtasticBinaryPayload(String size);

  /// Phase: waning gibbous
  ///
  /// In en, this message translates to:
  /// **'Waning gibbous'**
  String get moonPhaseWaningGibbous;

  /// Low-key line on the replay page when the replayed instant has no EEW yet: the replay is running and the feed is healthy, this second simply carries no bulletin
  ///
  /// In en, this message translates to:
  /// **'No EEW yet for this instant'**
  String get replayEewWaiting;

  /// Replay EEW line after repeated request failures. The feed is being retried; this must never read as 'no data'
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the EEW replay — retrying'**
  String get replayEewRetrying;

  /// Replay EEW line once the feed has gone offline: nothing usable has come back for long enough, whatever the reason. Says the data cannot be had right now, never that the event had no EEW
  ///
  /// In en, this message translates to:
  /// **'The EEW replay is temporarily unavailable'**
  String get replayEewUnavailable;

  /// Replay EEW line when three samples taken across the event found no bulletin. Deliberately 'was not detected', never 'none exists' — three samples cannot prove absence
  ///
  /// In en, this message translates to:
  /// **'No EEW was detected for this replay'**
  String get replayEewNone;

  /// Second line under replayEewNone, naming which instants were sampled so the headline is not read as a stronger claim
  ///
  /// In en, this message translates to:
  /// **'Sampled the start, middle, and end of the event'**
  String get replayEewNoneDetail;

  /// No description provided for @reportFilterIntensityInfoModernTitle.
  ///
  /// In en, this message translates to:
  /// **'Current (from 2020)'**
  String get reportFilterIntensityInfoModernTitle;

  /// Bulletin data time under the intensity chip (Taipei wall clock)
  ///
  /// In en, this message translates to:
  /// **'Data time\n{time}'**
  String typhoonDataTime(String time);

  /// Restroom type: accessible restroom
  ///
  /// In en, this message translates to:
  /// **'Accessible'**
  String get restroomTypeAccessible;

  /// More-menu section header for about / legal links
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get moreSectionAbout;

  /// Device picker sheet title
  ///
  /// In en, this message translates to:
  /// **'Select a radio'**
  String get meshtasticSelectDevice;

  /// Onboarding intro page body
  ///
  /// In en, this message translates to:
  /// **'DPIP is your disaster-prevention companion. It brings together earthquake early warnings, earthquake reports, weather, and hazard information, and alerts you the moment it matters.\n\n• Earthquakes: early warnings, intensity reports, and detailed reports\n• Weather: real-time thunderstorm messages and weather advisories\n• Tsunami and disaster information\n\nNext, we\'ll ask you to review the Terms of Service and grant a few permissions so DPIP can protect you in real time.'**
  String get onboardingIntroBody;

  /// Shelter detail capacity row label
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get shelterCapacityLabel;

  /// No description provided for @reportShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Earthquake share image'**
  String get reportShareTitle;

  /// No description provided for @reportSharePreview.
  ///
  /// In en, this message translates to:
  /// **'Image preview'**
  String get reportSharePreview;

  /// Screen reader label for the earthquake share preview while the previous image remains visible and a replacement is being generated
  ///
  /// In en, this message translates to:
  /// **'Updating image preview'**
  String get reportSharePreviewUpdating;

  /// No description provided for @reportShareFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get reportShareFormat;

  /// No description provided for @reportShareStoryFormat.
  ///
  /// In en, this message translates to:
  /// **'Story'**
  String get reportShareStoryFormat;

  /// No description provided for @reportSharePostFormat.
  ///
  /// In en, this message translates to:
  /// **'Social post'**
  String get reportSharePostFormat;

  /// No description provided for @reportShareLandscapeFormat.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get reportShareLandscapeFormat;

  /// No description provided for @reportShareMapMode.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get reportShareMapMode;

  /// No description provided for @reportShareTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get reportShareTheme;

  /// No description provided for @reportShareFollowApp.
  ///
  /// In en, this message translates to:
  /// **'Follow App'**
  String get reportShareFollowApp;

  /// No description provided for @reportShareNoMap.
  ///
  /// In en, this message translates to:
  /// **'No map'**
  String get reportShareNoMap;

  /// No description provided for @reportShareCluster.
  ///
  /// In en, this message translates to:
  /// **'Clusters'**
  String get reportShareCluster;

  /// No description provided for @reportShareStations.
  ///
  /// In en, this message translates to:
  /// **'Stations'**
  String get reportShareStations;

  /// No description provided for @reportShareTowns.
  ///
  /// In en, this message translates to:
  /// **'Townships'**
  String get reportShareTowns;

  /// No description provided for @reportDetailImageSaveSettingsRequired.
  ///
  /// In en, this message translates to:
  /// **'Allow photo access in Settings, then try saving again.'**
  String get reportDetailImageSaveSettingsRequired;

  /// No description provided for @reportDetailImageSaveRestricted.
  ///
  /// In en, this message translates to:
  /// **'Your device restricts access to photos.'**
  String get reportDetailImageSaveRestricted;

  /// No description provided for @reportDetailImageSaveUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Saving to photos is unavailable on this device.'**
  String get reportDetailImageSaveUnavailable;

  /// No description provided for @reportShareInstagram.
  ///
  /// In en, this message translates to:
  /// **'Instagram Stories'**
  String get reportShareInstagram;

  /// No description provided for @reportShareInstagramAccessibility.
  ///
  /// In en, this message translates to:
  /// **'Share to Instagram Stories'**
  String get reportShareInstagramAccessibility;

  /// No description provided for @reportShareInstagramUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Instagram Stories is currently unavailable on this device.'**
  String get reportShareInstagramUnavailable;

  /// No description provided for @reportShareInstagramOpened.
  ///
  /// In en, this message translates to:
  /// **'Instagram opened. Check the image in the Stories editor.'**
  String get reportShareInstagramOpened;

  /// No description provided for @reportShareInstagramLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open Instagram Stories. Try again.'**
  String get reportShareInstagramLaunchFailed;

  /// No description provided for @reportShareOtherMethods.
  ///
  /// In en, this message translates to:
  /// **'Other sharing methods'**
  String get reportShareOtherMethods;

  /// No description provided for @reportShareExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting image'**
  String get reportShareExporting;

  /// No description provided for @reportShareSend.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get reportShareSend;

  /// No description provided for @reportShareCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get reportShareCopy;

  /// No description provided for @reportShareSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get reportShareSave;

  /// No description provided for @reportShareCopied.
  ///
  /// In en, this message translates to:
  /// **'Image copied'**
  String get reportShareCopied;

  /// No description provided for @reportShareCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the image'**
  String get reportShareCopyFailed;

  /// No description provided for @reportShareUnsupportedLanguage.
  ///
  /// In en, this message translates to:
  /// **'Earthquake share images currently support Traditional Chinese (Taiwan) only.'**
  String get reportShareUnsupportedLanguage;

  /// No description provided for @reportShareUnsupportedReport.
  ///
  /// In en, this message translates to:
  /// **'This report lacks the verified data required to create a share image.'**
  String get reportShareUnsupportedReport;

  /// No description provided for @reportShareRendererUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The native image renderer is unavailable in this build.'**
  String get reportShareRendererUnavailable;

  /// No description provided for @reportShareRendererIncompatible.
  ///
  /// In en, this message translates to:
  /// **'The native renderer does not support this format.'**
  String get reportShareRendererIncompatible;

  /// No description provided for @reportShareCoverageTitle.
  ///
  /// In en, this message translates to:
  /// **'Outside supported map coverage'**
  String get reportShareCoverageTitle;

  /// No description provided for @reportShareCoverageMessage.
  ///
  /// In en, this message translates to:
  /// **'The map extent of this earthquake report is outside the supported area. You can still share earthquake information using the information card.'**
  String get reportShareCoverageMessage;

  /// No description provided for @reportShareSwitchToInformationCard.
  ///
  /// In en, this message translates to:
  /// **'Switch to 4:5 information card'**
  String get reportShareSwitchToInformationCard;

  /// No description provided for @reportShareTimeout.
  ///
  /// In en, this message translates to:
  /// **'Creating the image timed out. Try again.'**
  String get reportShareTimeout;

  /// No description provided for @reportShareRenderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the earthquake share image. Try again.'**
  String get reportShareRenderFailed;

  /// No description provided for @reportShareExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open system sharing. Try again.'**
  String get reportShareExportFailed;

  /// Section header over the CWA-rendered report image
  ///
  /// In en, this message translates to:
  /// **'Report image'**
  String get reportDetailImage;

  /// Label for the isoseismal map in the earthquake report
  ///
  /// In en, this message translates to:
  /// **'Isoseismal map'**
  String get reportDetailIntensityMap;

  /// Label for the peak ground acceleration map in the earthquake report
  ///
  /// In en, this message translates to:
  /// **'Peak ground acceleration map'**
  String get reportDetailPgaMap;

  /// Label for the peak ground velocity map in the earthquake report
  ///
  /// In en, this message translates to:
  /// **'Peak ground velocity map'**
  String get reportDetailPgvMap;

  /// Shown when the earthquake report isoseismal map has not yet been provided
  ///
  /// In en, this message translates to:
  /// **'Isoseismal map not yet available'**
  String get reportDetailIntensityMapUnavailable;

  /// Shown when the earthquake report peak ground acceleration map has not yet been provided
  ///
  /// In en, this message translates to:
  /// **'Peak ground acceleration map not yet available'**
  String get reportDetailPgaMapUnavailable;

  /// Shown when the earthquake report peak ground velocity map has not yet been provided
  ///
  /// In en, this message translates to:
  /// **'Peak ground velocity map not yet available'**
  String get reportDetailPgvMapUnavailable;

  /// Error shown when a report image fails to load, prompting the user to retry
  ///
  /// In en, this message translates to:
  /// **'Failed to load image. Please try again.'**
  String get reportDetailImageLoadFailed;

  /// Button label to retry loading a report image
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get reportDetailImageRetry;

  /// Connection state label
  ///
  /// In en, this message translates to:
  /// **'Configuring…'**
  String get meshtasticStateConfiguring;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Avg. radius of Beaufort 7 winds'**
  String get typhoonLabelGaleAvg;

  /// Permission row: notifications
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get onboardingPermNotify;

  /// Menu action clearing the message log
  ///
  /// In en, this message translates to:
  /// **'Clear messages'**
  String get meshtasticClearMessages;

  /// Toggle: local notification for an incoming mesh message
  ///
  /// In en, this message translates to:
  /// **'Notify on new messages'**
  String get meshtasticNotifyMessages;

  /// More-menu entry and page title for choosing the Map tab's default overlay
  ///
  /// In en, this message translates to:
  /// **'Default map layer'**
  String get defaultMapLayerSettings;

  /// More > Display: switch that makes every nav-bar entry to the Map tab re-frame the whole island (off by default).
  ///
  /// In en, this message translates to:
  /// **'Center on Taiwan'**
  String get mapRecenterTaiwanTitle;

  /// Subtitle of that switch: what turning it on does.
  ///
  /// In en, this message translates to:
  /// **'Re-frame the whole island every time you open the map'**
  String get mapRecenterTaiwanSubtitle;

  /// No description provided for @eewSourceSettings.
  ///
  /// In en, this message translates to:
  /// **'EEW source'**
  String get eewSourceSettings;

  /// No description provided for @eewSourceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose which agencies\' earthquake early warnings the app shows.'**
  String get eewSourceSubtitle;

  /// No description provided for @eewSourceAll.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get eewSourceAll;

  /// No description provided for @eewSourceAllDescription.
  ///
  /// In en, this message translates to:
  /// **'Show earthquake early warnings from every publishing agency.'**
  String get eewSourceAllDescription;

  /// No description provided for @eewSourceCwaOnly.
  ///
  /// In en, this message translates to:
  /// **'CWA only'**
  String get eewSourceCwaOnly;

  /// No description provided for @eewSourceCwaOnlyDescription.
  ///
  /// In en, this message translates to:
  /// **'Show only earthquake early warnings published by Taiwan\'s Central Weather Administration (CWA).'**
  String get eewSourceCwaOnlyDescription;

  /// Section header on the More page for notification settings
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get moreSectionNotify;

  /// Shown on the notify page when there is no push token yet
  ///
  /// In en, this message translates to:
  /// **'Push notifications aren\'t ready yet — try again shortly.'**
  String get notifyUnavailable;

  /// Button that restores the layer picker's default order
  ///
  /// In en, this message translates to:
  /// **'Reset order'**
  String get mapLayerOrderReset;

  /// Chip to keep one extreme station per county
  ///
  /// In en, this message translates to:
  /// **'County'**
  String get weatherRankingMergeCounty;

  /// More-page section header for the app-store download links
  ///
  /// In en, this message translates to:
  /// **'Get the app'**
  String get moreSectionApp;

  /// No description provided for @moreSectionBeta.
  ///
  /// In en, this message translates to:
  /// **'Beta'**
  String get moreSectionBeta;

  /// No description provided for @moreAndroidBeta.
  ///
  /// In en, this message translates to:
  /// **'Android beta'**
  String get moreAndroidBeta;

  /// No description provided for @moreTestFlight.
  ///
  /// In en, this message translates to:
  /// **'iOS beta (TestFlight)'**
  String get moreTestFlight;

  /// No description provided for @moreSectionPartners.
  ///
  /// In en, this message translates to:
  /// **'Partners'**
  String get moreSectionPartners;

  /// No description provided for @morePartnersNote.
  ///
  /// In en, this message translates to:
  /// **'Listed in order of partnership. Thank you to the individuals and companies whose contributions to disaster preparedness made DPIP possible.'**
  String get morePartnersNote;

  /// No description provided for @morePartnerGeoscience.
  ///
  /// In en, this message translates to:
  /// **'Geoscience'**
  String get morePartnerGeoscience;

  /// No description provided for @morePartnerTwds.
  ///
  /// In en, this message translates to:
  /// **'TWDS'**
  String get morePartnerTwds;

  /// No description provided for @morePartnerThinktron.
  ///
  /// In en, this message translates to:
  /// **'Thinktron'**
  String get morePartnerThinktron;

  /// No description provided for @morePartnerJimsun.
  ///
  /// In en, this message translates to:
  /// **'Jimsun Embedded'**
  String get morePartnerJimsun;

  /// No description provided for @reportFilterIntensityInfoLegacyBody.
  ///
  /// In en, this message translates to:
  /// **'Only levels 0–7. No 5− / 5+ / 6− / 6+ split.'**
  String get reportFilterIntensityInfoLegacyBody;

  /// Himawari sea-surface-temperature (ACSPO L3C) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Sea Surface Temperature'**
  String get mapLayerSatelliteSst;

  /// Tooltip for the QPESUMS forecast overlay-options chip beside the layer switcher.
  ///
  /// In en, this message translates to:
  /// **'QPESUMS overlay options'**
  String get qpesumsOverlayMenuTooltip;

  /// Label on the map timeline when the selected frame postdates the present
  ///
  /// In en, this message translates to:
  /// **'Future'**
  String get mapTimelineFuture;

  /// Legend for the purple dashed mean-radius storm circle
  ///
  /// In en, this message translates to:
  /// **'Average circle'**
  String get typhoonLegendCircleAvg;

  /// Depth value with unit in the filter sheet
  ///
  /// In en, this message translates to:
  /// **'{depth} km'**
  String reportFilterDepthKm(String depth);

  /// No description provided for @typhoonLabelSe.
  ///
  /// In en, this message translates to:
  /// **'SE'**
  String get typhoonLabelSe;

  /// Hint under the township-border toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'The finer mesh'**
  String get radarTownOutlineHint;

  /// S-wave arrival countdown in seconds
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String eewCountdown(int seconds);

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Peak gust'**
  String get typhoonLabelGust;

  /// External map app choice: Google Maps
  ///
  /// In en, this message translates to:
  /// **'Google Maps'**
  String get mapAppGoogleMaps;

  /// Footer link to the Terms of Use
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get sponsorTerms;

  /// Restroom type: gender-neutral restroom
  ///
  /// In en, this message translates to:
  /// **'Gender-neutral'**
  String get restroomTypeGenderNeutral;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Thunderstorm alerts'**
  String get notifyThunderstorm;

  /// Label for the skyTimeGolden option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Golden hour'**
  String get skyTimeGolden;

  /// Moon age label
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get moonAge;

  /// Section: LoRa settings
  ///
  /// In en, this message translates to:
  /// **'LoRa'**
  String get meshtasticRadioSettings;

  /// More-menu link to the ExpTech GitHub organisation
  ///
  /// In en, this message translates to:
  /// **'ExpTech GitHub'**
  String get moreGithub;

  /// Shown when no township code is available for the forecast API
  ///
  /// In en, this message translates to:
  /// **'Select a township to see the forecast'**
  String get homeForecastUnavailable;

  /// Title of the map layer-picker sheet
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get mapLayers;

  /// Layer sheet entry that hides the map controls and the navigation bar
  ///
  /// In en, this message translates to:
  /// **'Immersive map'**
  String get mapImmersive;

  /// Tooltip for the floating button that leaves immersive map mode
  ///
  /// In en, this message translates to:
  /// **'Exit immersive mode'**
  String get mapImmersiveExit;

  /// Board model
  ///
  /// In en, this message translates to:
  /// **'Hardware'**
  String get meshtasticHardware;

  /// Label next to the language picker on the welcome screen
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSettings;

  /// Language picker tooltip / label
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Apparent temperature for the selected forecast hour
  ///
  /// In en, this message translates to:
  /// **'Feels like {temp}°'**
  String homeForecastFeelsLike(String temp);

  /// Subtitle: weather tile matches typhoon report time
  ///
  /// In en, this message translates to:
  /// **'Aligned to bulletin time'**
  String get typhoonOverlayWeatherHint;

  /// Label for the skyTimeDawn option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Dawn'**
  String get skyTimeDawn;

  /// Label for the skyTimeAfternoon option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get skyTimeAfternoon;

  /// When a node last transmitted
  ///
  /// In en, this message translates to:
  /// **'Last heard'**
  String get meshtasticLastHeard;

  /// Typhoon UI: typhoonWarningTitle
  ///
  /// In en, this message translates to:
  /// **'Typhoon warning'**
  String get typhoonWarningTitle;

  /// More-menu link to DPIP's source repository on GitHub
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get moreSourceCode;

  /// Section title in map overlay lists: the weather-observation overlays
  ///
  /// In en, this message translates to:
  /// **'Weather observations'**
  String get mapLayerCategoryWeather;

  /// Himawari mid-level water-vapour channel (B09, 6.9 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Mid Water Vapour (B09)'**
  String get mapLayerSatelliteB09;

  /// Hint under the township-border toggle in the wind-forecast overlay menu.
  ///
  /// In en, this message translates to:
  /// **'The finer mesh'**
  String get windForecastTownOutlineHint;

  /// Himawari cloud-mask (Level-2 retrieval) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Cloud Mask'**
  String get mapLayerSatelliteCloudmask;

  /// Choice-sheet action: copy the point's coordinates
  ///
  /// In en, this message translates to:
  /// **'Copy coordinates'**
  String get mapAppCopyCoordinates;

  /// Intro paragraph for the intensity-scale info dialog
  ///
  /// In en, this message translates to:
  /// **'CWA changed the felt-intensity scale on 1 Jan 2020 (Taipei time).'**
  String get reportFilterIntensityInfoIntro;

  /// Short Map-tab bottom-nav / default-layer picker label for RTS seismic monitor
  ///
  /// In en, this message translates to:
  /// **'Earthquake'**
  String get mapNavEarthquake;

  /// Restroom cleanliness grade: average
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get restroomGradeAverage;

  /// Himawari cirrus / cloud-height brightness-temperature-difference layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Cirrus / Cloud Height'**
  String get mapLayerSatelliteBtdCo2;

  /// Permission row description: background location
  ///
  /// In en, this message translates to:
  /// **'Allow \"Always\" so alerts still target you when the app is closed.'**
  String get onboardingPermBackgroundDesc;

  /// Label above the map timeline's date when the frame times are forecast times, e.g. Forecast / 2026/07/14
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get mapTimelineForecast;

  /// Restroom detail row label for the toilet type
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get restroomTypeLabel;

  /// Earthquake report catalogue title (entry under the Data hub)
  ///
  /// In en, this message translates to:
  /// **'Earthquake'**
  String get navEarthquake;

  /// Tooltip for the L10 storm-band radio row
  ///
  /// In en, this message translates to:
  /// **'Level-10 wind field + average circle (yellow)'**
  String get typhoonOverlayStormL10Tooltip;

  /// Phase: waxing gibbous
  ///
  /// In en, this message translates to:
  /// **'Waxing gibbous'**
  String get moonPhaseWaxingGibbous;

  /// Header title over the report detail map's back button
  ///
  /// In en, this message translates to:
  /// **'Earthquake Report'**
  String get reportDetailTitle;

  /// More-menu link to the TREM detection report website
  ///
  /// In en, this message translates to:
  /// **'TREM detection report'**
  String get moreTremReport;

  /// Nearest-station name and observation time shown as small text under the home weather header name
  ///
  /// In en, this message translates to:
  /// **'{station} · Data {time}'**
  String weatherDataTime(String station, String time);

  /// Empty node list
  ///
  /// In en, this message translates to:
  /// **'No nodes heard yet'**
  String get meshtasticNoNodes;

  /// Legend: node reported over an MQTT bridge
  ///
  /// In en, this message translates to:
  /// **'Via MQTT (internet)'**
  String get meshtasticViaMqtt;

  /// County-border overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'County borders'**
  String get radarCountyOutline;

  /// Generic close button / action label
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// Restroom detail row label for the cleanliness grade
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get restroomGradeLabel;

  /// Rainfall accumulation since local midnight (API now)
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get rainIntervalNow;

  /// Chip/badge when a release matches the installed app version
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get changelogCurrentVersion;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Central pressure'**
  String get typhoonLabelPressure;

  /// Tooltip for the forecast callouts overlay toggle
  ///
  /// In en, this message translates to:
  /// **'Show forecast-point detail cards when zoomed in'**
  String get typhoonOverlayForecastCalloutsTooltip;

  /// AED opening-hours remark row label
  ///
  /// In en, this message translates to:
  /// **'Hours note'**
  String get aedOpenRemark;

  /// Onboarding permissions page intro
  ///
  /// In en, this message translates to:
  /// **'So DPIP can alert you the moment disaster strikes, please grant the following. You can change these anytime in system settings.'**
  String get onboardingPermsBody;

  /// Overlay-menu section for radar / IR under the typhoon vectors
  ///
  /// In en, this message translates to:
  /// **'Weather underlay'**
  String get typhoonOverlaySectionWeather;

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Current location only'**
  String get notifyOptWeatherLocal;

  /// Short Map-tab bottom-nav / default-layer picker label for rain
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get mapNavRain;

  /// Day unit for the moon age
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get moonDays;

  /// Unit footer under a map colour legend (e.g. Unit: dBZ)
  ///
  /// In en, this message translates to:
  /// **'Unit: {unit}'**
  String mapLegendUnit(String unit);

  /// Weather animation forced to a clear sky
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get weatherModeClear;

  /// Radio diagnostics sheet title
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get meshtasticRadio;

  /// Generic message when a loaded list is empty
  ///
  /// In en, this message translates to:
  /// **'Nothing to show'**
  String get commonEmpty;

  /// Himawari visible-blue channel (B01, 0.47 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Blue (B01)'**
  String get mapLayerSatelliteB01;

  /// Battery value when mains powered
  ///
  /// In en, this message translates to:
  /// **'External power'**
  String get meshtasticExternalPower;

  /// Phase: last quarter
  ///
  /// In en, this message translates to:
  /// **'Last quarter'**
  String get moonPhaseLastQuarter;

  /// Sort order: oldest / smallest first
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get reportFilterOrderAsc;

  /// Primary button on the report filter sheet — saves draft and searches
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get reportFilterApply;

  /// Shown in place of the report image when it fails to load
  ///
  /// In en, this message translates to:
  /// **'Report image not available'**
  String get reportDetailImageUnavailable;

  /// Save button on the CWA report image
  ///
  /// In en, this message translates to:
  /// **'Save image'**
  String get reportDetailImageSave;

  /// Confirmation after the report image was saved to the photo library
  ///
  /// In en, this message translates to:
  /// **'Saved to your photos'**
  String get reportDetailImageSaved;

  /// Shown when saving the report image failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the image'**
  String get reportDetailImageSaveFailed;

  /// Shown when the photo library refused the report image
  ///
  /// In en, this message translates to:
  /// **'Allow photo access to save the image'**
  String get reportDetailImageSavePermissionDenied;

  /// Button that opens the RTS/EEW replay starting from this report's origin time
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get reportDetailReplay;

  /// Disaster-map overlay menu toggle for public restrooms
  ///
  /// In en, this message translates to:
  /// **'Restrooms'**
  String get mapLayerRestroom;

  /// Restroom venue category: social welfare institution / gathering place
  ///
  /// In en, this message translates to:
  /// **'Welfare'**
  String get restroomCategoryWelfare;

  /// Restroom cleanliness grade: excellent
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get restroomGradeExcellent;

  /// Age of the last sent packet
  ///
  /// In en, this message translates to:
  /// **'Last sent'**
  String get meshtasticLastSent;

  /// The radio's long name
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get meshtasticName;

  /// Start scanning for Meshtastic radios
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get meshtasticScan;

  /// Section title in map overlay lists: numerical weather prediction (ECMWF/GFS) wind-field overlays
  ///
  /// In en, this message translates to:
  /// **'Numerical forecast'**
  String get mapLayerCategoryForecast;

  /// The radio rejected the channel write
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t set up the DPIP channel'**
  String get meshtasticChannelFailed;

  /// Theme option: follow the system light/dark setting
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// Himawari normalised-difference vegetation-index layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari NDVI'**
  String get mapLayerSatelliteNdvi;

  /// Typhoon map legend: forecast path
  ///
  /// In en, this message translates to:
  /// **'Forecast track'**
  String get typhoonLegendForecast;

  /// No description provided for @typhoonValueHpa.
  ///
  /// In en, this message translates to:
  /// **'{n} hPa'**
  String typhoonValueHpa(String n);

  /// Label for the precipitation metric in the home weather header
  ///
  /// In en, this message translates to:
  /// **'Precipitation'**
  String get weatherPrecipitation;

  /// Next full moon date label
  ///
  /// In en, this message translates to:
  /// **'Next full moon'**
  String get moonNextFullMoon;

  /// Hint in the disaster-map detail sheet when nothing is selected
  ///
  /// In en, this message translates to:
  /// **'Tap a marker on the map for details'**
  String get dpmSheetEmpty;

  /// Proceed past onboarding without granting permissions
  ///
  /// In en, this message translates to:
  /// **'Skip anyway'**
  String get onboardingSkipLeave;

  /// AED placement description row label
  ///
  /// In en, this message translates to:
  /// **'Placement'**
  String get aedPlaceDesc;

  /// Title of the confirm dialog shown when finishing onboarding without key permissions
  ///
  /// In en, this message translates to:
  /// **'Permissions not granted'**
  String get onboardingSkipTitle;

  /// Restroom type: family restroom
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get restroomTypeFamily;

  /// No description provided for @typhoonValueKm.
  ///
  /// In en, this message translates to:
  /// **'{n} km'**
  String typhoonValueKm(String n);

  /// Permission row: battery optimization (Android)
  ///
  /// In en, this message translates to:
  /// **'Battery exemption'**
  String get onboardingPermBattery;

  /// No description provided for @typhoonLabelNw.
  ///
  /// In en, this message translates to:
  /// **'NW'**
  String get typhoonLabelNw;

  /// Phase: waxing crescent
  ///
  /// In en, this message translates to:
  /// **'Waxing crescent'**
  String get moonPhaseWaxingCrescent;

  /// Restroom venue category: leisure / entertainment venue
  ///
  /// In en, this message translates to:
  /// **'Leisure'**
  String get restroomCategoryLeisure;

  /// Map layer switcher label for the air-temperature layer
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get mapLayerTemperature;

  /// AED venue category row label
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get aedCategory;

  /// Section: the radio's channel table
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get meshtasticChannels;

  /// Small button on the seismic monitor (mapLayerMonitor) while no station is alerting. Opens the spectrogram layer (waveformSpectrogram); an arrow icon follows the text. Keep it short.
  ///
  /// In en, this message translates to:
  /// **'Felt an earthquake? Check the spectrogram'**
  String get monitorSpectrogramHint;

  /// Shown in the monitor panel before the first RTS snapshot arrives
  ///
  /// In en, this message translates to:
  /// **'Waiting for data…'**
  String get monitorWaiting;

  /// Overlay menu: toggle forecast-point Flutter callout cards
  ///
  /// In en, this message translates to:
  /// **'Forecast tooltips'**
  String get typhoonOverlayForecastCallouts;

  /// Row label for the epicenter's latitude/longitude
  ///
  /// In en, this message translates to:
  /// **'Epicenter'**
  String get reportDetailEpicenter;

  /// Battery voltage
  ///
  /// In en, this message translates to:
  /// **'Voltage'**
  String get meshtasticVoltage;

  /// Map layer switcher subtitle
  ///
  /// In en, this message translates to:
  /// **'LoRa mesh nodes heard by your radio'**
  String get mapLayerMeshtasticSubtitle;

  /// Map layer switcher label for the wind-direction layer
  ///
  /// In en, this message translates to:
  /// **'Wind direction'**
  String get mapLayerWind;

  /// Row label for the report's magnitude
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get reportDetailMagnitude;

  /// Section header over the per-area/town felt-intensity breakdown
  ///
  /// In en, this message translates to:
  /// **'Intensity by area'**
  String get reportDetailAreaIntensity;

  /// No description provided for @rainInterval12h.
  ///
  /// In en, this message translates to:
  /// **'12 h'**
  String get rainInterval12h;

  /// Emphasized magnitude on a report list row
  ///
  /// In en, this message translates to:
  /// **'M{magnitude}'**
  String reportListMagnitude(String magnitude);

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Strong-motion monitor'**
  String get notifyMonitor;

  /// Onboarding finish button
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onboardingStart;

  /// Monthly price label for a subscription; price is the store-localized amount
  ///
  /// In en, this message translates to:
  /// **'{price} / month'**
  String sponsorPerMonth(String price);

  /// Map layer switcher label for the air-pressure layer
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get mapLayerPressure;

  /// Himawari near-infrared channel (B04, 0.86 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Near-Infrared (B04)'**
  String get mapLayerSatelliteB04;

  /// Satellite legend note: on the brightness-temperature-difference layers a near-zero difference is transparent — no absorber is present
  ///
  /// In en, this message translates to:
  /// **'Zero difference = transparent (no signal)'**
  String get mapLayerSatelliteTransparentZero;

  /// Shelter detail row: whether indoor shelter is provided
  ///
  /// In en, this message translates to:
  /// **'Indoor shelter'**
  String get shelterIndoorLabel;

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get notifyOptOff;

  /// Sort reports by origin time
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get reportFilterSortTime;

  /// Cloud-mask category: probably clear
  ///
  /// In en, this message translates to:
  /// **'Probably clear'**
  String get mapLayerSatelliteCloudProbablyClear;

  /// Weather animation forced to a thunderstorm
  ///
  /// In en, this message translates to:
  /// **'Thunderstorm'**
  String get weatherModeThunderstorm;

  /// Small home-header link that opens the map tab on the temperature layer at the nearest station
  ///
  /// In en, this message translates to:
  /// **'View on map'**
  String get homeViewOnMap;

  /// No description provided for @reportFilterIntensityInfoLegacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Legacy (before 2020)'**
  String get reportFilterIntensityInfoLegacyTitle;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Past movement speed'**
  String get typhoonLabelSpeed;

  /// Snackbar when the chosen map app cannot be opened on this device
  ///
  /// In en, this message translates to:
  /// **'Could not open {app}'**
  String mapAppOpenFailed(String app);

  /// Satellite legend note for the RGB-recipe products (True Color, Ash, …) that carry no single numerical scale
  ///
  /// In en, this message translates to:
  /// **'RGB composite (JMA recipe)'**
  String get mapLayerSatelliteRgbComposite;

  /// Packets received this session
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get meshtasticReceived;

  /// Chip to rank by recorded daily minimum temperature
  ///
  /// In en, this message translates to:
  /// **'Daily low'**
  String get weatherRankingExtremeLow;

  /// Himawari lower-level water-vapour channel (B10, 7.3 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Lower Water Vapour (B10)'**
  String get mapLayerSatelliteB10;

  /// Cloud-mask category: probably cloudy
  ///
  /// In en, this message translates to:
  /// **'Probably cloudy'**
  String get mapLayerSatelliteCloudProbablyCloudy;

  /// Satellite legend note: NDWI/MNDWI at zero or below is transparent — no water signal
  ///
  /// In en, this message translates to:
  /// **'≤ 0 = transparent (no water)'**
  String get mapLayerSatelliteTransparentNoWater;

  /// Shelter detail applicable-disaster categories row label
  ///
  /// In en, this message translates to:
  /// **'Disaster types'**
  String get shelterCategoryLabel;

  /// Connection state label
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get meshtasticStateConnecting;

  /// Moon page title
  ///
  /// In en, this message translates to:
  /// **'Moon'**
  String get moonTitle;

  /// Ranking tab/tile for peak gust speed
  ///
  /// In en, this message translates to:
  /// **'Gust'**
  String get weatherRankingGust;

  /// Apple App Store link title (brand name)
  ///
  /// In en, this message translates to:
  /// **'App Store'**
  String get moreAppStore;

  /// More-menu link to the ExpTech server status website
  ///
  /// In en, this message translates to:
  /// **'Server status'**
  String get moreServerStatus;

  /// Notify page section header
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get notifySectionWeather;

  /// LoRa modem preset
  ///
  /// In en, this message translates to:
  /// **'Modem preset'**
  String get meshtasticPreset;

  /// Section header on the Data hub for earthquake-related entries
  ///
  /// In en, this message translates to:
  /// **'Seismic'**
  String get dataSectionSeismic;

  /// Placeholder when a GitHub release has an empty markdown body
  ///
  /// In en, this message translates to:
  /// **'No notes for this release.'**
  String get changelogBodyEmpty;

  /// No description provided for @changelogOpenOnGitHub.
  ///
  /// In en, this message translates to:
  /// **'View on GitHub'**
  String get changelogOpenOnGitHub;

  /// World-country-border overlay toggle in the map's reference-layer overlay menus.
  ///
  /// In en, this message translates to:
  /// **'National borders'**
  String get radarGlobalOutline;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Emergency earthquake alert'**
  String get notifyEew;

  /// Region bar label for the whole-country view
  ///
  /// In en, this message translates to:
  /// **'National'**
  String get regionNationwide;

  /// Region bar label for the current GPS township
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get regionCurrent;

  /// Empty message log while not connected
  ///
  /// In en, this message translates to:
  /// **'Not connected to a radio'**
  String get meshtasticNotConnected;

  /// Label for the weatherModeSnow option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Snow'**
  String get weatherModeSnow;

  /// Map layer name: mesh nodes
  ///
  /// In en, this message translates to:
  /// **'Meshtastic nodes'**
  String get mapLayerMeshtastic;

  /// More-menu entry / title for the developer diagnostics page
  ///
  /// In en, this message translates to:
  /// **'Debug info'**
  String get moreDeveloper;

  /// Himawari longwave-infrared channel (B14, 11.2 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Longwave Infrared (B14)'**
  String get mapLayerSatelliteB14;

  /// Share of airtime seen busy
  ///
  /// In en, this message translates to:
  /// **'Channel use'**
  String get meshtasticChannelUse;

  /// Short Map-tab bottom-nav / default-layer picker label for lightning
  ///
  /// In en, this message translates to:
  /// **'Lightning'**
  String get mapNavLightning;

  /// Empty or failed forecast on the home sheet
  ///
  /// In en, this message translates to:
  /// **'No forecast available'**
  String get homeForecastEmpty;

  /// Support page section header for one-time tips
  ///
  /// In en, this message translates to:
  /// **'One-time'**
  String get sponsorOneTime;

  /// Himawari split-window brightness-temperature-difference layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Split Window'**
  String get mapLayerSatelliteBtdSplit;

  /// Permission row: background/Always location
  ///
  /// In en, this message translates to:
  /// **'Background location'**
  String get onboardingPermBackground;

  /// AED emergency contact phone row label
  ///
  /// In en, this message translates to:
  /// **'Emergency phone'**
  String get aedEmergencyPhone;

  /// Action in the disaster-map detail sheet: open the point in an external map app
  ///
  /// In en, this message translates to:
  /// **'Open in maps'**
  String get dpmOpenInMaps;

  /// Toggle: local notification when a new node is heard
  ///
  /// In en, this message translates to:
  /// **'Notify on new nodes'**
  String get meshtasticNotifyNodes;

  /// Permission row description: critical alerts
  ///
  /// In en, this message translates to:
  /// **'Let life-threatening earthquake warnings sound even in silent mode or Do Not Disturb.'**
  String get onboardingPermCriticalDesc;

  /// Satellite legend note: on the IR grayscale/enhancements the warm end is clear sky, drawn transparent so the basemap shows
  ///
  /// In en, this message translates to:
  /// **'Clear sky (warm end) = transparent, the basemap shows'**
  String get mapLayerSatelliteTransparentWarm;

  /// Packets sent this session
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get meshtasticSent;

  /// Section title for the home sheet township hourly forecast
  ///
  /// In en, this message translates to:
  /// **'24-hour forecast'**
  String get homeForecastTitle;

  /// Typhoon UI: typhoonLegendWarningAreas
  ///
  /// In en, this message translates to:
  /// **'Warning areas'**
  String get typhoonLegendWarningAreas;

  /// How many nodes the filter is hiding
  ///
  /// In en, this message translates to:
  /// **'{count} hidden'**
  String meshtasticExcludeMqttHidden(int count);

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Local intensity 1 or above'**
  String get notifyOptLocalIntensity1;

  /// Label on the map timeline when the selected frame predates the present
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get mapTimelinePast;

  /// Restroom type: female restroom
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get restroomTypeFemale;

  /// Date section header for reports that originated today (Taipei)
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get reportListToday;

  /// Resting state of the map node sheet
  ///
  /// In en, this message translates to:
  /// **'Tap a node for details'**
  String get meshtasticTapNode;

  /// Generic loading label for an async view
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// CWA class: moderate typhoon (past-track colour)
  ///
  /// In en, this message translates to:
  /// **'Moderate typhoon'**
  String get typhoonIntensityModerate;

  /// Himawari Ash RGB composite layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Ash'**
  String get mapLayerSatelliteAsh;

  /// No description provided for @rainInterval3h.
  ///
  /// In en, this message translates to:
  /// **'3 h'**
  String get rainInterval3h;

  /// Section title in map overlay lists: satellite-imagery overlays
  ///
  /// In en, this message translates to:
  /// **'Satellite'**
  String get mapLayerCategorySatellite;

  /// The DPIP channel exists on the radio
  ///
  /// In en, this message translates to:
  /// **'DPIP channel ready'**
  String get meshtasticChannelReady;

  /// Himawari Night Microphysics RGB composite layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Night Microphysics'**
  String get mapLayerSatelliteNightmicrophysics;

  /// CWA class: tropical depression (past-track colour)
  ///
  /// In en, this message translates to:
  /// **'Tropical depression'**
  String get typhoonIntensityTd;

  /// Label for the origin-time date-range filter
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get reportFilterDate;

  /// Snackbar shown when the store can't be reached to restore
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the store. Please try again later.'**
  String get sponsorRestoreUnavailable;

  /// Probability of precipitation percent on a forecast hour chip
  ///
  /// In en, this message translates to:
  /// **'{pop}%'**
  String homeForecastPop(String pop);

  /// Empty state on the saved-regions manage page
  ///
  /// In en, this message translates to:
  /// **'No saved regions yet'**
  String get regionEmpty;

  /// Permission row description: battery
  ///
  /// In en, this message translates to:
  /// **'Allow DPIP to keep running in the background so alerts aren\'t delayed or missed.'**
  String get onboardingPermBatteryDesc;

  /// Short Map-tab bottom-nav / default-layer picker label for disaster-prevention map
  ///
  /// In en, this message translates to:
  /// **'Disaster'**
  String get mapNavDisaster;

  /// Radar scan-range overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Outlines the area the four radars actually observe.'**
  String get radarScanRangeSubtitle;

  /// AED Sunday opening hours row label
  ///
  /// In en, this message translates to:
  /// **'Sunday hours'**
  String get aedHoursSunday;

  /// Row label for the report's origin date/time
  ///
  /// In en, this message translates to:
  /// **'Origin time'**
  String get reportDetailOriginTime;

  /// Shown in the station trend chart when there is no data to plot
  ///
  /// In en, this message translates to:
  /// **'No trend data'**
  String get trendNoData;

  /// Permission row: location
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get onboardingPermLocation;

  /// More-menu link to the ExpTech Discord community
  ///
  /// In en, this message translates to:
  /// **'Discord community'**
  String get moreDiscord;

  /// Short Map-tab bottom-nav / default-layer picker label for pressure
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get mapNavPressure;

  /// Himawari clean-infrared window channel (B13, 10.4 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Infrared (B13)'**
  String get mapLayerSatelliteB13;

  /// Secondary badge on the typhoon sheet hero: the CWA tropical-depression serial number, e.g. TD 14
  ///
  /// In en, this message translates to:
  /// **'TD {no}'**
  String typhoonTdNo(String no);

  /// Empty state when the releases API returns nothing
  ///
  /// In en, this message translates to:
  /// **'No release notes yet'**
  String get changelogEmpty;

  /// Explains that startTime covers from midnight on that calendar day
  ///
  /// In en, this message translates to:
  /// **'Start day: from 00:00 (Taipei)'**
  String get reportFilterDateStartNote;

  /// Header of the earthquake monitor when one or more alerts are active
  ///
  /// In en, this message translates to:
  /// **'Earthquake early warning'**
  String get eewTitle;

  /// Map layer switcher label for the ECMWF wind-forecast layer
  ///
  /// In en, this message translates to:
  /// **'ECMWF'**
  String get mapLayerWindForecastEcmwf;

  /// Header showing how many saved-region slots are used
  ///
  /// In en, this message translates to:
  /// **'{count}/{max} selected'**
  String regionSelectCount(int count, int max);

  /// Himawari SO₂ / cloud-phase brightness-temperature-difference layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari SO₂ / Cloud Phase'**
  String get mapLayerSatelliteBtdSo2;

  /// Connection state label
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get meshtasticStateError;

  /// Label for the weatherModeOvercast option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Overcast'**
  String get weatherModeOvercast;

  /// Row label for the report's hypocentral depth
  ///
  /// In en, this message translates to:
  /// **'Depth'**
  String get reportDetailDepth;

  /// Tooltip for the warning-areas overlay toggle
  ///
  /// In en, this message translates to:
  /// **'Highlight counties under a typhoon warning'**
  String get typhoonOverlayWarningTooltip;

  /// Button to open the date-range picker when none selected
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get reportFilterDatePick;

  /// Dismiss the skip dialog and return to grant permissions
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get onboardingSkipStay;

  /// Error headline when a data request (AsyncView) fails, with a retry button
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load data. Please try again.'**
  String get commonFetchFailed;

  /// Shelter detail row: whether outdoor shelter is provided
  ///
  /// In en, this message translates to:
  /// **'Outdoor shelter'**
  String get shelterOutdoorLabel;

  /// Connection state label
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get meshtasticStateConnected;

  /// Short Map-tab bottom-nav / default-layer picker label for radar
  ///
  /// In en, this message translates to:
  /// **'Radar'**
  String get mapNavRadar;

  /// Cloud-mask category: clear sky, transparent on the map
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get mapLayerSatelliteCloudClear;

  /// One-line summary of an EEW alert's magnitude and depth
  ///
  /// In en, this message translates to:
  /// **'M{magnitude} · depth {depth} km'**
  String eewSummary(String magnitude, String depth);

  /// Banner when location permission is denied
  ///
  /// In en, this message translates to:
  /// **'Location permission is off — local alerts can\'t target your area.'**
  String get locationBannerPermission;

  /// Tooltip for clearing the weather underlay
  ///
  /// In en, this message translates to:
  /// **'No radar or infrared underlay'**
  String get typhoonOverlayWeatherNoneTooltip;

  /// Hint under the county-border toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Drawn over the echo'**
  String get radarCountyOutlineHint;

  /// Hint under the county-border toggle in the wind-forecast overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Drawn over the wind field'**
  String get windForecastCountyOutlineHint;

  /// Section title for the home sheet 1-hour per-minute rainfall bar chart
  ///
  /// In en, this message translates to:
  /// **'Next hour precipitation'**
  String get homeRainTrendTitle;

  /// Phase: first quarter
  ///
  /// In en, this message translates to:
  /// **'First quarter'**
  String get moonPhaseFirstQuarter;

  /// Section title in map overlay lists: typhoon overlays
  ///
  /// In en, this message translates to:
  /// **'Typhoon'**
  String get mapLayerCategoryTyphoon;

  /// Section title for the 24h airtime chart
  ///
  /// In en, this message translates to:
  /// **'Airtime (24h)'**
  String get meshtasticUtilization;

  /// Restroom type: mixed/unisex restroom
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get restroomTypeMixed;

  /// Restroom cleanliness grade: good
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get restroomGradeGood;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Tsunami information'**
  String get notifyTsunami;

  /// Bottom-nav label and page title for the Data hub tab
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get navData;

  /// Himawari overshooting-cloud-top brightness-temperature-difference layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Overshooting Top'**
  String get mapLayerSatelliteBtdWvirw;

  /// How old the battery/airtime numbers are
  ///
  /// In en, this message translates to:
  /// **'Reading taken'**
  String get meshtasticReadingAge;

  /// Snackbar when tapping the emergency phone and the device has no phone handler
  ///
  /// In en, this message translates to:
  /// **'This device cannot make phone calls'**
  String get mapAppCallFailed;

  /// Chip / slider label meaning no filter applied
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get reportFilterAny;

  /// Label before township/county merge chips on ranking
  ///
  /// In en, this message translates to:
  /// **'Merge to'**
  String get weatherRankingMergeTo;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Intensity report'**
  String get notifyIntensity;

  /// Tooltip for the rainfall accumulation-interval menu
  ///
  /// In en, this message translates to:
  /// **'Accumulation window'**
  String get rainIntervalMenu;

  /// Eyebrow label on the detail header for a …000 (unnumbered) report
  ///
  /// In en, this message translates to:
  /// **'Local Felt Earthquake'**
  String get reportDetailLocalFelt;

  /// Section: device identity
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get meshtasticDevice;

  /// Permission grant button
  ///
  /// In en, this message translates to:
  /// **'Grant'**
  String get onboardingGrant;

  /// Weather animation forced to rain
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get weatherModeRain;

  /// Shelter detail row: whether evacuees needing care can be accommodated
  ///
  /// In en, this message translates to:
  /// **'Vulnerable-people friendly'**
  String get shelterVulnerableOkLabel;

  /// Empty-state hint in the map station-value sheet, shown before any station is selected
  ///
  /// In en, this message translates to:
  /// **'Tap a station to see its reading'**
  String get stationSheetEmpty;

  /// Typhoon UI: typhoonLegendProbability
  ///
  /// In en, this message translates to:
  /// **'Strike probability'**
  String get typhoonLegendProbability;

  /// Label for the magnitude range filter
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get reportFilterMagnitude;

  /// Label for the skyTimeMorning option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get skyTimeMorning;

  /// Title of the experimental-features settings page and its More-menu entry
  ///
  /// In en, this message translates to:
  /// **'Experimental features'**
  String get experimentalFeatures;

  /// Snackbar on the Developer page while the version row is being tapped toward the unlock: how many taps are left before the hidden options appear on the Experimental features page
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more tap to show the hidden options in Experimental features} other{{count} more taps to show the hidden options in Experimental features}}'**
  String experimentalUnlockTapsLeft(int count);

  /// Snackbar on the Developer page once the version-row taps have unlocked the hidden options on the Experimental features page
  ///
  /// In en, this message translates to:
  /// **'Hidden options are now shown in Experimental features'**
  String get experimentalUnlockDone;

  /// Snackbar on the Developer page when the version row is tapped after the hidden options on the Experimental features page are already unlocked
  ///
  /// In en, this message translates to:
  /// **'Hidden options are already shown in Experimental features'**
  String get experimentalUnlockAlready;

  /// Onboarding terms of service body
  ///
  /// In en, this message translates to:
  /// **'Please read the following notices before using DPIP:\n\n• All information should defer to the content published by the Central Weather Administration (CWA).\n\n• Depending on network, server, app, and upstream data-source conditions, information may not be received; we make every effort to avoid this but cannot guarantee it never happens.\n\n• Strong shaking may reach your location before the notification does.\n\n• Earthquake early warnings are fast-computed results that may carry significant error — understand this and use them with caution.\n\n• Any behavior not sanctioned by the authorities may carry legal risk; please follow all applicable regulations.\n\nIn addition, to provide localized alerts, this service collects and uploads your approximate location and push identifier — in the foreground and background — solely to decide which alerts to send you.\n\nBy tapping \"Agree and continue\" you confirm that you have read, understood, and agree to the above.'**
  String get onboardingTermsBody;

  /// Title of the earthquake report filter sheet
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get reportFilterTitle;

  /// Permission row: critical alerts (iOS)
  ///
  /// In en, this message translates to:
  /// **'Critical alerts'**
  String get onboardingPermCritical;

  /// Android permission-check row for urgent notification channels
  ///
  /// In en, this message translates to:
  /// **'Major alerts in Do Not Disturb'**
  String get onboardingPermUrgentAndroid;

  /// Limitations of Android urgent notification channel settings
  ///
  /// In en, this message translates to:
  /// **'Choose which major-alert channels Android may allow during Do Not Disturb. Silent mode, volume, and the active Mode still apply.'**
  String get onboardingPermUrgentAndroidDesc;

  /// Instruction before opening one Android notification channel
  ///
  /// In en, this message translates to:
  /// **'In the channel settings, choose whether this notification may interrupt Do Not Disturb, then return to DPIP.'**
  String get permissionGuideUrgentAndroid;

  /// Android notification channel currently bypasses Do Not Disturb
  ///
  /// In en, this message translates to:
  /// **'Allowed during Do Not Disturb'**
  String get urgentNotificationBypassesDnd;

  /// Android notification channel currently follows Do Not Disturb
  ///
  /// In en, this message translates to:
  /// **'Follows Do Not Disturb'**
  String get urgentNotificationFollowsDnd;

  /// Running total label above the cumulative station rain trend chart
  ///
  /// In en, this message translates to:
  /// **'Cumulative {total} mm'**
  String trendCumulativeTotal(String total);

  /// This language's own name, shown in the in-app language picker. Each locale's ARB names itself; the picker is built from these, never a hardcoded list.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// Empty state when active filters yield no report rows
  ///
  /// In en, this message translates to:
  /// **'No earthquake reports match these filters'**
  String get reportListEmptyFiltered;

  /// Toggle hiding internet-bridged nodes
  ///
  /// In en, this message translates to:
  /// **'Hide MQTT nodes'**
  String get meshtasticExcludeMqtt;

  /// Short Map-tab bottom-nav / default-layer picker label for typhoon
  ///
  /// In en, this message translates to:
  /// **'Typhoon'**
  String get mapNavTyphoon;

  /// Label for the weatherModeSand option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Dust'**
  String get weatherModeSand;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Earthquake report'**
  String get notifyReport;

  /// Snackbar confirming the coordinates were copied
  ///
  /// In en, this message translates to:
  /// **'Coordinates copied'**
  String get mapAppCoordinatesCopied;

  /// Label for the skyTimeNight option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get skyTimeNight;

  /// Badge on the recommended (subscription) support section
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get sponsorRecommended;

  /// Himawari longwave-infrared channel (B15, 12.4 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Longwave Infrared (B15)'**
  String get mapLayerSatelliteB15;

  /// Ranking tab/tile for sustained wind speed
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get weatherRankingWind;

  /// Banner over a realtime feed whose data has aged past the freshness threshold
  ///
  /// In en, this message translates to:
  /// **'Data may be out of date'**
  String get feedStale;

  /// Wind direction string and Beaufort force for the selected hour
  ///
  /// In en, this message translates to:
  /// **'{direction} · Force {level}'**
  String homeForecastWind(String direction, String level);

  /// Bottom-nav label and page title for the Home tab
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// LoRa region
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get meshtasticRegionLabel;

  /// Himawari cloud-top-temperature (Level-2 retrieval) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Cloud Top Temperature'**
  String get mapLayerSatelliteCloudtop;

  /// Moon phase timeline caption
  ///
  /// In en, this message translates to:
  /// **'Phase'**
  String get moonTimelineCaption;

  /// More-menu entry that opens the bundled open-source license list
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get openSourceLicenses;

  /// Sort reports by hypocentral depth
  ///
  /// In en, this message translates to:
  /// **'Depth'**
  String get reportFilterSortDepth;

  /// Model-run issue time shown on the map timeline under a forecast layer's caption, e.g. Data 8/11 14:00
  ///
  /// In en, this message translates to:
  /// **'Data {time}'**
  String mapTimelineDataTime(String time);

  /// Screen-reader label of the map timeline scrubber, which is announced as an adjustable slider
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get mapTimelineSemanticsLabel;

  /// Screen-reader value of the map timeline slider for one frame: its era word (Past/Now/Future), its time label and its date, e.g. Past 07:10, 2026/07/13
  ///
  /// In en, this message translates to:
  /// **'{era} {time}, {date}'**
  String mapTimelineSemanticsValue(String era, String time, String date);

  /// Radar scan-range overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Show scan range'**
  String get radarScanRange;

  /// How many hops a packet may take
  ///
  /// In en, this message translates to:
  /// **'Hop limit'**
  String get meshtasticHopLimit;

  /// Chip to rank by recorded daily maximum temperature
  ///
  /// In en, this message translates to:
  /// **'Daily high'**
  String get weatherRankingExtremeHigh;

  /// Footer link to the Privacy Policy
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get sponsorPrivacy;

  /// Section header over the per-location (GPS + saved townships) felt-intensity readout, shown above the area breakdown
  ///
  /// In en, this message translates to:
  /// **'Intensity at your locations'**
  String get reportDetailLocalIntensity;

  /// Himawari Natural Color RGB composite layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Natural Color'**
  String get mapLayerSatelliteNaturalcolor;

  /// Share of airtime this radio transmitted
  ///
  /// In en, this message translates to:
  /// **'Air time (TX)'**
  String get meshtasticAirtime;

  /// Shelter detail capacity row value
  ///
  /// In en, this message translates to:
  /// **'{n} people'**
  String shelterCapacityValue(int n);

  /// Lightning legend: cloud-to-cloud strike within N minutes
  ///
  /// In en, this message translates to:
  /// **'Cloud-to-cloud · {minutes} min'**
  String lightningLegendCc(int minutes);

  /// Message input hint
  ///
  /// In en, this message translates to:
  /// **'Message to broadcast'**
  String get meshtasticSendHint;

  /// RTS monitor latency: how far behind the latest frame is (calibrated now minus the frame timestamp), in whole milliseconds, e.g. "320"
  ///
  /// In en, this message translates to:
  /// **'Delay {value} ms'**
  String monitorDelay(String value);

  /// Negative value in the disaster-map detail sheet
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get dpmNo;

  /// Himawari upper-level water-vapour channel (B08, 6.2 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Upper Water Vapour (B08)'**
  String get mapLayerSatelliteB08;

  /// The link dropped and is being re-established
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get meshtasticReconnecting;

  /// Township-border overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Keeps township borders legible under the radar echo.'**
  String get radarTownOutlineSubtitle;

  /// Tooltip for Himawari IR underlay (mutex with radar)
  ///
  /// In en, this message translates to:
  /// **'Infrared closest to the typhoon bulletin time'**
  String get typhoonOverlayWeatherSatelliteTooltip;

  /// Hint under the radar scan-range toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Blank outside means unobserved'**
  String get radarScanRangeHint;

  /// Sheet picker: unnamed tropical depression (CWA tdNo)
  ///
  /// In en, this message translates to:
  /// **'Tropical depression TD {no}'**
  String typhoonPickerTd(String no);

  /// Himawari water-vapour layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Water Vapour'**
  String get mapLayerSatelliteWatervapor;

  /// Button to open the region picker to add a saved region
  ///
  /// In en, this message translates to:
  /// **'Add a region'**
  String get regionAddButton;

  /// No description provided for @regionSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search counties, cities and townships'**
  String get regionSearchHint;

  /// No description provided for @regionSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching counties, cities or townships'**
  String get regionSearchEmpty;

  /// No description provided for @regionSearchTownHint.
  ///
  /// In en, this message translates to:
  /// **'Search townships'**
  String get regionSearchTownHint;

  /// No description provided for @regionSearchTownEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching townships'**
  String get regionSearchTownEmpty;

  /// Section header above the township matches listed under the county/city matches when searching on the first page of the region picker
  ///
  /// In en, this message translates to:
  /// **'Townships'**
  String get regionSearchTownsHeader;

  /// Display-settings menu entry and page title (theme mode)
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get displaySettings;

  /// Restroom cleanliness grade: below standard
  ///
  /// In en, this message translates to:
  /// **'Below standard'**
  String get restroomGradePoor;

  /// Restroom venue category: tourist area / scenic spot
  ///
  /// In en, this message translates to:
  /// **'Tourist'**
  String get restroomCategoryTourist;

  /// Banner when the OS location toggle is off
  ///
  /// In en, this message translates to:
  /// **'Location services are off — local alerts can\'t target your area.'**
  String get locationBannerServiceOff;

  /// Tooltip of the colour-style chip beside the layer switcher
  ///
  /// In en, this message translates to:
  /// **'Colour style'**
  String get mapLayerStyleTooltip;

  /// Lightning legend: cloud-to-ground strike within N minutes
  ///
  /// In en, this message translates to:
  /// **'Cloud-to-ground · {minutes} min'**
  String lightningLegendCg(int minutes);

  /// Label for the skyTimeAuto option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get skyTimeAuto;

  /// Title of the in-app log viewer and its entry in the More menu
  ///
  /// In en, this message translates to:
  /// **'App logs'**
  String get appLogs;

  /// A realtime feed is establishing its first data
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get feedConnecting;

  /// App-wide banner shown when notification permission is disabled
  ///
  /// In en, this message translates to:
  /// **'Notifications are off — you won\'t receive disaster alerts.'**
  String get notifyBannerDisabled;

  /// Label for the humidity metric in the home weather header
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get weatherHumidity;

  /// No description provided for @typhoonValueMs.
  ///
  /// In en, this message translates to:
  /// **'{n} m/s'**
  String typhoonValueMs(String n);

  /// Relative humidity for the selected forecast hour
  ///
  /// In en, this message translates to:
  /// **'Humidity {value}%'**
  String homeForecastHumidity(String value);

  /// Why two clients on one radio is a problem
  ///
  /// In en, this message translates to:
  /// **'Disconnect it in the other Meshtastic app first. Two apps on one radio take each other\'s messages, so some will go missing.'**
  String get meshtasticBusyBody;

  /// Every secondary channel slot is taken
  ///
  /// In en, this message translates to:
  /// **'No free channel slot — free one on the radio'**
  String get meshtasticChannelNoSlot;

  /// Restroom venue category: transport facility
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get restroomCategoryTransport;

  /// Battery charge
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get meshtasticBattery;

  /// No description provided for @meshtasticDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get meshtasticDistance;

  /// No description provided for @meshtasticSnrTrend.
  ///
  /// In en, this message translates to:
  /// **'Signal trend (SNR)'**
  String get meshtasticSnrTrend;

  /// No description provided for @meshtasticBatteryTrend.
  ///
  /// In en, this message translates to:
  /// **'Battery trend'**
  String get meshtasticBatteryTrend;

  /// Tooltip for the typhoon overlay-toggle chip beside the layer switcher
  ///
  /// In en, this message translates to:
  /// **'Typhoon overlay options'**
  String get typhoonOverlayMenuTooltip;

  /// Himawari tropopause brightness-temperature-difference layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Tropopause'**
  String get mapLayerSatelliteBtdOzone;

  /// Radio is on another LoRa region than DPIP needs
  ///
  /// In en, this message translates to:
  /// **'Radio region is {region} — DPIP needs TW'**
  String meshtasticRegionMismatch(String region);

  /// Notify page section header
  ///
  /// In en, this message translates to:
  /// **'Earthquake'**
  String get notifySectionEarthquake;

  /// Map layer switcher label for the disaster-prevention map (DPM)
  ///
  /// In en, this message translates to:
  /// **'Disaster Map'**
  String get mapLayerDisasterMap;

  /// Weather animation forced to heavy fog
  ///
  /// In en, this message translates to:
  /// **'Fog'**
  String get weatherModeFog;

  /// Sheet picker: named typhoon (CWA name + TY tyNo)
  ///
  /// In en, this message translates to:
  /// **'{name} TY {no}'**
  String typhoonPickerNamed(String no, String name);

  /// Explains the JMA grayscale band rendering
  ///
  /// In en, this message translates to:
  /// **'JMA grayscale — colder is whiter'**
  String get mapLayerStyleGrayTooltip;

  /// More-menu link to the ExpTech announcements website
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get moreAnnouncements;

  /// No description provided for @moreTagline.
  ///
  /// In en, this message translates to:
  /// **'Disaster Prevention Information Platform'**
  String get moreTagline;

  /// No description provided for @moreVersionStable.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get moreVersionStable;

  /// No description provided for @moreVersionNotes.
  ///
  /// In en, this message translates to:
  /// **'This update'**
  String get moreVersionNotes;

  /// No description provided for @moreVersionNotesHighlightsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What changed in this release'**
  String get moreVersionNotesHighlightsSubtitle;

  /// No description provided for @releaseHighlightsTitle.
  ///
  /// In en, this message translates to:
  /// **'{train} key highlights'**
  String releaseHighlightsTitle(Object train);

  /// No description provided for @releaseHighlightsTabNormal.
  ///
  /// In en, this message translates to:
  /// **'For users'**
  String get releaseHighlightsTabNormal;

  /// No description provided for @releaseHighlightsTabAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Deep dive'**
  String get releaseHighlightsTabAdvanced;

  /// No description provided for @releaseHighlightsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get releaseHighlightsEmpty;

  /// Button that flips to the previous release-highlight card.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get releaseHighlightsPrev;

  /// Button that flips to the next release-highlight card.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get releaseHighlightsNext;

  /// Button shown on the last release-highlight card to close the deck.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get releaseHighlightsDone;

  /// No description provided for @releaseHighlightsSeeNotes.
  ///
  /// In en, this message translates to:
  /// **'Full release notes'**
  String get releaseHighlightsSeeNotes;

  /// No description provided for @moreVersionNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No changelog for this build'**
  String get moreVersionNotesEmpty;

  /// Shown when a report opened from a notification or a deep link no longer exists (HTTP 404), just before the user is returned to the report list.
  ///
  /// In en, this message translates to:
  /// **'That earthquake report is no longer available'**
  String get reportNotFound;

  /// No description provided for @moreVersionSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Snapshot'**
  String get moreVersionSnapshot;

  /// Satellite legend note: the SST retrieval has no value over land, drawn transparent
  ///
  /// In en, this message translates to:
  /// **'No data (land) = transparent'**
  String get mapLayerSatelliteTransparentNoData;

  /// Restroom venue category: public service office
  ///
  /// In en, this message translates to:
  /// **'Government'**
  String get restroomCategoryGovernment;

  /// Typhoon map legend: current storm centre
  ///
  /// In en, this message translates to:
  /// **'Current centre'**
  String get typhoonLegendCurrent;

  /// AED detail row label
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get aedAddress;

  /// Disaster-map overlay menu toggle for AED (defibrillator) points
  ///
  /// In en, this message translates to:
  /// **'AED'**
  String get mapLayerAed;

  /// Chip label for a pre-release
  ///
  /// In en, this message translates to:
  /// **'Beta'**
  String get changelogTypePrerelease;

  /// No description provided for @reportFilterIntensityInfoModernBody.
  ///
  /// In en, this message translates to:
  /// **'Levels 0–4, 5−, 5+, 6−, 6+, and 7. The filter slider uses this scale; older events still show legacy labels in the list.'**
  String get reportFilterIntensityInfoModernBody;

  /// No radar or satellite underlay
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get typhoonOverlayWeatherNone;

  /// Colour-style option: JMA grayscale, the default radar-image convention
  ///
  /// In en, this message translates to:
  /// **'Grayscale (JMA)'**
  String get mapLayerStyleGray;

  /// Weather animation follows real conditions
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get weatherModeAuto;

  /// An Auto option that also names what Auto resolves to right now, e.g. Auto (Clear).
  ///
  /// In en, this message translates to:
  /// **'{auto} ({mode})'**
  String autoResolved(String auto, String mode);

  /// Forecast point: radius of the 70% track probability circle
  ///
  /// In en, this message translates to:
  /// **'70% probability circle'**
  String get typhoonLabelProbCircle;

  /// Notify option label
  ///
  /// In en, this message translates to:
  /// **'Receive all'**
  String get notifyOptAll;

  /// Section header for the theme-mode chooser on the Display settings page
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get displayTheme;

  /// Himawari shortwave-infrared channel (B07, 3.9 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Shortwave Infrared (B07)'**
  String get mapLayerSatelliteB07;

  /// Bulletin table row label
  ///
  /// In en, this message translates to:
  /// **'Past movement direction'**
  String get typhoonLabelDirection;

  /// More-menu entry that opens the region picker
  ///
  /// In en, this message translates to:
  /// **'Saved regions'**
  String get regionManageTitle;

  /// Note about how notifications and saved regions work
  ///
  /// In en, this message translates to:
  /// **'Notifications are sent based on your GPS or manually set location. Saved regions are only for viewing information and do not affect notifications. Keep your manual location matched to your actual location to avoid missing local notifications.'**
  String get regionSaveNote;

  /// Typhoon map legend: uncertainty cone
  ///
  /// In en, this message translates to:
  /// **'Forecast cone'**
  String get typhoonLegendCone;

  /// More-menu link to the CWA earthquake early warning publication log website
  ///
  /// In en, this message translates to:
  /// **'CWA earthquake early warning'**
  String get moreCwaEew;

  /// Onboarding permissions page title
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get onboardingPermsTitle;

  /// Colour-style option: JMA cloud-top enhancement, tinted below −40 °C
  ///
  /// In en, this message translates to:
  /// **'Cloud-top enhancement (JMA)'**
  String get mapLayerStyleJma;

  /// No description provided for @rainInterval10m.
  ///
  /// In en, this message translates to:
  /// **'10 min'**
  String get rainInterval10m;

  /// Connect despite the other app
  ///
  /// In en, this message translates to:
  /// **'Connect anyway'**
  String get meshtasticConnectAnyway;

  /// Number of reports in a day section
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String reportListDayCount(int count);

  /// Himawari near-infrared channel (B06, 2.3 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Near-Infrared (B06)'**
  String get mapLayerSatelliteB06;

  /// Satellite legend note: on the reflectance bands a dark or night pixel is transparent so the basemap shows
  ///
  /// In en, this message translates to:
  /// **'Low reflectance / night = transparent, the basemap shows'**
  String get mapLayerSatelliteTransparentReflectance;

  /// Compact chart X-axis hour tick (e.g. 20h / 20時)
  ///
  /// In en, this message translates to:
  /// **'{hour}h'**
  String chartHourLabel(int hour);

  /// Disaster-map overlay menu toggle for evacuation shelters
  ///
  /// In en, this message translates to:
  /// **'Shelters'**
  String get mapLayerShelter;

  /// Tooltip for the strike-probability toggle; notes mutual exclusion with the cone
  ///
  /// In en, this message translates to:
  /// **'Show strike probability (hides the forecast cone)'**
  String get typhoonOverlayProbabilityTooltip;

  /// Himawari normalised-difference water-index layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari NDWI'**
  String get mapLayerSatelliteNdwi;

  /// Tooltip for the shelter toggle in the disaster-map overlay menu
  ///
  /// In en, this message translates to:
  /// **'Show evacuation shelters'**
  String get disasterMapOverlayShelterTooltip;

  /// Short Map-tab bottom-nav / default-layer picker label for humidity
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get mapNavHumidity;

  /// Tooltip on the area-intensity sort toggle when tapping it switches to grouping by intensity level
  ///
  /// In en, this message translates to:
  /// **'Sort by intensity'**
  String get reportDetailSortByIntensity;

  /// Label on the home rain trend chart for minutes beyond the forecast window, and the empty-card hint
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get homeRainTrendNoData;

  /// Section title in map overlay lists: radar and precipitation-forecast overlays
  ///
  /// In en, this message translates to:
  /// **'Radar'**
  String get mapLayerCategoryRadar;

  /// The radio's short name
  ///
  /// In en, this message translates to:
  /// **'Short name'**
  String get meshtasticShortName;

  /// Himawari Airmass RGB composite layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Airmass'**
  String get mapLayerSatelliteAirmass;

  /// Section header on the Data hub for weather observation rankings
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get dataSectionWeather;

  /// AED weekday opening hours row label
  ///
  /// In en, this message translates to:
  /// **'Weekday hours'**
  String get aedHoursWeekday;

  /// Section title for currently active disaster notices on the collapsed home sheet
  ///
  /// In en, this message translates to:
  /// **'Active events'**
  String get homeActiveEventsTitle;

  /// More-menu link title for the FAQ / help page
  ///
  /// In en, this message translates to:
  /// **'FAQ'**
  String get faq;

  /// The serial (report number) of an EEW alert
  ///
  /// In en, this message translates to:
  /// **'Report {serial}'**
  String eewSerial(int serial);

  /// Section title for report list sort field + order
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get reportFilterSort;

  /// Confirmation before rebooting the radio
  ///
  /// In en, this message translates to:
  /// **'Switch this radio to the TW region? It restarts and disconnects for a moment, and every other channel on it moves too.'**
  String get meshtasticRegionConfirm;

  /// Subtitle under the Earthquake tile on the Data hub
  ///
  /// In en, this message translates to:
  /// **'Earthquake reports'**
  String get dataEarthquakeSubtitle;

  /// No description provided for @typhoonNoActive.
  ///
  /// In en, this message translates to:
  /// **'No active typhoon'**
  String get typhoonNoActive;

  /// Himawari SO₂ absorption channel (B11, 8.6 µm) layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari SO₂ / Cloud Phase (B11)'**
  String get mapLayerSatelliteB11;

  /// Bottom-nav label and page title for the Events tab
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get navEvents;

  /// Onboarding terms page title
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get onboardingTermsTitle;

  /// No description provided for @mapOsmOverlay.
  ///
  /// In en, this message translates to:
  /// **'Detailed map'**
  String get mapOsmOverlay;

  /// No description provided for @mapOsmOverlayHint.
  ///
  /// In en, this message translates to:
  /// **'Show more complete roads, buildings, and place labels'**
  String get mapOsmOverlayHint;

  /// No description provided for @mapOsmDetails.
  ///
  /// In en, this message translates to:
  /// **'Detailed map layers'**
  String get mapOsmDetails;

  /// Heading above the subtle source-attribution list at the bottom of About
  ///
  /// In en, this message translates to:
  /// **'Data sources'**
  String get moreDataSources;

  /// No description provided for @dataSourceTremNet.
  ///
  /// In en, this message translates to:
  /// **'探索智慧科技有限公司 — TREM-Net'**
  String get dataSourceTremNet;

  /// No description provided for @dataSourceCwa.
  ///
  /// In en, this message translates to:
  /// **'交通部中央氣象署 (CWA)'**
  String get dataSourceCwa;

  /// No description provided for @dataSourceJma.
  ///
  /// In en, this message translates to:
  /// **'気象庁 (JMA)'**
  String get dataSourceJma;

  /// No description provided for @dataSourceNcdr.
  ///
  /// In en, this message translates to:
  /// **'國家災害防救科技中心 (NCDR)'**
  String get dataSourceNcdr;

  /// No description provided for @dataSourceEcmwf.
  ///
  /// In en, this message translates to:
  /// **'European Centre for Medium-Range Weather Forecasts (ECMWF)'**
  String get dataSourceEcmwf;

  /// No description provided for @dataSourceNoaaGfs.
  ///
  /// In en, this message translates to:
  /// **'National Oceanic and Atmospheric Administration / National Centers for Environmental Prediction — Global Forecast System (NOAA/NCEP GFS)'**
  String get dataSourceNoaaGfs;

  /// No description provided for @dataSourceGovernmentOpenData.
  ///
  /// In en, this message translates to:
  /// **'政府資料開放平臺'**
  String get dataSourceGovernmentOpenData;

  /// No description provided for @dataSourceOpenStreetMap.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get dataSourceOpenStreetMap;

  /// No description provided for @dataSourceNasaMoon.
  ///
  /// In en, this message translates to:
  /// **'National Aeronautics and Space Administration / Goddard Space Flight Center Scientific Visualization Studio — CGI Moon Kit (NASA/GSFC SVS)'**
  String get dataSourceNasaMoon;

  /// How many of the OSM layers are enabled
  ///
  /// In en, this message translates to:
  /// **'{enabled} of {total} layers enabled'**
  String mapOsmDetailsHint(int enabled, int total);

  /// No description provided for @mapOsmSurface.
  ///
  /// In en, this message translates to:
  /// **'Surface'**
  String get mapOsmSurface;

  /// No description provided for @mapOsmParks.
  ///
  /// In en, this message translates to:
  /// **'Parks'**
  String get mapOsmParks;

  /// No description provided for @mapOsmLandUse.
  ///
  /// In en, this message translates to:
  /// **'Land use'**
  String get mapOsmLandUse;

  /// No description provided for @mapOsmAirportAreas.
  ///
  /// In en, this message translates to:
  /// **'Airport areas'**
  String get mapOsmAirportAreas;

  /// No description provided for @mapOsmWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get mapOsmWater;

  /// No description provided for @mapOsmRivers.
  ///
  /// In en, this message translates to:
  /// **'Rivers'**
  String get mapOsmRivers;

  /// No description provided for @mapOsmBoundaries.
  ///
  /// In en, this message translates to:
  /// **'Boundaries'**
  String get mapOsmBoundaries;

  /// No description provided for @mapOsmBuildings.
  ///
  /// In en, this message translates to:
  /// **'Buildings'**
  String get mapOsmBuildings;

  /// No description provided for @mapOsmRoads.
  ///
  /// In en, this message translates to:
  /// **'Roads'**
  String get mapOsmRoads;

  /// No description provided for @mapOsmRoadNames.
  ///
  /// In en, this message translates to:
  /// **'Road names'**
  String get mapOsmRoadNames;

  /// No description provided for @mapOsmWaterNames.
  ///
  /// In en, this message translates to:
  /// **'Water names'**
  String get mapOsmWaterNames;

  /// No description provided for @mapOsmPeaks.
  ///
  /// In en, this message translates to:
  /// **'Peaks'**
  String get mapOsmPeaks;

  /// No description provided for @mapOsmAirportNames.
  ///
  /// In en, this message translates to:
  /// **'Airport names'**
  String get mapOsmAirportNames;

  /// No description provided for @mapOsmPlaceNames.
  ///
  /// In en, this message translates to:
  /// **'Place names'**
  String get mapOsmPlaceNames;

  /// No description provided for @mapOsmPoi.
  ///
  /// In en, this message translates to:
  /// **'Points of interest'**
  String get mapOsmPoi;

  /// No description provided for @mapOsmHouseNumbers.
  ///
  /// In en, this message translates to:
  /// **'House numbers'**
  String get mapOsmHouseNumbers;

  /// No description provided for @mapOsmRestoreAll.
  ///
  /// In en, this message translates to:
  /// **'Restore all'**
  String get mapOsmRestoreAll;

  /// No description provided for @mapOsmSectionNatural.
  ///
  /// In en, this message translates to:
  /// **'Natural features'**
  String get mapOsmSectionNatural;

  /// No description provided for @mapOsmSectionRoadsAndBuildings.
  ///
  /// In en, this message translates to:
  /// **'Roads & buildings'**
  String get mapOsmSectionRoadsAndBuildings;

  /// No description provided for @mapOsmSectionLabelsAndPlaces.
  ///
  /// In en, this message translates to:
  /// **'Labels & places'**
  String get mapOsmSectionLabelsAndPlaces;

  /// Map setting: show township-name labels when the map is zoomed in
  ///
  /// In en, this message translates to:
  /// **'Township names'**
  String get mapTownLabels;

  /// Tooltip for the button that opens the map settings panel
  ///
  /// In en, this message translates to:
  /// **'Map settings panel'**
  String get mapSettingsPanel;

  /// Snackbar shown when saving a notification channel fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the setting. Please try again.'**
  String get notifySetFailed;

  /// Disconnect from the radio
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get meshtasticDisconnect;

  /// Packets the radio could not decrypt
  ///
  /// In en, this message translates to:
  /// **'Not decrypted'**
  String get meshtasticUndecoded;

  /// Notify channel title
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get notifyAnnouncement;

  /// Onboarding intro page title
  ///
  /// In en, this message translates to:
  /// **'Welcome to DPIP'**
  String get onboardingIntroTitle;

  /// Shown when the current-location area is selected but no township could be resolved — location services off, permission denied, or the device is outside Taiwan
  ///
  /// In en, this message translates to:
  /// **'Your current location is outside the service area'**
  String get regionCurrentUnavailable;

  /// Language picker option: follow the system language
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// Label for the skyTimeSunset option in the experimental backdrop settings.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get skyTimeSunset;

  /// Himawari Dust RGB composite layer name
  ///
  /// In en, this message translates to:
  /// **'Himawari Dust'**
  String get mapLayerSatelliteDust;

  /// External map app choice: Apple Maps
  ///
  /// In en, this message translates to:
  /// **'Apple Maps'**
  String get mapAppAppleMaps;

  /// Edit action on a saved-region bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get regionEdit;

  /// Setting that forces the home weather backdrop to a fixed state
  ///
  /// In en, this message translates to:
  /// **'Weather animation'**
  String get weatherDynamicState;

  /// Returns the moon page to the present moment
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get moonNow;

  /// Section header: how the Moon looks at the chosen moment
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get moonSectionAppearance;

  /// Section header: moonrise and moonset for the user's township
  ///
  /// In en, this message translates to:
  /// **'Rise and set'**
  String get moonSectionRiseSet;

  /// Section header: the next full and new moons
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get moonSectionUpcoming;

  /// Section header: the month-at-a-glance phase calendar
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get moonSectionCalendar;

  /// Earth-Moon centre-to-centre distance
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get moonDistance;

  /// Unit suffix for the lunar distance
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get moonKilometres;

  /// The Moon's apparent angular diameter
  ///
  /// In en, this message translates to:
  /// **'Apparent size'**
  String get moonApparentSize;

  /// Time the Moon rises
  ///
  /// In en, this message translates to:
  /// **'Moonrise'**
  String get moonRise;

  /// Time the Moon sets
  ///
  /// In en, this message translates to:
  /// **'Moonset'**
  String get moonSet;

  /// Date and time of the next new moon
  ///
  /// In en, this message translates to:
  /// **'Next new moon'**
  String get moonNextNewMoon;

  /// Shown when the Moon neither rises nor sets and stays above the horizon
  ///
  /// In en, this message translates to:
  /// **'Up all day'**
  String get moonAlwaysUp;

  /// Shown when a calendar day has no moonrise or no moonset
  ///
  /// In en, this message translates to:
  /// **'None today'**
  String get moonNoEvent;

  /// Sun page title
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sunTitle;

  /// Section header: sunrise, noon, sunset, day length
  ///
  /// In en, this message translates to:
  /// **'Daylight'**
  String get sunSectionDaylight;

  /// Section header: the three twilight bands
  ///
  /// In en, this message translates to:
  /// **'Twilight'**
  String get sunSectionTwilight;

  /// Section header: golden and blue hour
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get sunSectionLight;

  /// Section header: equation of time and the next solar term
  ///
  /// In en, this message translates to:
  /// **'Sundial'**
  String get sunSectionSundial;

  /// Section header: the year's twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Solar terms'**
  String get sunSectionTerms;

  /// Time the Sun rises
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get sunRise;

  /// Time the Sun sets
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get sunSet;

  /// Solar noon, the Sun's upper transit
  ///
  /// In en, this message translates to:
  /// **'Solar noon'**
  String get sunNoon;

  /// How long the Sun is above the horizon, as hours:minutes
  ///
  /// In en, this message translates to:
  /// **'Day length'**
  String get sunDayLength;

  /// Civil twilight, the Sun 6 degrees below the horizon
  ///
  /// In en, this message translates to:
  /// **'Civil'**
  String get sunTwilightCivil;

  /// Nautical twilight, 12 degrees below
  ///
  /// In en, this message translates to:
  /// **'Nautical'**
  String get sunTwilightNautical;

  /// Astronomical twilight, 18 degrees below
  ///
  /// In en, this message translates to:
  /// **'Astronomical'**
  String get sunTwilightAstronomical;

  /// Morning golden hour span
  ///
  /// In en, this message translates to:
  /// **'Morning golden hour'**
  String get sunGoldenHourMorning;

  /// Evening golden hour span
  ///
  /// In en, this message translates to:
  /// **'Evening golden hour'**
  String get sunGoldenHourEvening;

  /// Blue hour span after sunset
  ///
  /// In en, this message translates to:
  /// **'Blue hour'**
  String get sunBlueHour;

  /// Apparent solar time minus mean solar time
  ///
  /// In en, this message translates to:
  /// **'Equation of time'**
  String get sunEquationOfTime;

  /// Unit suffix for the equation of time
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get sunMinutes;

  /// The next of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Next term'**
  String get solarTermNext;

  /// Planets page title
  ///
  /// In en, this message translates to:
  /// **'Planets'**
  String get planetsTitle;

  /// Section header: the planets right now
  ///
  /// In en, this message translates to:
  /// **'Right now'**
  String get planetsSectionTonight;

  /// Badge: the planet is above the horizon
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get planetUp;

  /// Badge: the planet is below the horizon
  ///
  /// In en, this message translates to:
  /// **'Below'**
  String get planetDown;

  /// Badge: too close to the Sun to be seen
  ///
  /// In en, this message translates to:
  /// **'In glare'**
  String get planetInGlare;

  /// Apparent visual magnitude
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get planetMagnitude;

  /// Angular distance from the Sun
  ///
  /// In en, this message translates to:
  /// **'Elongation'**
  String get planetElongation;

  /// Label for whether the planet is an evening or morning object
  ///
  /// In en, this message translates to:
  /// **'Sky'**
  String get planetSky;

  /// Sets after the Sun, so visible in the evening
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get planetEvening;

  /// Rises before the Sun, so visible before dawn
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get planetMorning;

  /// Distance from the Earth
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get planetDistance;

  /// Unit suffix: astronomical units
  ///
  /// In en, this message translates to:
  /// **'au'**
  String get planetAu;

  /// Height above the horizon right now
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get planetAltitude;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Mercury'**
  String get planetMercury;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Venus'**
  String get planetVenus;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Mars'**
  String get planetMars;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Jupiter'**
  String get planetJupiter;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Saturn'**
  String get planetSaturn;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Uranus'**
  String get planetUranus;

  /// Planet name
  ///
  /// In en, this message translates to:
  /// **'Neptune'**
  String get planetNeptune;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Vernal Equinox'**
  String get solarTermVernalEquinox;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Pure Brightness'**
  String get solarTermPureBrightness;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Grain Rain'**
  String get solarTermGrainRain;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Start of Summer'**
  String get solarTermStartOfSummer;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Grain Full'**
  String get solarTermGrainFull;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Grain in Ear'**
  String get solarTermGrainInEar;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Summer Solstice'**
  String get solarTermSummerSolstice;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Minor Heat'**
  String get solarTermMinorHeat;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Major Heat'**
  String get solarTermMajorHeat;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Start of Autumn'**
  String get solarTermStartOfAutumn;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'End of Heat'**
  String get solarTermEndOfHeat;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'White Dew'**
  String get solarTermWhiteDew;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Autumnal Equinox'**
  String get solarTermAutumnalEquinox;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Cold Dew'**
  String get solarTermColdDew;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Frost Descent'**
  String get solarTermFrostDescent;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Start of Winter'**
  String get solarTermStartOfWinter;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Minor Snow'**
  String get solarTermMinorSnow;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Major Snow'**
  String get solarTermMajorSnow;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Winter Solstice'**
  String get solarTermWinterSolstice;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Minor Cold'**
  String get solarTermMinorCold;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Major Cold'**
  String get solarTermMajorCold;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Start of Spring'**
  String get solarTermStartOfSpring;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Rain Water'**
  String get solarTermRainWater;

  /// One of the twenty-four solar terms
  ///
  /// In en, this message translates to:
  /// **'Awakening of Insects'**
  String get solarTermAwakeningOfInsects;

  /// Tonight page title
  ///
  /// In en, this message translates to:
  /// **'Tonight'**
  String get tonightTitle;

  /// Section header: the observing window
  ///
  /// In en, this message translates to:
  /// **'Observing window'**
  String get tonightSectionDark;

  /// Dusk to dawn with the Sun 18 degrees down
  ///
  /// In en, this message translates to:
  /// **'Astronomical night'**
  String get tonightAstronomicalNight;

  /// Shown when the Sun never gets 18 degrees below the horizon
  ///
  /// In en, this message translates to:
  /// **'Never fully dark'**
  String get tonightNeverDark;

  /// The longest stretch with no Sun and no Moon
  ///
  /// In en, this message translates to:
  /// **'Dark window'**
  String get tonightDarkWindow;

  /// Shown when the Moon is up for the whole night
  ///
  /// In en, this message translates to:
  /// **'Moon up all night'**
  String get tonightMoonAllNight;

  /// Total dark time, hours:minutes
  ///
  /// In en, this message translates to:
  /// **'Total dark'**
  String get tonightDarkTotal;

  /// The Moon's illuminated fraction tonight
  ///
  /// In en, this message translates to:
  /// **'Moonlight'**
  String get tonightMoonlight;

  /// Section header: meteor showers running now
  ///
  /// In en, this message translates to:
  /// **'Meteor showers'**
  String get tonightSectionShowers;

  /// The shower's radiant never rises here
  ///
  /// In en, this message translates to:
  /// **'Radiant never rises'**
  String get tonightRadiantDown;

  /// Unit: meteors per hour
  ///
  /// In en, this message translates to:
  /// **'/h'**
  String get tonightPerHour;

  /// Section header: visible satellite passes
  ///
  /// In en, this message translates to:
  /// **'Satellite passes'**
  String get tonightSectionSatellites;

  /// Section header: deep-sky objects high enough to observe
  ///
  /// In en, this message translates to:
  /// **'Targets up now'**
  String get tonightSectionTargets;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Quadrantids'**
  String get showerQuadrantids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Lyrids'**
  String get showerLyrids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Eta Aquariids'**
  String get showerEtaAquariids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Delta Aquariids'**
  String get showerDeltaAquariids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Perseids'**
  String get showerPerseids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Orionids'**
  String get showerOrionids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Southern Taurids'**
  String get showerSouthernTaurids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Leonids'**
  String get showerLeonids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Geminids'**
  String get showerGeminids;

  /// Meteor shower name
  ///
  /// In en, this message translates to:
  /// **'Ursids'**
  String get showerUrsids;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Open cluster'**
  String get deepSkyOpenCluster;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Globular cluster'**
  String get deepSkyGlobularCluster;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Spiral galaxy'**
  String get deepSkySpiralGalaxy;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Elliptical galaxy'**
  String get deepSkyEllipticalGalaxy;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Irregular galaxy'**
  String get deepSkyIrregularGalaxy;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Planetary nebula'**
  String get deepSkyPlanetaryNebula;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Supernova remnant'**
  String get deepSkySupernovaRemnant;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Emission nebula'**
  String get deepSkyEmissionNebula;

  /// Deep-sky object type
  ///
  /// In en, this message translates to:
  /// **'Reflection nebula'**
  String get deepSkyReflectionNebula;

  /// Deep-sky object type: a star pattern, not a single object
  ///
  /// In en, this message translates to:
  /// **'Asterism'**
  String get deepSkyAsterism;

  /// Almanac page title
  ///
  /// In en, this message translates to:
  /// **'Almanac'**
  String get almanacTitle;

  /// Section header: today's date in both calendars
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get almanacSectionToday;

  /// The Gregorian date
  ///
  /// In en, this message translates to:
  /// **'Gregorian'**
  String get almanacGregorian;

  /// The lunisolar date
  ///
  /// In en, this message translates to:
  /// **'Lunisolar'**
  String get almanacLunar;

  /// The sexagenary year and its zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get almanacYear;

  /// Whether this lunar month has 29 or 30 days
  ///
  /// In en, this message translates to:
  /// **'Month length'**
  String get almanacMonthLength;

  /// A 30-day lunar month
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get almanacLongMonth;

  /// A 29-day lunar month
  ///
  /// In en, this message translates to:
  /// **'29 days'**
  String get almanacShortMonth;

  /// Prefix marking an intercalary lunar month
  ///
  /// In en, this message translates to:
  /// **'Leap '**
  String get almanacLeapPrefix;

  /// Section header: upcoming lunar eclipses
  ///
  /// In en, this message translates to:
  /// **'Lunar eclipses'**
  String get almanacSectionLunarEclipses;

  /// Section header: solar eclipses visible from here
  ///
  /// In en, this message translates to:
  /// **'Solar eclipses'**
  String get almanacSectionSolarEclipses;

  /// No solar eclipse is visible from here in the search window
  ///
  /// In en, this message translates to:
  /// **'None in range'**
  String get almanacNoSolarEclipse;

  /// Eclipse type
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get eclipseTotal;

  /// Eclipse type
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get eclipsePartial;

  /// Eclipse type: a ring of Sun remains
  ///
  /// In en, this message translates to:
  /// **'Annular'**
  String get eclipseAnnular;

  /// Eclipse type: the Moon only enters the outer shadow
  ///
  /// In en, this message translates to:
  /// **'Penumbral'**
  String get eclipsePenumbral;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Rat'**
  String get zodiacRat;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Ox'**
  String get zodiacOx;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Tiger'**
  String get zodiacTiger;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Rabbit'**
  String get zodiacRabbit;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Dragon'**
  String get zodiacDragon;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Snake'**
  String get zodiacSnake;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Horse'**
  String get zodiacHorse;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Goat'**
  String get zodiacGoat;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Monkey'**
  String get zodiacMonkey;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Rooster'**
  String get zodiacRooster;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Dog'**
  String get zodiacDog;

  /// Chinese zodiac animal
  ///
  /// In en, this message translates to:
  /// **'Pig'**
  String get zodiacPig;

  /// Tide page title
  ///
  /// In en, this message translates to:
  /// **'Tide'**
  String get tideTitle;

  /// Says plainly that this is the astronomical forcing, not a harbour tide table
  ///
  /// In en, this message translates to:
  /// **'Astronomical forcing only — not a harbour tide table. For water levels use the CWA\'s published tables.'**
  String get tideDisclaimer;

  /// Section header: the tide-raising force right now
  ///
  /// In en, this message translates to:
  /// **'Right now'**
  String get tideSectionNow;

  /// Where in the spring-neap cycle the tide sits
  ///
  /// In en, this message translates to:
  /// **'Cycle'**
  String get tidePhase;

  /// Spring tide: Sun and Moon aligned
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get tideSpring;

  /// Neap tide: Sun and Moon at right angles
  ///
  /// In en, this message translates to:
  /// **'Neap'**
  String get tideNeap;

  /// Between spring and neap
  ///
  /// In en, this message translates to:
  /// **'Middling'**
  String get tideMiddling;

  /// How much stronger the Moon's pull is than at mean distance
  ///
  /// In en, this message translates to:
  /// **'Lunar pull'**
  String get tideLunarDistanceFactor;

  /// The equilibrium tide height
  ///
  /// In en, this message translates to:
  /// **'Equilibrium tide'**
  String get tideEquilibrium;

  /// Unit: metres
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get tideMetres;

  /// The next spring tide at lunar perigee - the highest water
  ///
  /// In en, this message translates to:
  /// **'Next perigean spring'**
  String get tidePerigeanSpring;

  /// Section header: when the forcing peaks and troughs
  ///
  /// In en, this message translates to:
  /// **'Turning points'**
  String get tideSectionTurningPoints;

  /// A high point of the tidal forcing
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get tideHigh;

  /// A low point of the tidal forcing
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get tideLow;

  /// Sky chart page title
  ///
  /// In en, this message translates to:
  /// **'Sky chart'**
  String get skyChartTitle;

  /// Compass point on the sky chart
  ///
  /// In en, this message translates to:
  /// **'N'**
  String get skyChartNorth;

  /// Compass point on the sky chart
  ///
  /// In en, this message translates to:
  /// **'E'**
  String get skyChartEast;

  /// Compass point on the sky chart
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get skyChartSouth;

  /// Compass point on the sky chart
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get skyChartWest;

  /// How old the bundled satellite element set is, in days
  ///
  /// In en, this message translates to:
  /// **'elements {days} d old'**
  String tonightElementAge(int days);

  /// A lunisolar date: an optional leap marker, the month and the day
  ///
  /// In en, this message translates to:
  /// **'{leap}month {month}, day {day}'**
  String almanacLunarDate(String leap, int month, int day);

  /// Shown when no meteor shower is running today
  ///
  /// In en, this message translates to:
  /// **'No shower running'**
  String get tonightNoShowers;

  /// Shown when no satellite pass is visible in the next two days
  ///
  /// In en, this message translates to:
  /// **'No visible pass in 48 h'**
  String get tonightNoPasses;

  /// Shown when the bundled element set could not be read
  ///
  /// In en, this message translates to:
  /// **'Orbit data unavailable'**
  String get tonightSatellitesUnavailable;

  /// Shown when nothing in the catalogue is high enough tonight
  ///
  /// In en, this message translates to:
  /// **'Nothing high enough'**
  String get tonightNoTargets;

  /// Shown when the bundled star catalogue could not be read
  ///
  /// In en, this message translates to:
  /// **'Star catalogue unavailable'**
  String get skyChartUnavailable;

  /// Dialog title: the permission must be granted in system settings
  ///
  /// In en, this message translates to:
  /// **'Grant it in Settings'**
  String get permissionSettingsTitle;

  /// Reassures the user they can come back and that the app re-checks on return
  ///
  /// In en, this message translates to:
  /// **'The app checks again when you come back.'**
  String get permissionSettingsHint;

  /// Button that opens the system settings page
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get permissionOpenSettings;

  /// Explains that the system will not ask again for this permission
  ///
  /// In en, this message translates to:
  /// **'“{what}” was declined, and the system will not ask again. Turn it on in Settings.'**
  String permissionSettingsMessage(String what);

  /// No description provided for @permissionGuideNotification.
  ///
  /// In en, this message translates to:
  /// **'Open System Settings to allow notifications.'**
  String get permissionGuideNotification;

  /// No description provided for @permissionGuideForegroundLocation.
  ///
  /// In en, this message translates to:
  /// **'Open System Settings to allow precise location.'**
  String get permissionGuideForegroundLocation;

  /// Instruction for background location
  ///
  /// In en, this message translates to:
  /// **'In “{option}”, choose “Allow all the time”.'**
  String permissionGuideBackgroundLocation(Object option);

  /// No description provided for @permissionGuideBackgroundExecution.
  ///
  /// In en, this message translates to:
  /// **'Allow background execution in System Settings so notifications are not paused.'**
  String get permissionGuideBackgroundExecution;

  /// No description provided for @permissionGuideUnusedPause.
  ///
  /// In en, this message translates to:
  /// **'If the app is marked “unused”, choose “Allow” in System Settings.'**
  String get permissionGuideUnusedPause;

  /// No description provided for @permissionGuideUnusedFreeSpace.
  ///
  /// In en, this message translates to:
  /// **'If the app was paused for storage, clear cache and reopen it.'**
  String get permissionGuideUnusedFreeSpace;

  /// No description provided for @permissionGuideUnusedRevoke.
  ///
  /// In en, this message translates to:
  /// **'If the app\'s permissions were revoked, grant them again in System Settings.'**
  String get permissionGuideUnusedRevoke;

  /// No description provided for @permissionGuideUnusedPlayProtect.
  ///
  /// In en, this message translates to:
  /// **'If Play Protect paused the app, check its status in Google Play.'**
  String get permissionGuideUnusedPlayProtect;

  /// Instruction for vendor power saving
  ///
  /// In en, this message translates to:
  /// **'In “{vendor}” power-saving settings, set this app to “Unrestricted”.'**
  String permissionGuideVendorPower(Object vendor);

  /// Permission-page row title: iOS Live Activities for this app. Use Apple's own localized name for the feature, as shown in Settings.
  ///
  /// In en, this message translates to:
  /// **'Live Activities'**
  String get permissionLiveActivities;

  /// Permission-page row description: what Live Activities show, and that alerts still arrive as notifications without them
  ///
  /// In en, this message translates to:
  /// **'Keeps an earthquake early warning\'s latest details on the Lock Screen and in the Dynamic Island while it is in effect. Alerts still arrive as notifications when this is off.'**
  String get permissionLiveActivitiesDesc;

  /// Instruction for turning Live Activities back on in the app's Settings page; the quoted name matches Apple's Settings label
  ///
  /// In en, this message translates to:
  /// **'iOS can’t open this switch directly. Settings opens on DPIP’s page; turn on “Live Activities” there.'**
  String get permissionGuideLiveActivities;

  /// Secondary action on a permission row that is on: opens the system settings to turn it off
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get permissionTurnOff;

  /// Permission-check row and notification-settings row for Android's Live Update (Android's own name for the feature)
  ///
  /// In en, this message translates to:
  /// **'Live Update'**
  String get permissionLiveUpdate;

  /// Explains what the Live Update shows and that alerts still arrive with it off
  ///
  /// In en, this message translates to:
  /// **'Keeps an earthquake early warning\'s countdown and latest details in the status bar and notification shade while it is in effect. Alerts still arrive as notifications when this is off.'**
  String get permissionLiveUpdateDesc;

  /// Guide before opening Settings to turn Live Activities off; iOS cannot deep-link to the switch, only to the app page
  ///
  /// In en, this message translates to:
  /// **'iOS can’t open this switch directly. Settings opens on DPIP’s page; turn off “Live Activities” there.'**
  String get permissionGuideLiveActivitiesOff;

  /// Guide before opening the Android settings page that turns the Live Update on
  ///
  /// In en, this message translates to:
  /// **'On the system settings page that opens next, allow DPIP to show the Live Update.'**
  String get permissionGuideLiveUpdate;

  /// Guide before opening the Android settings page that turns the Live Update off
  ///
  /// In en, this message translates to:
  /// **'On the system settings page that opens next, turn off DPIP’s Live Update.'**
  String get permissionGuideLiveUpdateOff;

  /// Title of the sheet before opening Settings to turn a system-only switch on
  ///
  /// In en, this message translates to:
  /// **'Turn it on in Settings'**
  String get permissionSwitchOnTitle;

  /// Title of the sheet before opening Settings to turn a system-only switch off
  ///
  /// In en, this message translates to:
  /// **'Turn it off in Settings'**
  String get permissionSwitchOffTitle;

  /// Body of that sheet when turning on; {what} is the switch name
  ///
  /// In en, this message translates to:
  /// **'“{what}” can only be turned on in Settings.'**
  String permissionSwitchOnMessage(String what);

  /// Body of that sheet when turning off; {what} is the switch name
  ///
  /// In en, this message translates to:
  /// **'“{what}” can only be turned off in Settings. Alerts still arrive as notifications.'**
  String permissionSwitchOffMessage(String what);

  /// Notification settings row subtitle: Live Activities / Live Update are on, tap to turn off in Settings
  ///
  /// In en, this message translates to:
  /// **'On — tap to turn it off in Settings'**
  String get notifyLivePresentationOn;

  /// Notification settings row subtitle: Live Activities / Live Update are off, tap to turn on in Settings
  ///
  /// In en, this message translates to:
  /// **'Off — tap to turn it on in Settings'**
  String get notifyLivePresentationOff;

  /// No description provided for @permissionStillRequired.
  ///
  /// In en, this message translates to:
  /// **'Still needs attention. Check the highlighted option in Settings.'**
  String get permissionStillRequired;

  /// No description provided for @permissionVerifyManually.
  ///
  /// In en, this message translates to:
  /// **'Please verify this permission is enabled in System Settings.'**
  String get permissionVerifyManually;

  /// No description provided for @permissionBackgroundLocationOption.
  ///
  /// In en, this message translates to:
  /// **'“Allow all the time”'**
  String get permissionBackgroundLocationOption;

  /// Display settings: text size section header
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get displayTextSize;

  /// Display settings: what the text size control affects
  ///
  /// In en, this message translates to:
  /// **'Applies to the app interface — map labels keep their own size.'**
  String get displayTextSizeDesc;

  /// Display settings: text weight section header
  ///
  /// In en, this message translates to:
  /// **'Text weight'**
  String get displayTextWeight;

  /// Display settings: what the text weight control does
  ///
  /// In en, this message translates to:
  /// **'Bolder text can be easier to read.'**
  String get displayTextWeightDesc;

  /// Display settings: contrast section header
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get displayContrast;

  /// Display settings: what the contrast control does
  ///
  /// In en, this message translates to:
  /// **'Higher contrast separates text from its background.'**
  String get displayContrastDesc;

  /// Display settings: colour-vision section header
  ///
  /// In en, this message translates to:
  /// **'Colour vision'**
  String get displayColorVision;

  /// Display settings: what the colour-vision control recolours
  ///
  /// In en, this message translates to:
  /// **'Recolours the whole app, including map colours.'**
  String get displayColorVisionDesc;

  /// Display settings option: displayColorVisionNone
  ///
  /// In en, this message translates to:
  /// **'Standard colours'**
  String get displayColorVisionNone;

  /// Display settings option: displayColorVisionProtan
  ///
  /// In en, this message translates to:
  /// **'Red-weak (protanopia)'**
  String get displayColorVisionProtan;

  /// Display settings option: displayColorVisionDeutan
  ///
  /// In en, this message translates to:
  /// **'Green-weak (deuteranopia)'**
  String get displayColorVisionDeutan;

  /// Display settings option: displayColorVisionTritan
  ///
  /// In en, this message translates to:
  /// **'Blue-yellow weak (tritanopia)'**
  String get displayColorVisionTritan;

  /// Section header above the live sample on the Display settings page. Marks the mock earthquake report as an example, not a real event — must never read as 'live' or 'current'.
  ///
  /// In en, this message translates to:
  /// **'Sample earthquake report'**
  String get displayPreviewSample;

  /// Display settings option: displayScaleSmall
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get displayScaleSmall;

  /// Display settings option: displayScaleDefault
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get displayScaleDefault;

  /// Display settings option: displayScaleLarge
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get displayScaleLarge;

  /// Display settings option: displayScaleHuge
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get displayScaleHuge;

  /// Display settings option: displayWeightNormal
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get displayWeightNormal;

  /// Display settings option: displayWeightMedium
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get displayWeightMedium;

  /// Display settings option: displayWeightBold
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get displayWeightBold;

  /// Display settings option: displayContrastStandard
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get displayContrastStandard;

  /// Display settings option: displayContrastMedium
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get displayContrastMedium;

  /// Display settings option: displayContrastHigh
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get displayContrastHigh;

  /// Node is a direct neighbour (0 hops)
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get meshtasticDirect;

  /// How many relays away a node is
  ///
  /// In en, this message translates to:
  /// **'{n} hops'**
  String meshtasticHopsAway(int n);

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Relayed for others'**
  String get meshtasticStatRelayShare;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Share of what this radio sent'**
  String get meshtasticStatRelayShareHint;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Relays completed'**
  String get meshtasticStatRelayValue;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Often the only path — the mesh leans on this node'**
  String get meshtasticStatRelaySolePath;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Others cover the same hops'**
  String get meshtasticStatRelayRedundant;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Duplicate receptions'**
  String get meshtasticStatRedundancy;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Few spare paths — one relay failing could cut you off'**
  String get meshtasticStatThinEdge;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Several paths reach here'**
  String get meshtasticStatWellCovered;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Corrupt receptions'**
  String get meshtasticStatErrorRate;

  /// Radio stat tile
  ///
  /// In en, this message translates to:
  /// **'Rising while airtime is flat means interference'**
  String get meshtasticStatErrorRateHint;

  /// Sheet action: ask the mesh how this node is reached
  ///
  /// In en, this message translates to:
  /// **'Trace route'**
  String get meshtasticTraceRoute;

  /// Sheet button while a traceroute probe is in flight
  ///
  /// In en, this message translates to:
  /// **'Tracing…'**
  String get meshtasticTracing;

  /// Traceroute outcome when the reply decoded to nothing usable
  ///
  /// In en, this message translates to:
  /// **'Unreadable reply'**
  String get meshtasticTraceUnreadable;

  /// Why the traceroute button is disabled — no radio link
  ///
  /// In en, this message translates to:
  /// **'Radio not connected'**
  String get meshtasticTraceOffline;

  /// Why the traceroute button is counting down
  ///
  /// In en, this message translates to:
  /// **'Radio limits this to once every 30 s'**
  String get meshtasticTraceCooldown;

  /// Traceroute outcome when the destination never answers
  ///
  /// In en, this message translates to:
  /// **'No reply — out of range or on another channel key'**
  String get meshtasticTraceNoReply;

  /// Traceroute outcome for a one-hop route
  ///
  /// In en, this message translates to:
  /// **'Direct — no relays between'**
  String get meshtasticTraceDirect;

  /// Traceroute outcome hop count
  ///
  /// In en, this message translates to:
  /// **'{n} hops'**
  String meshtasticTraceHops(int n);

  /// More menu row that uploads a debug dump
  ///
  /// In en, this message translates to:
  /// **'Dump debug info and logs'**
  String get moreDumpDiagnostics;

  /// Subtitle of the debug-dump row
  ///
  /// In en, this message translates to:
  /// **'Uploads them and copies a link to paste into a report'**
  String get moreDumpDiagnosticsHint;

  /// Unchecked-by-default consent for private diagnostics
  ///
  /// In en, this message translates to:
  /// **'Include precise location'**
  String get dumpIncludeSensitive;

  /// Explains which diagnostics require explicit consent
  ///
  /// In en, this message translates to:
  /// **'Includes coordinates from logs and background location; otherwise they are replaced with null'**
  String get dumpIncludeSensitiveHint;

  /// Button that confirms a diagnostics upload
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get dumpUpload;

  /// Title of the dialog shown after a debug dump uploads
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get dumpUploaded;

  /// Says the uploaded dump link is already on the clipboard
  ///
  /// In en, this message translates to:
  /// **'The link is on your clipboard'**
  String get dumpLinkCopied;

  /// Button that copies the dump link to the clipboard again
  ///
  /// In en, this message translates to:
  /// **'Copy again'**
  String get dumpCopyAgain;

  /// Shown when a debug dump could not be uploaded
  ///
  /// In en, this message translates to:
  /// **'Upload failed — try again'**
  String get dumpUploadFailed;

  /// Menu section header for the rainfall colour-scale interval choice
  ///
  /// In en, this message translates to:
  /// **'Colour scale'**
  String get rainScaleSection;

  /// Rainfall colour scale option: close-spaced thresholds (1-300 mm), for short accumulation windows
  ///
  /// In en, this message translates to:
  /// **'Fine'**
  String get rainScaleFine;

  /// Rainfall colour scale option: wide-spaced thresholds (10-1500 mm), for multi-day totals
  ///
  /// In en, this message translates to:
  /// **'Coarse'**
  String get rainScaleCoarse;

  /// Title of the page that sends sample notifications
  ///
  /// In en, this message translates to:
  /// **'Test notifications'**
  String get notifyTestTitle;

  /// Explains that a tap fires a real alert, and warns that major alerts ignore silent mode
  ///
  /// In en, this message translates to:
  /// **'Tapping a row sends that alert for real. Major alerts play at full volume and sound through the silent switch and Do Not Disturb.'**
  String get notifyTestIntro;

  /// Shown on iOS when the critical-alert permission was refused
  ///
  /// In en, this message translates to:
  /// **'Critical alerts aren\'t allowed on this device, so major alerts stay silent when your phone is.'**
  String get notifyTestCriticalDenied;

  /// Shown when notification permission is not granted, so a test does nothing
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off, so a test won\'t show anything.'**
  String get notifyTestPermissionOff;

  /// Channel behaviour: sounds through silent mode and Do Not Disturb
  ///
  /// In en, this message translates to:
  /// **'Sounds through silent and Do Not Disturb'**
  String get notifyTestBehaviourOverrides;

  /// Channel behaviour: sound plus a heads-up banner, but the silent switch still applies
  ///
  /// In en, this message translates to:
  /// **'Sound and a banner, unless your phone is silenced'**
  String get notifyTestBehaviourAlerts;

  /// Channel behaviour: sound but no banner, and the silent switch still applies
  ///
  /// In en, this message translates to:
  /// **'Sound but no banner, unless your phone is silenced'**
  String get notifyTestBehaviourSounds;

  /// Channel behaviour: no sound, appears only in the notification list
  ///
  /// In en, this message translates to:
  /// **'Silent — notification list only'**
  String get notifyTestBehaviourSilent;

  /// Snackbar shown when the test notification could not be posted
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send the test notification.'**
  String get notifyTestFailed;

  /// Test-page group of scripted earthquakes shown as an iOS Live Activity (Apple's name for the feature)
  ///
  /// In en, this message translates to:
  /// **'Live Activities'**
  String get notifyTestLiveActivityIos;

  /// Test-page group of scripted earthquakes shown as an Android Live Update (Android's name for the feature)
  ///
  /// In en, this message translates to:
  /// **'Live Update'**
  String get notifyTestLiveActivityAndroid;

  /// Explains the Live Activity scenario rows: a test plays for about 30 seconds, look at it only once its cards have appeared (iOS cannot start one once the app is in the background), and its epicentre is marked as a test
  ///
  /// In en, this message translates to:
  /// **'Tap to play a test earthquake for about 30 seconds. Once its cards appear, look at the Lock Screen or the Dynamic Island. Its epicenter is marked 「（測試）」 (test).'**
  String get notifyTestLiveActivityHint;

  /// Shown after a Live Activity test scenario when iOS refused to start one of its activities because the app had already gone to the background (iOS only starts a Live Activity for an app in front)
  ///
  /// In en, this message translates to:
  /// **'A new Live Activity can\'t start while the app is in the background. Stay in the app until all its cards appear.'**
  String get notifyTestLiveActivityBackground;

  /// Explains the Live Update scenario rows on Android: a test plays for about 30 seconds, is seen in the status bar and the notification shade, and its epicentre is marked as a test
  ///
  /// In en, this message translates to:
  /// **'Tap to play a test earthquake for about 30 seconds, then look at the status bar or pull down the notification shade. Its epicenter is marked 「（測試）」 (test).'**
  String get notifyTestLiveUpdateHint;

  /// Scenario: a Central Weather Administration early warning with two reports, then the arrival
  ///
  /// In en, this message translates to:
  /// **'CWA early warning'**
  String get notifyTestScenarioCwaReports;

  /// Scenario: a Central Weather Administration early warning upgraded to an emergency alert
  ///
  /// In en, this message translates to:
  /// **'CWA warning upgraded to an alert'**
  String get notifyTestScenarioCwaUpgrade;

  /// Scenario: a TREM early warning whose precision improves from low to usable
  ///
  /// In en, this message translates to:
  /// **'TREM precision improves'**
  String get notifyTestScenarioTremPrecision;

  /// Scenario: a TREM early warning where live readings for the user's township exceed the estimate
  ///
  /// In en, this message translates to:
  /// **'TREM local intensity from live data'**
  String get notifyTestScenarioTremLocalOverride;

  /// Scenario: a TREM early warning that starts without source parameters (no magnitude or depth yet)
  ///
  /// In en, this message translates to:
  /// **'TREM without source parameters'**
  String get notifyTestScenarioTremNoSource;

  /// Scenario: a strong TREM early warning through to its final report
  ///
  /// In en, this message translates to:
  /// **'TREM strong quake to final report'**
  String get notifyTestScenarioTremFinal;

  /// Scenario: a TREM early warning that is cancelled
  ///
  /// In en, this message translates to:
  /// **'TREM cancellation'**
  String get notifyTestScenarioTremCancel;

  /// Scenario: two TREM early warnings for the user's township at once, each its own Live Activity numbered 1/2 and 2/2, until one ends
  ///
  /// In en, this message translates to:
  /// **'TREM, two earthquakes at once'**
  String get notifyTestScenarioTremTwoQuakes;

  /// Title of the read-only reported-bugs screen and its More-tab entry
  ///
  /// In en, this message translates to:
  /// **'Bug reports'**
  String get moreBugReports;

  /// Shown when the bug-tracker index has no threads
  ///
  /// In en, this message translates to:
  /// **'No reported bugs yet'**
  String get bugTrackerEmpty;

  /// Header above the reply thread on a bug detail page
  ///
  /// In en, this message translates to:
  /// **'Replies'**
  String get bugTrackerReplies;

  /// Call-to-action above the bug list, linking to the Discord report channel
  ///
  /// In en, this message translates to:
  /// **'Can\'t find your issue? Report it on Discord!'**
  String get bugTrackerGoToDiscord;

  /// Shown when the active tag filters match no thread
  ///
  /// In en, this message translates to:
  /// **'No threads match the selected tags'**
  String get bugTrackerNoMatch;

  /// Badge beside staff names on bug threads
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get bugTrackerDeveloper;

  /// Placeholder for a reply whose text is unavailable
  ///
  /// In en, this message translates to:
  /// **'This content can\'t be displayed here — view it on Discord'**
  String get bugTrackerCannotDisplay;

  /// Button handing discussion back to Discord
  ///
  /// In en, this message translates to:
  /// **'Join the discussion on Discord'**
  String get bugTrackerJoinDiscussion;

  /// Sort chip: threads with the most recent reply first
  ///
  /// In en, this message translates to:
  /// **'Latest activity'**
  String get bugTrackerSortLast;

  /// Sort chip: threads with the most replies first
  ///
  /// In en, this message translates to:
  /// **'Most discussed'**
  String get bugTrackerSortMostDiscussed;

  /// Badge beside triage-team names on bug threads
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get bugTrackerStaff;

  /// Short foreground TTS phrase before an EEW warning sound
  ///
  /// In en, this message translates to:
  /// **'Estimated intensity at your location: {intensity}.'**
  String eewSpokenLocalIntensity(String intensity);

  /// TTS fallback when the device location is unavailable
  ///
  /// In en, this message translates to:
  /// **'Estimated maximum intensity: {intensity}.'**
  String eewSpokenMaxIntensity(String intensity);

  /// Settings row: toggles the monitor's spoken intensity announcement
  ///
  /// In en, this message translates to:
  /// **'Speak estimated intensity'**
  String get eewSpokenAnnouncementTitle;

  /// Explains what the spoken-announcement toggle does and when it speaks
  ///
  /// In en, this message translates to:
  /// **'When the seismic monitor is open, the estimated intensity is read aloud before the warning sound plays.'**
  String get eewSpokenAnnouncementDescription;

  /// Section title in map overlay settings menus: the data overlays a layer can add on top of itself
  ///
  /// In en, this message translates to:
  /// **'Data layers'**
  String get mapOverlaySectionData;

  /// Lightning overlay toggle in the map's radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Show lightning'**
  String get radarLightningOverlay;

  /// Hint under the lightning toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Strikes from the frame on screen'**
  String get radarLightningOverlayHint;

  /// Tooltip for the lightning toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Overlays the lightning strikes recorded at the same time as the radar frame you are looking at.'**
  String get radarLightningOverlaySubtitle;

  /// Wind overlay toggle in the map's radar overlay menu. Mutually exclusive with the lightning one.
  ///
  /// In en, this message translates to:
  /// **'Show wind'**
  String get radarWindOverlay;

  /// Hint under the wind toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Station wind from the frame on screen'**
  String get radarWindOverlayHint;

  /// Tooltip for the wind toggle in the radar overlay menu.
  ///
  /// In en, this message translates to:
  /// **'Overlays the station wind direction and speed recorded at the same time as the radar frame you are looking at.'**
  String get radarWindOverlaySubtitle;

  /// More menu section header for accessibility settings
  ///
  /// In en, this message translates to:
  /// **'Accessibility'**
  String get moreSectionAccessibility;

  /// Option label: the monitor speaks before the warning sound
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get eewSpokenAnnouncementOn;

  /// Explains that speech delays the warning sound by the length of the phrase
  ///
  /// In en, this message translates to:
  /// **'The estimated intensity is read aloud first, then the warning sound plays — which delays it by however long the phrase takes.'**
  String get eewSpokenAnnouncementOnDescription;

  /// Option label: no announcement, warning sound only
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get eewSpokenAnnouncementOff;

  /// Tsunami feature string: mapLayerTsunami
  ///
  /// In en, this message translates to:
  /// **'Tsunami'**
  String get mapLayerTsunami;

  /// Tab label for current tsunami information
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get tsunamiCurrent;

  /// Tab label for historical tsunami information
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tsunamiHistory;

  /// Tsunami feature string: tsunamiLegendEpicenter
  ///
  /// In en, this message translates to:
  /// **'Earthquake epicentre'**
  String get tsunamiLegendEpicenter;

  /// Tsunami feature string: tsunamiEarthquake
  ///
  /// In en, this message translates to:
  /// **'Source earthquake'**
  String get tsunamiEarthquake;

  /// Tsunami feature string: tsunamiPredictions
  ///
  /// In en, this message translates to:
  /// **'Predicted arrival time and wave height'**
  String get tsunamiPredictions;

  /// Tsunami feature string: tsunamiObservations
  ///
  /// In en, this message translates to:
  /// **'Observed tsunami by station'**
  String get tsunamiObservations;

  /// Tsunami feature string: tsunamiBandOver3m
  ///
  /// In en, this message translates to:
  /// **'Over 3 m'**
  String get tsunamiBandOver3m;

  /// Tsunami feature string: tsunamiBand1To3m
  ///
  /// In en, this message translates to:
  /// **'1-3 m'**
  String get tsunamiBand1To3m;

  /// Tsunami feature string: tsunamiBand30cmTo1m
  ///
  /// In en, this message translates to:
  /// **'0.3-1 m'**
  String get tsunamiBand30cmTo1m;

  /// Tsunami feature string: tsunamiBandUnder30cm
  ///
  /// In en, this message translates to:
  /// **'Under 0.3 m'**
  String get tsunamiBandUnder30cm;

  /// Tsunami feature string: tsunamiEmpty
  ///
  /// In en, this message translates to:
  /// **'No tsunami bulletin has been issued'**
  String get tsunamiEmpty;

  /// Tsunami feature string: tsunamiEvent
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get tsunamiEvent;

  /// Tsunami feature string: tsunamiHistoryEmpty
  ///
  /// In en, this message translates to:
  /// **'No past tsunami events'**
  String get tsunamiHistoryEmpty;

  /// Tsunami feature string: tsunamiNoCurrent
  ///
  /// In en, this message translates to:
  /// **'No tsunami warning event in the last 7 days'**
  String get tsunamiNoCurrent;

  /// Tsunami feature string: tsunamiReportNumber
  ///
  /// In en, this message translates to:
  /// **'Report {n}'**
  String tsunamiReportNumber(int n);

  /// Tsunami feature string: tsunamiWaveHeightCm
  ///
  /// In en, this message translates to:
  /// **'{cm} cm'**
  String tsunamiWaveHeightCm(int cm);

  /// Map layer switcher name for the on-device movement history
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get mapLayerLocationTrack;

  /// Map layer switcher subtitle for the movement-history layer; says it stays on the device
  ///
  /// In en, this message translates to:
  /// **'Where this phone has been, kept on this device'**
  String get mapLayerLocationTrackSubtitle;

  /// Movement-track time range pill: since midnight today
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get locationTrackRangeToday;

  /// Range pill: single-day timeline mode (shows the day navigator below)
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get locationTrackRangeDay;

  /// Movement-track time range pill: the last 7 days
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get locationTrackRangeWeek;

  /// Movement-track time range pill: the last 30 days
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get locationTrackRangeMonth;

  /// Movement-track time range pill: the whole stored history
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get locationTrackRangeAll;

  /// How many recorded points the selected range holds; count is pre-formatted with digit grouping
  ///
  /// In en, this message translates to:
  /// **'{count} points'**
  String locationTrackRangePoints(String count);

  /// Shown when the selected time range holds no recorded points
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded in this period'**
  String get locationTrackRangeEmpty;

  /// Always-visible notice: the movement history is local only, never uploaded, and lost on uninstall or data clear
  ///
  /// In en, this message translates to:
  /// **'Stored only on this phone and never uploaded. Uninstalling the app or clearing its data deletes it.'**
  String get locationTrackLocalOnly;

  /// Empty state headline: nothing has been recorded yet
  ///
  /// In en, this message translates to:
  /// **'No track yet'**
  String get locationTrackEmpty;

  /// Empty state body: recording starts by itself once background location is allowed
  ///
  /// In en, this message translates to:
  /// **'Once background location is allowed, this phone records where it goes on its own.'**
  String get locationTrackEmptyBody;

  /// Section header above what the movement history takes on disk
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get locationTrackStorage;

  /// Total recorded points and the file size on disk
  ///
  /// In en, this message translates to:
  /// **'{count} points stored · {size}'**
  String locationTrackStored(String count, String size);

  /// Date of the oldest point still stored
  ///
  /// In en, this message translates to:
  /// **'Oldest point: {date}'**
  String locationTrackOldest(String date);

  /// Date and time of the newest recorded point
  ///
  /// In en, this message translates to:
  /// **'Latest point: {time}'**
  String locationTrackLatest(String time);

  /// Approximate capacity of the 50 MB budget (about 14 bytes a point, ~3.7 million points) and oldest-first eviction; keep it approximate
  ///
  /// In en, this message translates to:
  /// **'Up to 50 MB is kept — roughly 3 million points or more. At a typical 100–300 points a day, that is on the order of decades. When it is full, the oldest points are removed first.'**
  String get locationTrackCapacity;

  /// Explains why the line breaks: fixes further apart in time than this are not joined
  ///
  /// In en, this message translates to:
  /// **'Points more than {hours} hours apart are not joined by a line.'**
  String locationTrackGapNote(int hours);

  /// Button and dialog title: delete the whole on-device movement history
  ///
  /// In en, this message translates to:
  /// **'Clear track'**
  String get locationTrackClear;

  /// Confirmation dialog body: deleting the movement history cannot be undone
  ///
  /// In en, this message translates to:
  /// **'Every point recorded on this phone will be deleted. This cannot be undone.'**
  String get locationTrackClearConfirm;

  /// Snackbar after the movement history was deleted
  ///
  /// In en, this message translates to:
  /// **'Track cleared'**
  String get locationTrackCleared;

  /// Map legend row: the solid (newer) end of the track's age ramp
  ///
  /// In en, this message translates to:
  /// **'Newer'**
  String get locationTrackLegendNewer;

  /// Map legend row: the faded (older) end of the track's age ramp
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get locationTrackLegendOlder;

  /// Map legend row: the marker on the most recent recorded position
  ///
  /// In en, this message translates to:
  /// **'Latest position'**
  String get locationTrackLegendLatest;

  /// Map legend row: a place the device lingered at on the timeline
  ///
  /// In en, this message translates to:
  /// **'Visited place'**
  String get locationTrackLegendStay;

  /// Section header above the chronological stops and trips timeline
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get locationTrackTimelineSection;

  /// Summary metric label: total distance moved in the selected period
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get locationTrackMetricDistance;

  /// Summary metric label: number of visited places in the selected period
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get locationTrackMetricPlaces;

  /// Summary metric label: total time spent moving in the selected period
  ///
  /// In en, this message translates to:
  /// **'Moving'**
  String get locationTrackMetricMoving;

  /// Fallback title for a visited place when no administrative district name is available
  ///
  /// In en, this message translates to:
  /// **'Visited place'**
  String get locationTrackStayLabel;

  /// Duration stayed at a visited place on the timeline
  ///
  /// In en, this message translates to:
  /// **'Stayed {duration}'**
  String locationTrackStayDuration(String duration);

  /// Timeline label for a slow movement segment inferred as walking
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get locationTrackTripWalking;

  /// Timeline label for a moderate-speed movement segment inferred as cycling
  ///
  /// In en, this message translates to:
  /// **'Cycling'**
  String get locationTrackTripCycling;

  /// Timeline label for a faster movement segment (driving or transit)
  ///
  /// In en, this message translates to:
  /// **'Moving'**
  String get locationTrackTripDriving;

  /// Tooltip for stepping the timeline date navigator back one day
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get locationTrackPrevDay;

  /// Tooltip for stepping the timeline date navigator forward one day
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get locationTrackNextDay;

  /// Tooltip for opening the calendar date picker on the timeline
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get locationTrackPickDate;

  /// Tooltip for fitting the map camera back to the entire visible track
  ///
  /// In en, this message translates to:
  /// **'Fit track'**
  String get locationTrackRecenter;

  /// Formatted duration with both hours and minutes
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String locationTrackDurationHoursMinutes(int hours, int minutes);

  /// Formatted duration in whole hours
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String locationTrackDurationHours(int hours);

  /// Formatted duration in minutes
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String locationTrackDurationMinutes(int minutes);

  /// Formatted duration shorter than one minute
  ///
  /// In en, this message translates to:
  /// **'< 1 min'**
  String get locationTrackDurationUnderMinute;

  /// Action button when a single day has no track points, switching to the 7-day overview
  ///
  /// In en, this message translates to:
  /// **'View last 7 days'**
  String get locationTrackDayEmptyAction;

  /// Tooltip for the overflow menu in the track sheet header (export / import)
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get locationTrackMoreActions;

  /// Menu item to export the local movement track as a .csv.gz archive
  ///
  /// In en, this message translates to:
  /// **'Export track (.csv.gz)'**
  String get locationTrackExportCsvGz;

  /// Menu item to pick a .csv.gz or .csv file and merge it into the local movement track
  ///
  /// In en, this message translates to:
  /// **'Import & merge track'**
  String get locationTrackImportMerge;

  /// Snackbar when exporting the movement track fails
  ///
  /// In en, this message translates to:
  /// **'Could not export track'**
  String get locationTrackExportFailed;

  /// Snackbar after importing and merging track points
  ///
  /// In en, this message translates to:
  /// **'Merged {added} new points ({total} total)'**
  String locationTrackImportMerged(String added, String total);

  /// Snackbar when the selected file contains no valid track points
  ///
  /// In en, this message translates to:
  /// **'No valid track points found in file'**
  String get locationTrackImportEmpty;

  /// Snackbar when importing and merging the track fails
  ///
  /// In en, this message translates to:
  /// **'Could not import track'**
  String get locationTrackImportFailed;

  /// Tag on an earthquake early warning card once the issuing agency has cancelled the alert
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get eewCancelled;

  /// Line on a cancelled earthquake early warning card, in place of the local intensity estimate and S-wave countdown
  ///
  /// In en, this message translates to:
  /// **'The issuing agency cancelled this alert'**
  String get eewCancelledNotice;

  /// Shown on Home and in the seismic monitor's status strip while the earthquake early warning feed is disconnected or not updating, so an empty alert area is not read as all-clear
  ///
  /// In en, this message translates to:
  /// **'Earthquake alerts disconnected — reconnecting…'**
  String get eewFeedDown;

  /// Notification settings: header above the preset choices
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get notifyPresetSection;

  /// Notification preset name: the recommended combination
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get notifyPresetRecommended;

  /// What the recommended preset turns on (and the one thing it leaves out)
  ///
  /// In en, this message translates to:
  /// **'Earthquake, weather and hazard alerts for your area, plus tsunami news and announcements — without the earthquake report that repeats the intensity report'**
  String get notifyPresetRecommendedDescription;

  /// Notification preset name: every channel at its broadest option
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get notifyPresetAll;

  /// What the All preset turns on
  ///
  /// In en, this message translates to:
  /// **'Everything on every channel, including earthquakes anywhere in Taiwan'**
  String get notifyPresetAllDescription;

  /// Notification preset name: only life-safety alerts
  ///
  /// In en, this message translates to:
  /// **'Emergency only'**
  String get notifyPresetEmergencyOnly;

  /// What the Emergency-only preset keeps
  ///
  /// In en, this message translates to:
  /// **'Only when safety is at stake: earthquake alerts for intensity 4+ where you are, weather and hazard warnings for your area, and tsunami warnings'**
  String get notifyPresetEmergencyOnlyDescription;

  /// Notification preset name: the current settings match no preset
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get notifyPresetCustom;

  /// Explains that Custom means the per-channel choices below
  ///
  /// In en, this message translates to:
  /// **'Set each channel individually below'**
  String get notifyPresetCustomDescription;

  /// Confirmation title before a preset replaces custom per-channel settings
  ///
  /// In en, this message translates to:
  /// **'Apply “{preset}”?'**
  String notifyPresetConfirmTitle(String preset);

  /// Confirmation body: applying the preset overwrites the per-channel choices
  ///
  /// In en, this message translates to:
  /// **'Every channel below will change to match it, replacing the settings you picked one by one.'**
  String get notifyPresetConfirmBody;

  /// Confirmation button that applies a notification preset
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get notifyPresetApply;

  /// Shown (and announced) while a notification preset is being saved
  ///
  /// In en, this message translates to:
  /// **'Applying…'**
  String get notifyPresetApplying;

  /// Onboarding step title: choosing a notification preset
  ///
  /// In en, this message translates to:
  /// **'Your alerts'**
  String get onboardingNotifyTitle;

  /// Onboarding step body: the choice is a starting point, adjustable later; EEW stays on in every option
  ///
  /// In en, this message translates to:
  /// **'Pick a starting point. You can fine-tune each channel in Notification settings at any time, and every option keeps earthquake early warnings on.'**
  String get onboardingNotifyBody;

  /// Onboarding: finish without applying a notification preset after a failed attempt
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get onboardingNotifySkip;

  /// Title of the phone seismometer page and its entry on the Data tab
  ///
  /// In en, this message translates to:
  /// **'Seismometer'**
  String get seismometerTitle;

  /// Label for the current instrumental-intensity reading
  ///
  /// In en, this message translates to:
  /// **'Instrumental intensity'**
  String get seismometerIntensity;

  /// Status while the sensor offset is being measured. seconds is the whole seconds remaining.
  ///
  /// In en, this message translates to:
  /// **'Calibrating — keep the phone still ({seconds} s)'**
  String seismometerCalibrating(int seconds);

  /// Status while the 60-second intensity window is filling. percent is the whole percent stored.
  ///
  /// In en, this message translates to:
  /// **'Collecting data {percent}%'**
  String seismometerBuffering(int percent);

  /// Status once the intensity window is producing a reading
  ///
  /// In en, this message translates to:
  /// **'Measuring'**
  String get seismometerMeasuring;

  /// Status when the device has no usable accelerometer
  ///
  /// In en, this message translates to:
  /// **'This device has no usable accelerometer'**
  String get seismometerUnavailable;

  /// Label for the highest instrumental intensity in this session
  ///
  /// In en, this message translates to:
  /// **'Highest intensity'**
  String get seismometerSessionMax;

  /// Label for the current triaxial acceleration
  ///
  /// In en, this message translates to:
  /// **'Acceleration'**
  String get seismometerAcceleration;

  /// Label for the largest acceleration in this session
  ///
  /// In en, this message translates to:
  /// **'Peak acceleration'**
  String get seismometerPeakAcceleration;

  /// Label for the accelerometer sample rate
  ///
  /// In en, this message translates to:
  /// **'Sample rate'**
  String get seismometerSampleRate;

  /// Tooltip for the button that clears the session maximum and peak acceleration
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get seismometerReset;

  /// Tells the user to lay the phone flat and that the reading is not an official CWA intensity
  ///
  /// In en, this message translates to:
  /// **'Lay the phone flat on a steady surface. Phone sensors are imprecise, so this reading is for reference only and is not an official CWA intensity.'**
  String get seismometerDisclaimer;

  /// Names the JMA instrumental-intensity method used to compute the reading
  ///
  /// In en, this message translates to:
  /// **'Computed with the JMA instrumental intensity method used by ES-Net'**
  String get seismometerAlgorithm;

  /// Second line of the spectrogram layer's row (waveformSpectrogram) in the map's layer list
  ///
  /// In en, this message translates to:
  /// **'Live waveform and spectrogram of a station, last 5 minutes'**
  String get waveformLayerSubtitle;

  /// Beside the heading of the waveform plot: what is measured, ground velocity up and down, and the band it is filtered to. Keep it short.
  ///
  /// In en, this message translates to:
  /// **'Vertical velocity, 1–10 Hz'**
  String get waveformBand;

  /// Beside the station's name: how many seconds the newest data shown lags behind now, which is normal for some networks. Keep it short.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s behind'**
  String waveformBehind(int seconds);

  /// Where a seismic station outside Taiwan is, by its station code; its label on the map and the sheet's heading. A code that is not listed shows as itself.
  ///
  /// In en, this message translates to:
  /// **'{code, select, YOJ{Yonaguni} ISG{Ishigaki} JMJ2{Miyakojima} JOW{Okinawa} HKPS{Hong Kong} other{{code}}}'**
  String waveformSite(String code);

  /// Under the station's name: who runs it, by its FDSN network code. An organisation's own name, in its own language: the same in every locale, like the dataSource… entries.
  ///
  /// In en, this message translates to:
  /// **'{network, select, ET{ExpTech Studio} TW{中央研究院地球科學研究所 (IESAS)} IU{U.S. Geological Survey (USGS)} JP{気象庁 (JMA)} PS{東京大学地震研究所 (ERI)} HK{香港天文台 (HKO)} other{{network}}}'**
  String waveformOperator(String network);

  /// Label of a small link that opens the web page of QuakeNeko, ExpTech's desktop seismic waveform analyser. The name is not translated.
  ///
  /// In en, this message translates to:
  /// **'See more with QuakeNeko'**
  String get waveformMore;

  /// Button that shows the plot of ground motion against time, beside waveformSpectrogram
  ///
  /// In en, this message translates to:
  /// **'Waveform'**
  String get waveformTrace;

  /// A plot of the motion's strength per frequency against time. Its heading, and the name of the map layer it belongs to, in the layer list and on the Data tab
  ///
  /// In en, this message translates to:
  /// **'Spectrogram'**
  String get waveformSpectrogram;

  /// Left end of the spectrogram's colour key: the weakest motion
  ///
  /// In en, this message translates to:
  /// **'Quiet'**
  String get waveformQuiet;

  /// Right end of the spectrogram's colour key: the strongest motion
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get waveformStrong;

  /// Legend of the spectrogram layer's map dots, the calm end of the colors: the station moves as it usually does. The other end is waveformStrong
  ///
  /// In en, this message translates to:
  /// **'Usual'**
  String get waveformUsual;

  /// Legend of the spectrogram layer's map dots, beside a hollow dot: the station has sent nothing current
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get waveformDotEmpty;

  /// Screen reader label of a plot, read as one phrase. plot is waveformTrace or waveformSpectrogram, station a city or waveformSite.
  ///
  /// In en, this message translates to:
  /// **'{plot} of {station}, last 5 minutes'**
  String waveformPlotSemanticsLabel(String plot, String station);

  /// When the newest sample shown was taken. time is a Taipei wall-clock time.
  ///
  /// In en, this message translates to:
  /// **'Newest data {time}'**
  String waveformNewest(String time);

  /// Shown when the connection is up but the chosen station has sent nothing
  ///
  /// In en, this message translates to:
  /// **'This station is not sending data'**
  String get waveformNoData;

  /// Shown instead of the plots when no station around Taiwan is sending
  ///
  /// In en, this message translates to:
  /// **'No station is sending data right now'**
  String get waveformNoStations;

  /// Footnote: the plots are instrument data, not an official report or warning
  ///
  /// In en, this message translates to:
  /// **'Instrument data, for reference only. This is not an official earthquake report or warning.'**
  String get waveformDisclaimer;

  /// Line in a 24-hour rain-trend bar's tooltip, above the bar's time to the minute (e.g. 14:10): the bar's value is the rain of the hour up to that time (CWA's 1-hour rainfall), not of the bar's own 10 minutes. The 7-day chart uses trendRainHourLastReading instead.
  ///
  /// In en, this message translates to:
  /// **'Rain in the past hour'**
  String get trendRainPastHour;

  /// Line in a 7-day rain-trend bar's tooltip, above the bar's date and hour (e.g. 11/27 14h): the bar's value is the 1-hour rainfall of the last 10-minute reading within that clock hour, so for 14h it covers about 13:50-14:50, not 13:00-14:00.
  ///
  /// In en, this message translates to:
  /// **'1-hour rain up to this hour\'s last reading'**
  String get trendRainHourLastReading;

  /// Section header on the Experimental features page grouping options about alert sounds and volume
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get experimentalCategorySound;

  /// Section header on the Experimental features page grouping options about animation and rendering
  ///
  /// In en, this message translates to:
  /// **'Graphics'**
  String get experimentalCategoryGraphics;

  /// Section header on the Experimental features page grouping options that add or show tools
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get experimentalCategoryTools;

  /// Title of the Experimental features switch that lists the phone seismometer on the Data tab
  ///
  /// In en, this message translates to:
  /// **'Seismometer'**
  String get experimentalSeismometer;

  /// Subtitle of the seismometer switch on the Experimental features page: what turning it on does
  ///
  /// In en, this message translates to:
  /// **'Show the seismometer in the Data tab'**
  String get experimentalSeismometerSubtitle;

  /// Title of the Experimental features switch that reveals the LoRa mesh (Meshtastic) entry, route and map layer
  ///
  /// In en, this message translates to:
  /// **'Meshtastic'**
  String get experimentalMeshtastic;

  /// Subtitle of the Meshtastic switch on the Experimental features page
  ///
  /// In en, this message translates to:
  /// **'LoRa off-grid messaging (still in development)'**
  String get experimentalMeshtasticSubtitle;

  /// Title of the warning shown before turning the Meshtastic switch on
  ///
  /// In en, this message translates to:
  /// **'Meshtastic is still being built'**
  String get experimentalMeshtasticWarningTitle;

  /// Body of the warning: the feature is unfinished, may fail, and what turning it on reveals
  ///
  /// In en, this message translates to:
  /// **'This feature is not finished yet. It may misbehave, or not work at all. Turning it on shows the mesh entry in More and adds the mesh layer to the map.'**
  String get experimentalMeshtasticWarningBody;

  /// Button that accepts the Meshtastic warning and turns the switch on
  ///
  /// In en, this message translates to:
  /// **'Turn it on anyway'**
  String get experimentalMeshtasticWarningConfirm;

  /// App bar title of the AI chat
  ///
  /// In en, this message translates to:
  /// **'AI Assistant'**
  String get aiChatTitle;

  /// Tooltip: start a new, empty conversation
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get aiChatNew;

  /// Tooltip: show the AI chat explanation again
  ///
  /// In en, this message translates to:
  /// **'About the AI assistant'**
  String get aiChatAbout;

  /// Hint in the empty question field
  ///
  /// In en, this message translates to:
  /// **'Ask about earthquakes, weather or typhoons…'**
  String get aiChatInputHint;

  /// Tooltip of the send button
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get aiChatSend;

  /// Tooltip of the button that stops an answer in progress
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get aiChatStop;

  /// Always-visible line under the question field
  ///
  /// In en, this message translates to:
  /// **'AI can be wrong. In an emergency, follow official alerts.'**
  String get aiChatDisclaimer;

  /// Heading of an empty conversation, above suggested questions
  ///
  /// In en, this message translates to:
  /// **'What would you like to know?'**
  String get aiChatEmptyTitle;

  /// Suggested question; tapping it asks it
  ///
  /// In en, this message translates to:
  /// **'Any earthquakes recently?'**
  String get aiChatSuggestionQuakes;

  /// Suggested question about the user's own area
  ///
  /// In en, this message translates to:
  /// **'Will it rain here today?'**
  String get aiChatSuggestionRain;

  /// Suggested question
  ///
  /// In en, this message translates to:
  /// **'Is there a typhoon right now?'**
  String get aiChatSuggestionTyphoon;

  /// Suggested question
  ///
  /// In en, this message translates to:
  /// **'What disaster alerts are in effect?'**
  String get aiChatSuggestionAlerts;

  /// Shown while a reasoning model thinks before answering
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get aiChatThinking;

  /// Shown until the AI service sends its first word
  ///
  /// In en, this message translates to:
  /// **'Waiting for a reply…'**
  String get aiChatWaiting;

  /// Under an answer the user stopped
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get aiChatStopped;

  /// Button under an error that is fixed in the AI settings
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get aiChatOpenSettings;

  /// Toast after a message is copied
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get aiChatCopied;

  /// Title shown when no AI service is set up yet
  ///
  /// In en, this message translates to:
  /// **'No AI service set up yet'**
  String get aiChatSetupTitle;

  /// Body shown when no AI service is set up yet
  ///
  /// In en, this message translates to:
  /// **'Enter your own AI service\'s URL, key and model to start.'**
  String get aiChatSetupBody;

  /// Button that opens the AI settings
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get aiChatSetupAction;

  /// Heading of the AI chat explanation page
  ///
  /// In en, this message translates to:
  /// **'AI Assistant'**
  String get aiIntroTitle;

  /// Opening paragraph of the AI chat explanation
  ///
  /// In en, this message translates to:
  /// **'Ask about recent earthquakes, tomorrow\'s weather or a typhoon\'s track. The AI looks the data up in DPIP first, then answers in your language.'**
  String get aiIntroBody;

  /// Explanation point title
  ///
  /// In en, this message translates to:
  /// **'Use your own AI service'**
  String get aiIntroOwnKeyTitle;

  /// Explanation point body; service names are proper nouns
  ///
  /// In en, this message translates to:
  /// **'Enter the URL and key of any OpenAI-compatible AI service that supports tool calls, such as OpenAI, Google Gemini, Anthropic or OpenRouter. Usage and charges are counted by your AI service.'**
  String get aiIntroOwnKeyBody;

  /// Explanation point title
  ///
  /// In en, this message translates to:
  /// **'Your key stays on this phone; conversations are not saved'**
  String get aiIntroLocalTitle;

  /// Explanation point body: where the key is stored, and that conversations are not saved
  ///
  /// In en, this message translates to:
  /// **'The API key is kept in the system\'s key storage (iOS Keychain, Android Keystore). It is never uploaded to ExpTech and is not carried to another phone by a backup. Conversations are not saved: they disappear when the app is closed.'**
  String get aiIntroLocalBody;

  /// Explanation point title
  ///
  /// In en, this message translates to:
  /// **'Where your data goes'**
  String get aiIntroDataTitle;

  /// Explanation point body: what is sent where. Townships are sent as names and codes only, never coordinates
  ///
  /// In en, this message translates to:
  /// **'Your questions go straight from this phone to the AI service you set up, not through ExpTech. When the AI needs data, the app asks DPIP\'s public data server, sending only the query (such as an area code or a date) — never your key or the conversation. So the AI knows where \"here\" is, it is told your current township and saved townships in the app (names and codes only).'**
  String get aiIntroDataBody;

  /// Explanation point title
  ///
  /// In en, this message translates to:
  /// **'The AI can be wrong'**
  String get aiIntroCautionTitle;

  /// Explanation point body: the AI is not an official warning source
  ///
  /// In en, this message translates to:
  /// **'Its answers are for reference only. If you may be in danger, protect yourself first and follow official alerts and instructions from the Central Weather Administration and the government.'**
  String get aiIntroCautionBody;

  /// Explanation point title: using the DPIP MCP server in other tools
  ///
  /// In en, this message translates to:
  /// **'Build your own'**
  String get aiIntroMcpTitle;

  /// Explanation point body; Claude and ChatGPT are product names
  ///
  /// In en, this message translates to:
  /// **'DPIP\'s data is also open as an MCP server — read-only, no key needed. Connect it to Claude, ChatGPT or any other MCP-capable tool and build something of your own.'**
  String get aiIntroMcpBody;

  /// Button that leaves the explanation and opens the AI settings
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get aiIntroStart;

  /// Title of the card with the MCP server URL
  ///
  /// In en, this message translates to:
  /// **'DPIP MCP server'**
  String get aiMcpTitle;

  /// Card body; Streamable HTTP is the MCP transport name, not translated
  ///
  /// In en, this message translates to:
  /// **'Any MCP client that supports Streamable HTTP can use this address directly.'**
  String get aiMcpBody;

  /// Button: copy the MCP server URL
  ///
  /// In en, this message translates to:
  /// **'Copy URL'**
  String get aiMcpCopyUrl;

  /// Button: copy an example MCP client configuration
  ///
  /// In en, this message translates to:
  /// **'Copy config example'**
  String get aiMcpCopyConfig;

  /// Toast after copying the MCP URL or config
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get aiMcpCopied;

  /// Title of the AI settings page
  ///
  /// In en, this message translates to:
  /// **'AI settings'**
  String get aiSettingsTitle;

  /// Section header in AI settings
  ///
  /// In en, this message translates to:
  /// **'AI service'**
  String get aiSettingsService;

  /// Text under the AI service header; /chat/completions is an API path
  ///
  /// In en, this message translates to:
  /// **'Any OpenAI-compatible service (/chat/completions) with tool calls works. Tap a service below to fill in its URL.'**
  String get aiSettingsServiceBody;

  /// Label of the API URL field
  ///
  /// In en, this message translates to:
  /// **'API URL'**
  String get aiSettingsBaseUrl;

  /// Helper under the API URL field
  ///
  /// In en, this message translates to:
  /// **'The API\'s base URL, usually ending in /v1.'**
  String get aiSettingsBaseUrlHelper;

  /// Error: the URL field is empty
  ///
  /// In en, this message translates to:
  /// **'Enter a URL'**
  String get aiSettingsUrlEmpty;

  /// Error: the URL is not a URL
  ///
  /// In en, this message translates to:
  /// **'This is not a valid URL'**
  String get aiSettingsUrlInvalid;

  /// Error: plain http to another host; https:// and http:// are literal
  ///
  /// In en, this message translates to:
  /// **'Use https://. Plain http:// is only allowed to this phone itself (localhost).'**
  String get aiSettingsUrlInsecure;

  /// Label of the API key field
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get aiSettingsApiKey;

  /// Helper under the API key field when no key is saved
  ///
  /// In en, this message translates to:
  /// **'Stored only in this phone\'s key storage. Leave empty for a service that needs no key.'**
  String get aiSettingsApiKeyHelper;

  /// Helper under the API key field when a key is saved
  ///
  /// In en, this message translates to:
  /// **'A key is saved. Leave it empty to keep it; changing the service URL deletes it.'**
  String get aiSettingsApiKeySaved;

  /// Tooltip: reveal the typed key
  ///
  /// In en, this message translates to:
  /// **'Show key'**
  String get aiSettingsShowKey;

  /// Tooltip: hide the typed key
  ///
  /// In en, this message translates to:
  /// **'Hide key'**
  String get aiSettingsHideKey;

  /// Button: delete the saved key
  ///
  /// In en, this message translates to:
  /// **'Delete the saved key'**
  String get aiSettingsRemoveKey;

  /// Toast after the saved key is deleted
  ///
  /// In en, this message translates to:
  /// **'Key deleted'**
  String get aiSettingsKeyRemoved;

  /// Label of the model field
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get aiSettingsModel;

  /// Helper under the model field
  ///
  /// In en, this message translates to:
  /// **'Must support tool calls (function calling). The button on the right lists the service\'s models.'**
  String get aiSettingsModelHelper;

  /// Error: no model given
  ///
  /// In en, this message translates to:
  /// **'Enter or pick a model'**
  String get aiSettingsModelEmpty;

  /// Tooltip: fetch the service's model list
  ///
  /// In en, this message translates to:
  /// **'List models'**
  String get aiSettingsFetchModels;

  /// Hint of the search field in the model list
  ///
  /// In en, this message translates to:
  /// **'Filter models'**
  String get aiSettingsFilterModels;

  /// Error: the service returned an empty model list
  ///
  /// In en, this message translates to:
  /// **'This service lists no models. Type the model name instead.'**
  String get aiSettingsNoModels;

  /// Button: save the AI settings
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get aiSettingsSave;

  /// Toast after saving
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get aiSettingsSaved;

  /// Toast: the platform's key storage refused the key
  ///
  /// In en, this message translates to:
  /// **'The settings could not be saved. Please try again.'**
  String get aiSettingsSaveFailed;

  /// Section header in AI settings
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get aiSettingsPrivacy;

  /// Short privacy summary in AI settings
  ///
  /// In en, this message translates to:
  /// **'The key stays in this phone\'s key storage and is never uploaded to ExpTech. Conversations travel only between this phone and your AI service, and are not saved. When the AI looks data up, only the query goes to DPIP\'s data server.'**
  String get aiSettingsPrivacyBody;

  /// Button: delete URL, model and key
  ///
  /// In en, this message translates to:
  /// **'Clear all AI settings'**
  String get aiSettingsForget;

  /// Confirmation dialog title
  ///
  /// In en, this message translates to:
  /// **'Clear AI settings?'**
  String get aiSettingsForgetTitle;

  /// Confirmation dialog body
  ///
  /// In en, this message translates to:
  /// **'The URL, model and key will be deleted from this phone.'**
  String get aiSettingsForgetBody;

  /// Confirmation dialog: the destructive action
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get aiSettingsForgetConfirm;

  /// Toast after clearing the AI settings
  ///
  /// In en, this message translates to:
  /// **'AI settings cleared'**
  String get aiSettingsForgotten;

  /// Kind of data a tool looks up; inserted into the "looking up" lines
  ///
  /// In en, this message translates to:
  /// **'earthquake data'**
  String get aiToolEarthquake;

  /// Kind of data a tool looks up
  ///
  /// In en, this message translates to:
  /// **'weather data'**
  String get aiToolWeather;

  /// Kind of data a tool looks up
  ///
  /// In en, this message translates to:
  /// **'typhoon data'**
  String get aiToolTyphoon;

  /// Kind of data a tool looks up
  ///
  /// In en, this message translates to:
  /// **'tsunami data'**
  String get aiToolTsunami;

  /// Kind of data a tool looks up
  ///
  /// In en, this message translates to:
  /// **'disaster notices'**
  String get aiToolNotices;

  /// Kind of data a tool looks up
  ///
  /// In en, this message translates to:
  /// **'places'**
  String get aiToolPlaces;

  /// Kind of data a tool looks up: which times have data
  ///
  /// In en, this message translates to:
  /// **'data times'**
  String get aiToolTimeline;

  /// Kind of data a tool looks up, when the tool is not one the app knows
  ///
  /// In en, this message translates to:
  /// **'data'**
  String get aiToolOther;

  /// A tool call in progress; {subject} is one of the aiTool* kinds
  ///
  /// In en, this message translates to:
  /// **'Looking up {subject}…'**
  String aiToolRunning(String subject);

  /// A finished tool call
  ///
  /// In en, this message translates to:
  /// **'Looked up {subject}'**
  String aiToolDone(String subject);

  /// A tool call that failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t look up {subject}'**
  String aiToolFailed(String subject);

  /// AI service answered 401/403
  ///
  /// In en, this message translates to:
  /// **'The API key is invalid or expired, or has no access to this model.'**
  String get aiErrorUnauthorized;

  /// AI service answered 404
  ///
  /// In en, this message translates to:
  /// **'The API or the model was not found. Check the URL and the model name.'**
  String get aiErrorNotFound;

  /// AI service answered 429
  ///
  /// In en, this message translates to:
  /// **'Your AI service\'s rate limit or quota was reached. Try again later or check your plan.'**
  String get aiErrorRateLimited;

  /// AI service refused the request with another 4xx
  ///
  /// In en, this message translates to:
  /// **'The AI service refused the request. The model may not support tool calls.'**
  String get aiErrorRejected;

  /// AI service answered 5xx
  ///
  /// In en, this message translates to:
  /// **'The AI service had a problem. Try again later.'**
  String get aiErrorServer;

  /// No connection to the AI service
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the AI service. Check your connection.'**
  String get aiErrorNetwork;

  /// AI service went quiet too long
  ///
  /// In en, this message translates to:
  /// **'The AI service took too long to respond.'**
  String get aiErrorTimeout;

  /// AI service answered with something that is not a chat completion
  ///
  /// In en, this message translates to:
  /// **'The AI service\'s reply could not be read. This URL may not be an OpenAI-compatible API.'**
  String get aiErrorBadResponse;

  /// The DPIP MCP server could not be reached
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the DPIP data server. Try again later.'**
  String get aiErrorToolsUnavailable;

  /// The model kept calling tools past the per-question limit
  ///
  /// In en, this message translates to:
  /// **'The AI looked up data too many times without an answer. Try a more specific question.'**
  String get aiErrorTooManySteps;

  /// The AI service's own error text, untranslated; {detail} is e.g. "HTTP 401 · Invalid API key"
  ///
  /// In en, this message translates to:
  /// **'Service said: {detail}'**
  String aiErrorServiceSaid(String detail);

  /// Title of the page (and its row on the notification settings page) that chooses where the app takes the user's location from: GPS or a township set by hand.
  ///
  /// In en, this message translates to:
  /// **'Location and alert area'**
  String get locationModeTitle;

  /// Option: the location comes from the phone's GPS (the default).
  ///
  /// In en, this message translates to:
  /// **'Automatic (GPS)'**
  String get locationModeAuto;

  /// Explains the automatic option.
  ///
  /// In en, this message translates to:
  /// **'Your location and alert area follow your phone and update as you move. Recommended.'**
  String get locationModeAutoSubtitle;

  /// Option: the user picks one township and the app always uses it.
  ///
  /// In en, this message translates to:
  /// **'Set a township by hand'**
  String get locationModeManual;

  /// Explains the manual option.
  ///
  /// In en, this message translates to:
  /// **'Always uses the township you pick, and turns GPS off.'**
  String get locationModeManualSubtitle;

  /// Short status of a location set by hand; place is the township, e.g. "Taipei City Zhongzheng District".
  ///
  /// In en, this message translates to:
  /// **'Set by hand: {place}'**
  String locationModeManualSummary(String place);

  /// Warning shown while the location is set by hand; place is the township.
  ///
  /// In en, this message translates to:
  /// **'Set by hand. Your location and every alert are fixed to {place}, and GPS is off. When you are not there, you may miss emergency alerts for where you are.'**
  String locationModeManualBanner(String place);

  /// Button that returns to the GPS location.
  ///
  /// In en, this message translates to:
  /// **'Switch back to automatic (GPS)'**
  String get locationModeSwitchToAuto;

  /// Row that picks a different township while the location is set by hand.
  ///
  /// In en, this message translates to:
  /// **'Change township'**
  String get locationModeChangeTown;

  /// Title of the strong warning shown before setting the location by hand.
  ///
  /// In en, this message translates to:
  /// **'Don\'t set your location by hand unless you must'**
  String get locationModeWarningTitle;

  /// First point of the manual-location warning: GPS turns off and the location stops following the user.
  ///
  /// In en, this message translates to:
  /// **'GPS turns off, and your location no longer follows you'**
  String get locationModeWarningGpsOff;

  /// Second point: every alert, earthquake early warnings included, follows only the chosen township.
  ///
  /// In en, this message translates to:
  /// **'Every alert — earthquake early warnings included — goes only to the township you pick'**
  String get locationModeWarningFixedTown;

  /// Third point: away from that township the user may miss emergency alerts for where they are.
  ///
  /// In en, this message translates to:
  /// **'Away from that township, you may miss emergency alerts for where you are'**
  String get locationModeWarningMayMiss;

  /// Closing line of the warning: keep automatic unless the phone cannot be located.
  ///
  /// In en, this message translates to:
  /// **'Keep it automatic unless your phone cannot get a location.'**
  String get locationModeWarningHint;

  /// Checkbox the user must tick before the manual setting is allowed.
  ///
  /// In en, this message translates to:
  /// **'I understand I may miss emergency alerts for where I am'**
  String get locationModeWarningAcknowledge;

  /// Button that proceeds to set the location by hand after the warning.
  ///
  /// In en, this message translates to:
  /// **'Set by hand anyway'**
  String get locationModeWarningContinue;

  /// Button that dismisses the warning and keeps the GPS location.
  ///
  /// In en, this message translates to:
  /// **'Keep automatic'**
  String get locationModeKeepAuto;

  /// Title of the township picker for a location set by hand.
  ///
  /// In en, this message translates to:
  /// **'Choose a township'**
  String get locationModePickTownTitle;

  /// Confirmation after returning to the GPS location.
  ///
  /// In en, this message translates to:
  /// **'Back to automatic — locating with GPS'**
  String get locationModeSwitchedToAuto;

  /// Tappable hint under the place name on the home screen while the location is set by hand.
  ///
  /// In en, this message translates to:
  /// **'Location set by hand — tap to switch back to automatic'**
  String get homeManualLocationHint;

  /// Tooltip of the close button on the More page's warning that the location is set by hand; the warning comes back after days.
  ///
  /// In en, this message translates to:
  /// **'Dismiss for {days} days'**
  String locationModeWarningDismiss(int days);

  /// Screen-reader label of the yellow exclamation mark on the notification settings row while the location is set by hand.
  ///
  /// In en, this message translates to:
  /// **'Location set by hand'**
  String get locationModeManualBadge;

  /// Hazard label of an event card: earthquake
  ///
  /// In en, this message translates to:
  /// **'Earthquake'**
  String get eventHazardEarthquake;

  /// Hazard label of an event card: tsunami
  ///
  /// In en, this message translates to:
  /// **'Tsunami'**
  String get eventHazardTsunami;

  /// Hazard label of an event card: strong or damaging wind
  ///
  /// In en, this message translates to:
  /// **'Strong wind'**
  String get eventHazardWind;

  /// Hazard label of an event card: heavy rain advisories and short-duration downpours
  ///
  /// In en, this message translates to:
  /// **'Heavy rain'**
  String get eventHazardHeavyRain;

  /// Hazard label of an event card: flooding reported by a flood sensor
  ///
  /// In en, this message translates to:
  /// **'Flooding'**
  String get eventHazardFlood;

  /// Hazard label of an event card: a river rising toward its alert stage
  ///
  /// In en, this message translates to:
  /// **'River rise'**
  String get eventHazardRiverRise;

  /// Hazard label of an event card: water released from a reservoir
  ///
  /// In en, this message translates to:
  /// **'Dam release'**
  String get eventHazardDamRelease;

  /// Hazard label of an event card: high sea waves at the coast
  ///
  /// In en, this message translates to:
  /// **'High waves'**
  String get eventHazardSwell;

  /// Hazard label of an event card: debris flow (mudslide) alert
  ///
  /// In en, this message translates to:
  /// **'Debris flow'**
  String get eventHazardDebrisFlow;

  /// Hazard label of an event card: a lake dammed by a landslide
  ///
  /// In en, this message translates to:
  /// **'Landslide dam'**
  String get eventHazardLandslideDam;

  /// Hazard label of an event card: thunderstorm or lightning
  ///
  /// In en, this message translates to:
  /// **'Thunderstorm'**
  String get eventHazardThunderstorm;

  /// Hazard label of an event card: low visibility in fog
  ///
  /// In en, this message translates to:
  /// **'Dense fog'**
  String get eventHazardFog;

  /// Hazard label of an event card: a road closed or reopened
  ///
  /// In en, this message translates to:
  /// **'Road closure'**
  String get eventHazardRoadClosure;

  /// Hazard label of an event card: a manual announcement, not a hazard
  ///
  /// In en, this message translates to:
  /// **'Announcement'**
  String get eventHazardAnnouncement;

  /// Hazard label of an event card: work and school closures, not a hazard
  ///
  /// In en, this message translates to:
  /// **'Work & school closure'**
  String get eventHazardClosure;

  /// Hazard label for an event card whose hazard this version does not know
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get eventHazardOther;

  /// Status pill of an event card whose latest report is a cancellation by the issuer
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get eventStatusCancelled;

  /// Status pill of an event card in force with no end time yet (e.g. a tsunami warning before it is lifted)
  ///
  /// In en, this message translates to:
  /// **'No end time yet'**
  String get eventStatusOpenEnded;

  /// Status pill of an event card in force until a known end time
  ///
  /// In en, this message translates to:
  /// **'In effect'**
  String get eventStatusActive;

  /// Status pill of an event card past its end time
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get eventStatusEnded;

  /// Which report of an event card this is, e.g. 'Report 3'
  ///
  /// In en, this message translates to:
  /// **'Report {serial}'**
  String eventReportSerial(int serial);

  /// Kind of an event report: the first report
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get eventReportKindIssue;

  /// Kind of an event report: a later report
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get eventReportKindUpdate;

  /// Tag on an event report that was corrected after it was issued (by its source or by hand); the report shows the corrected content
  ///
  /// In en, this message translates to:
  /// **'Corrected'**
  String get eventReportKindCorrect;

  /// Kind of an event report: the issuer withdrew the event
  ///
  /// In en, this message translates to:
  /// **'Cancellation'**
  String get eventReportKindCancel;

  /// Kind of an event report this version does not recognise
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get eventReportKindUnknown;

  /// App bar title of the event detail page
  ///
  /// In en, this message translates to:
  /// **'Event details'**
  String get eventDetailTitle;

  /// Section header above every report of an event card, newest first
  ///
  /// In en, this message translates to:
  /// **'All reports'**
  String get eventDetailReports;

  /// When an event report ends; {time} is a date and time, or the 'not yet set' word
  ///
  /// In en, this message translates to:
  /// **'Ends: {time}'**
  String eventDetailEnds(String time);

  /// Fills {time} in eventDetailEnds when the end time is not known yet
  ///
  /// In en, this message translates to:
  /// **'not yet set'**
  String get eventDetailEndsUndetermined;

  /// Button that shows a translated event report in its original Traditional Chinese
  ///
  /// In en, this message translates to:
  /// **'Show original'**
  String get eventDetailShowOriginal;

  /// Button that switches an event report back from its original text to the translation
  ///
  /// In en, this message translates to:
  /// **'Show translation'**
  String get eventDetailShowTranslation;

  /// Expands a long list on the event detail page; count is how many lines it has in all.
  ///
  /// In en, this message translates to:
  /// **'Show all ({count})'**
  String eventDetailShowAll(int count);

  /// Collapses an expanded list on the event detail page back to its first lines.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get eventDetailShowLess;

  /// Title of the card-level block with the newest EEW estimate on the event detail page.
  ///
  /// In en, this message translates to:
  /// **'Latest estimate'**
  String get eventDetailEewLatest;

  /// Title of the list of townships and their seismic intensity on the event detail page.
  ///
  /// In en, this message translates to:
  /// **'Intensity by area'**
  String get eventDetailIntensityByArea;

  /// Title of the list of seismic stations that did not report on the event detail page.
  ///
  /// In en, this message translates to:
  /// **'Stations not reporting'**
  String get eventDetailMissingStations;

  /// Title of the list of tsunami wave height and arrival time per coastal area.
  ///
  /// In en, this message translates to:
  /// **'Forecast by area'**
  String get eventDetailTsunamiByArea;

  /// Title of the list of tsunami heights actually measured at stations.
  ///
  /// In en, this message translates to:
  /// **'Observed'**
  String get eventDetailTsunamiObserved;

  /// Title of the list of places a weather or disaster alert covers.
  ///
  /// In en, this message translates to:
  /// **'Affected areas'**
  String get eventDetailAffectedAreas;

  /// Title of the list of weather stations and their readings on the event detail page.
  ///
  /// In en, this message translates to:
  /// **'Stations'**
  String get eventDetailStations;

  /// Label before an earthquake's magnitude on an event report
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get eventFactMagnitude;

  /// Label before an earthquake's depth on an event report
  ///
  /// In en, this message translates to:
  /// **'Depth'**
  String get eventFactDepth;

  /// Label before an earthquake's maximum seismic intensity on an event report
  ///
  /// In en, this message translates to:
  /// **'Max intensity'**
  String get eventFactMaxIntensity;

  /// Label before an earthquake's epicentre place name on an event report
  ///
  /// In en, this message translates to:
  /// **'Epicenter'**
  String get eventFactEpicenter;

  /// Label before an earthquake's origin time on an event report
  ///
  /// In en, this message translates to:
  /// **'Origin time'**
  String get eventFactOriginTime;

  /// Label before the source's own report number (e.g. #2) on an event report
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get eventFactSerial;

  /// Label before a tsunami's wave height on an event report
  ///
  /// In en, this message translates to:
  /// **'Wave height'**
  String get eventFactWaveHeight;

  /// Label before a tsunami's arrival time on an event report
  ///
  /// In en, this message translates to:
  /// **'Arrival'**
  String get eventFactArrivalTime;

  /// Label before the highest one-hour rainfall on an event report
  ///
  /// In en, this message translates to:
  /// **'Hourly rain'**
  String get eventFactRainfall;

  /// Label before the highest mean wind speed on an event report
  ///
  /// In en, this message translates to:
  /// **'Wind speed'**
  String get eventFactWindSpeed;

  /// Label before the highest gust speed on an event report
  ///
  /// In en, this message translates to:
  /// **'Gust'**
  String get eventFactGust;

  /// Label before the lowest visibility on an event report
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get eventFactVisibility;

  /// Label before a river's water level on an event report
  ///
  /// In en, this message translates to:
  /// **'Water level'**
  String get eventFactWaterLevel;

  /// Label before the alert stage a river has crossed on an event report
  ///
  /// In en, this message translates to:
  /// **'Alert level'**
  String get eventFactWarningLevel;

  /// Label before the number of lightning strikes on an event report
  ///
  /// In en, this message translates to:
  /// **'Lightning strikes'**
  String get eventFactLightningStrikes;

  /// Label before the name of a closed road on an event report
  ///
  /// In en, this message translates to:
  /// **'Road'**
  String get eventFactRoad;

  /// Label before a place name on an event report
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get eventFactLocation;

  /// Label before a sensor station name on an event report
  ///
  /// In en, this message translates to:
  /// **'Station'**
  String get eventFactStation;

  /// Small tag on an event row whose text is shown in the original (Taiwan Traditional Chinese) because its translation into the reader's language is not done yet.
  ///
  /// In en, this message translates to:
  /// **'Not translated'**
  String get eventUntranslatedTag;

  /// Notice on an event report shown in the original Chinese because its translation into the reader's language is not done yet.
  ///
  /// In en, this message translates to:
  /// **'This hasn\'t been translated into your language yet, so it\'s shown in the original Chinese.'**
  String get eventUntranslatedNotice;

  /// Android notification channel name for the silent, ongoing earthquake early warning Live Update (Android 16) shown next to the ordinary alert
  ///
  /// In en, this message translates to:
  /// **'Live earthquake early warning'**
  String get liveUpdateChannelName;

  /// Android notification channel description for the earthquake early warning Live Update
  ///
  /// In en, this message translates to:
  /// **'Keeps the latest report and the countdown to the shaking in the status bar, silently.'**
  String get liveUpdateChannelDescription;

  /// Live Update title: the report is an alert-level (alert = 1) earthquake early warning, 緊急地震速報. Followed by the report number
  ///
  /// In en, this message translates to:
  /// **'Emergency earthquake alert'**
  String get liveUpdateKindWarning;

  /// Live Update title: the report is an ordinary (alert = 0) earthquake early warning, 地震速報. Followed by the report number
  ///
  /// In en, this message translates to:
  /// **'Earthquake early warning'**
  String get liveUpdateKindForecast;

  /// Live Update title: the issuing agency cancelled the warning, 取消報. Followed by the report number
  ///
  /// In en, this message translates to:
  /// **'Cancellation'**
  String get liveUpdateKindCancelled;

  /// Live Update title: number of the agency's last report for the event, e.g. #6(最終)
  ///
  /// In en, this message translates to:
  /// **'#{serial} (final)'**
  String liveUpdateSerialFinal(int serial);

  /// Live Update title: number of the report that cancelled the event, e.g. #2(取消)
  ///
  /// In en, this message translates to:
  /// **'#{serial} (cancelled)'**
  String liveUpdateSerialCancelled(int serial);

  /// Live Update header: short name of Taiwan's Central Weather Administration as the source of the report
  ///
  /// In en, this message translates to:
  /// **'CWA'**
  String get liveUpdateSourceCwa;

  /// Live Update header: TREM's epicentre is precise enough to use (confidence code 3–4)
  ///
  /// In en, this message translates to:
  /// **'Usable precision'**
  String get liveUpdatePrecisionUsable;

  /// Live Update header: TREM's epicentre has low precision (confidence code 1–2)
  ///
  /// In en, this message translates to:
  /// **'Low precision'**
  String get liveUpdatePrecisionLow;

  /// Live Update header: TREM gave no source parameters, so the epicentre is an assumed placeholder
  ///
  /// In en, this message translates to:
  /// **'Assumed epicentre'**
  String get liveUpdatePrecisionAssumed;

  /// Live Update text, in place of the epicentre: the report carries no estimated source parameters (magnitude 1.0 placeholder)
  ///
  /// In en, this message translates to:
  /// **'No source parameters estimated'**
  String get liveUpdateNoSourceParameters;

  /// Live Update text: the intensity at the user's location comes from real-time observation of their own township, not only the model; replaces 'Estimated at my location'
  ///
  /// In en, this message translates to:
  /// **'Here · live'**
  String get liveUpdateLocalRealtime;

  /// Live Update text: label before the highest estimated intensity anywhere
  ///
  /// In en, this message translates to:
  /// **'Max estimate'**
  String get liveUpdateMaxEstimate;

  /// Live Update status-bar chip once the countdown to the shaking has ended. Keep very short (about 7 characters)
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get liveUpdateArrived;

  /// Live Update status-bar chip for a cancelled warning. Keep very short (about 7 characters)
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get liveUpdateCancelledChip;

  /// Live Update status-bar chip when there is no arrival countdown because the report has no source parameters. Keep very short
  ///
  /// In en, this message translates to:
  /// **'N/A'**
  String get liveUpdateNotProvided;

  /// Live Update note on a cancelled TREM warning (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'The emergency earthquake alert just issued has been cancelled'**
  String get liveUpdateNoteCancelled;

  /// Live Update note on the last report of an alert-level TREM warning (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'Watch for further information.'**
  String get liveUpdateNoteFinal;

  /// Live Update note when TREM estimates intensity 6- (6弱) or higher anywhere (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'Special warning: severe shaking is expected. Protect yourself.'**
  String get liveUpdateNoteSevere;

  /// Live Update note on the first alert-level report of a TREM event (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'An emergency earthquake alert has been issued. Be alert for strong shaking.'**
  String get liveUpdateNoteFirstAlert;

  /// Live Update note when real-time observation (NSSPE) exceeds the model's estimate (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'Strong acceleration was detected, so the estimate is intensity {intensity}.'**
  String liveUpdateNoteNsspe(String intensity);

  /// Live Update note when the estimate comes straight from real-time data (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'Intensity estimated directly from real-time data.'**
  String get liveUpdateNoteDirect;

  /// Live Update note when TREM's epicentre is imprecise and there is no intensity estimate yet (trem-monitor's wording)
  ///
  /// In en, this message translates to:
  /// **'Only a few stations were used, so the epicentre may be imprecise.'**
  String get liveUpdateNoteLowPrecision;

  /// Live Update disclaimer on every TREM report
  ///
  /// In en, this message translates to:
  /// **'Final results are those published by the CWA'**
  String get liveUpdateDisclaimer;

  /// Written after an intensity level 0–4 or 7 (e.g. Chinese 4級). Empty where the language writes the bare number
  ///
  /// In en, this message translates to:
  /// **''**
  String get liveUpdateIntensityLevelSuffix;

  /// Written after 5 or 6 for the lower half of the level (5弱 = 5−)
  ///
  /// In en, this message translates to:
  /// **'−'**
  String get liveUpdateIntensityLowerSuffix;

  /// Written after 5 or 6 for the upper half of the level (5強 = 5+)
  ///
  /// In en, this message translates to:
  /// **'+'**
  String get liveUpdateIntensityUpperSuffix;

  /// Live Update on Android 17: label of the metric that counts down to the shaking (its value is the countdown, then 「抵達」/Arrived, 未提供 or 取消). Keep very short
  ///
  /// In en, this message translates to:
  /// **'Arrival'**
  String get liveUpdateArrivalLabel;

  /// Heading of the volume choices in a notification category sheet (Android)
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get notifyVolumeSection;

  /// One line on how the alarm volume and the notification volume differ on Android
  ///
  /// In en, this message translates to:
  /// **'Alarm volume usually still sounds when the phone is silenced or on vibrate. Notification volume follows the phone\'s notification volume and stays quiet when it is silenced.'**
  String get notifyVolumeExplain;

  /// A volume choice: Android's alarm volume
  ///
  /// In en, this message translates to:
  /// **'Alarm volume'**
  String get notifyVolumeChoiceAlarm;

  /// A volume choice: Android's notification volume
  ///
  /// In en, this message translates to:
  /// **'Notification volume'**
  String get notifyVolumeChoiceNotification;

  /// A volume choice: major alerts on the alarm volume and the rest on the notification volume
  ///
  /// In en, this message translates to:
  /// **'By alert level'**
  String get notifyVolumeChoiceByLevel;

  /// Explains notifyVolumeChoiceByLevel
  ///
  /// In en, this message translates to:
  /// **'Major alerts on the alarm volume, the rest on the notification volume'**
  String get notifyVolumeChoiceByLevelDetail;

  /// Marks the volume choice a category starts on
  ///
  /// In en, this message translates to:
  /// **'{volume} (default)'**
  String notifyVolumeChoiceDefault(String volume);

  /// A notification category row's subtitle: what it receives, then its volume
  ///
  /// In en, this message translates to:
  /// **'{option} · {volume}'**
  String notifyOptionWithVolume(String option, String volume);

  /// Label for dew point temperature on the expanded Home weather dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dew point'**
  String get homeDetailDewPoint;

  /// Label for 24-hour peak precipitation probability on the expanded Home weather dashboard.
  ///
  /// In en, this message translates to:
  /// **'Rain chance'**
  String get homeDetailRainChance;

  /// Rain-chance card header: the next 24 h's highest rain chance and average humidity.
  ///
  /// In en, this message translates to:
  /// **'Peak {pop}% · Avg humidity {humidity}%'**
  String homeDetailRainSummary(String pop, String humidity);

  /// Rain-chance card chip: the hour the rain chance peaks.
  ///
  /// In en, this message translates to:
  /// **'Rain peak {time}'**
  String homeDetailRainPeakTime(String time);

  /// Rain-chance card chip: the strongest wind in the next 24 h (direction, Beaufort level and speed, already formatted).
  ///
  /// In en, this message translates to:
  /// **'Strongest wind {wind}'**
  String homeDetailPeakWind(String wind);

  /// Rain-chance card chip: the feels-like temperature range over the next 24 h.
  ///
  /// In en, this message translates to:
  /// **'Feels like {min}°–{max}°'**
  String homeDetailFeelsLikeRange(String min, String max);

  /// Label for weather station elevation above sea level on the expanded Home weather dashboard.
  ///
  /// In en, this message translates to:
  /// **'Elevation'**
  String get homeDetailElevation;

  /// Beaufort wind force number without direction on the expanded Home weather dashboard.
  ///
  /// In en, this message translates to:
  /// **'Force {level}'**
  String homeDetailBeaufort(String level);

  /// Section header on the More page above the ExpTech account row.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get moreSectionAccount;

  /// Title of the ExpTech account page, and its row on the More page.
  ///
  /// In en, this message translates to:
  /// **'ExpTech account'**
  String get accountTitle;

  /// Under the account row when nobody is signed in.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get accountSignedOut;

  /// Main text of the account page when signed out: signing in is optional.
  ///
  /// In en, this message translates to:
  /// **'Signing in is optional. Earthquake alerts, weather and notifications all work without an account.'**
  String get accountOptional;

  /// Button that opens the sign-in page in a browser.
  ///
  /// In en, this message translates to:
  /// **'Sign in or sign up'**
  String get accountSignIn;

  /// The sign-in button while the browser page is open or being answered.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get accountSigningIn;

  /// Small text under the sign-in button: what happens next.
  ///
  /// In en, this message translates to:
  /// **'A browser opens. Enter your email and the code sent to it; there is no password. The first sign-in creates an account.'**
  String get accountSignInHint;

  /// The account id under the email address.
  ///
  /// In en, this message translates to:
  /// **'User ID {id}'**
  String accountUserId(String id);

  /// Row that opens the account page on the web.
  ///
  /// In en, this message translates to:
  /// **'Manage account'**
  String get accountManage;

  /// Row that opens the web page where the account is deleted.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get accountDelete;

  /// Second line of the delete-account row.
  ///
  /// In en, this message translates to:
  /// **'Opens the website, where the deletion is completed.'**
  String get accountDeleteHint;

  /// Button, and confirm button, that signs out.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// Title of the sign-out confirmation.
  ///
  /// In en, this message translates to:
  /// **'Sign out of your ExpTech account?'**
  String get accountSignOutTitle;

  /// Body of the sign-out confirmation.
  ///
  /// In en, this message translates to:
  /// **'The sign-in is removed from this phone and its access is revoked.'**
  String get accountSignOutBody;

  /// Snackbar: signed out on this phone, but the server could not be told.
  ///
  /// In en, this message translates to:
  /// **'Signed out on this phone, but the server could not be reached to revoke its access. You can delete the token named “DPIP” on the account page.'**
  String get accountSignOutNotRevoked;

  /// The sign-in server could not be reached.
  ///
  /// In en, this message translates to:
  /// **'The sign-in server could not be reached. Check the network and try again.'**
  String get accountErrorNetwork;

  /// The sign-in server answered with an error.
  ///
  /// In en, this message translates to:
  /// **'The sign-in server has a problem. Please try again later.'**
  String get accountErrorServer;

  /// The sign-in came back refused or invalid.
  ///
  /// In en, this message translates to:
  /// **'The sign-in did not complete. Please try again.'**
  String get accountErrorRejected;

  /// The account holds the most API tokens the server allows. Token is the name used on the web page.
  ///
  /// In en, this message translates to:
  /// **'This account has reached its API token limit. Delete one you no longer use on the account page, then sign in again.'**
  String get accountErrorTooManyTokens;

  /// No browser could show the sign-in page.
  ///
  /// In en, this message translates to:
  /// **'No browser could be opened.'**
  String get accountErrorNoBrowser;

  /// The phone refused to store the sign-in securely.
  ///
  /// In en, this message translates to:
  /// **'This phone could not store the sign-in securely, so you are not signed in.'**
  String get accountErrorStorage;

  /// The server no longer accepts this sign-in.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in is no longer valid. Please sign in again.'**
  String get accountErrorExpired;

  /// Map event banner subtitle when the event card covers no township or polygon
  ///
  /// In en, this message translates to:
  /// **'This event has no area to mark'**
  String get mapEventNoArea;

  /// Map event banner subtitle when the event card's area could not be fetched
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this event\'s area'**
  String get mapEventAreaFailed;

  /// Title of the More tab's year-in-review banner, with the year it reviews
  ///
  /// In en, this message translates to:
  /// **'Your {year} in Review'**
  String yearReviewTitle(int year);

  /// Subtitle of the More tab's year-in-review banner
  ///
  /// In en, this message translates to:
  /// **'See the year you spent with DPIP'**
  String get yearReviewBannerSubtitle;

  /// Tooltip of the close button on the year-in-review story
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get yearReviewClose;

  /// First card of the year-in-review story: the year being reviewed
  ///
  /// In en, this message translates to:
  /// **'Your {year} in review'**
  String yearReviewIntroHeadline(int year);

  /// First card of the year-in-review story: one line about what the year held
  ///
  /// In en, this message translates to:
  /// **'A year of earthquakes, weather and everything DPIP watched with you.'**
  String get yearReviewIntroBody;

  /// Hint on the first card: tap to move to the next card
  ///
  /// In en, this message translates to:
  /// **'Tap to continue'**
  String get yearReviewTapHint;

  /// Footer of the first card: the numbers were computed on this device and never uploaded
  ///
  /// In en, this message translates to:
  /// **'Your local data is never uploaded to a server.'**
  String get yearReviewPrivacyNote;

  /// Usage card: title
  ///
  /// In en, this message translates to:
  /// **'How you used the app'**
  String get yearReviewUsageTitle;

  /// Usage card: empty state when the device has no usage history at all
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet — see you next year.'**
  String get yearReviewUsageEmpty;

  /// Usage card: empty state when recording has started but this year has no opens
  ///
  /// In en, this message translates to:
  /// **'Recording since {date} — see you next year.'**
  String yearReviewUsageEmptyDate(String date);

  /// Usage card: caption under the number of times the app was opened
  ///
  /// In en, this message translates to:
  /// **'App opens'**
  String get yearReviewUsageOpens;

  /// Usage card: days the app was opened at least once
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get yearReviewUsageActiveDays;

  /// Usage card: minutes spent in the app
  ///
  /// In en, this message translates to:
  /// **'Time in the app'**
  String get yearReviewUsageMinutes;

  /// Usage card: the hour of the day the app was opened most often
  ///
  /// In en, this message translates to:
  /// **'Busiest hour'**
  String get yearReviewUsageBusiestHour;

  /// An hour of the day as a clock time, e.g. 9:00
  ///
  /// In en, this message translates to:
  /// **'{hour}:00'**
  String yearReviewUsageHour(int hour);

  /// Usage card: the screen that was opened most often
  ///
  /// In en, this message translates to:
  /// **'Most opened screen'**
  String get yearReviewUsageTopScreen;

  /// A number of days, used on its own
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String yearReviewDays(int count);

  /// A number of minutes, used on its own
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String yearReviewMinutes(int count);

  /// GPS card: title
  ///
  /// In en, this message translates to:
  /// **'Where you went'**
  String get yearReviewTrackTitle;

  /// GPS card: empty state when no movement track was recorded
  ///
  /// In en, this message translates to:
  /// **'Your track is recorded once background location is on.'**
  String get yearReviewTrackEmpty;

  /// GPS card: caption under the distance in kilometres
  ///
  /// In en, this message translates to:
  /// **'Distance (km)'**
  String get yearReviewTrackKmLabel;

  /// GPS card: the distance compared with one lap around Taiwan (~1,200 km)
  ///
  /// In en, this message translates to:
  /// **'{laps} laps around Taiwan'**
  String yearReviewTrackLoop(String laps);

  /// GPS card: distinct ~1 km grid cells visited
  ///
  /// In en, this message translates to:
  /// **'Places visited'**
  String get yearReviewTrackPlaces;

  /// A number of places, used on its own
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 place} other{{count} places}}'**
  String yearReviewPlaces(int count);

  /// GPS card: recorded location fixes
  ///
  /// In en, this message translates to:
  /// **'Location fixes'**
  String get yearReviewTrackFixes;

  /// A number of location fixes, used on its own
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 fix} other{{count} fixes}}'**
  String yearReviewFixes(int count);

  /// GPS card: the month with the most distance travelled
  ///
  /// In en, this message translates to:
  /// **'Busiest month'**
  String get yearReviewTrackBusiestMonth;

  /// A month of the year, e.g. 3 for March
  ///
  /// In en, this message translates to:
  /// **'Month {month}'**
  String yearReviewTrackMonth(int month);

  /// GPS card: the northernmost point visited
  ///
  /// In en, this message translates to:
  /// **'Northernmost'**
  String get yearReviewTrackNorth;

  /// GPS card: the southernmost point visited
  ///
  /// In en, this message translates to:
  /// **'Southernmost'**
  String get yearReviewTrackSouth;

  /// GPS card: the easternmost point visited
  ///
  /// In en, this message translates to:
  /// **'Easternmost'**
  String get yearReviewTrackEast;

  /// GPS card: the westernmost point visited
  ///
  /// In en, this message translates to:
  /// **'Westernmost'**
  String get yearReviewTrackWest;

  /// A coordinate, latitude then longitude
  ///
  /// In en, this message translates to:
  /// **'{lat}°N {lng}°E'**
  String yearReviewCoordinate(String lat, String lng);

  /// Earthquake card: title
  ///
  /// In en, this message translates to:
  /// **'Felt earthquakes'**
  String get yearReviewQuakesTitle;

  /// Earthquake card: empty state when the user's city is not known
  ///
  /// In en, this message translates to:
  /// **'Set your location to see this.'**
  String get yearReviewQuakesEmpty;

  /// Earthquake card: caption under the number of felt earthquakes
  ///
  /// In en, this message translates to:
  /// **'Times at intensity 1 or above'**
  String get yearReviewQuakesFelt;

  /// Earthquake card: the city felt no earthquake this year
  ///
  /// In en, this message translates to:
  /// **'No felt earthquakes this year'**
  String get yearReviewQuakesNone;

  /// Earthquake card: the highest intensity the city felt
  ///
  /// In en, this message translates to:
  /// **'Strongest intensity'**
  String get yearReviewQuakesMaxIntensity;

  /// Earthquake card: the strongest of the year's earthquakes
  ///
  /// In en, this message translates to:
  /// **'The strongest one'**
  String get yearReviewQuakesStrongest;

  /// Earthquake card: the strongest earthquake's magnitude
  ///
  /// In en, this message translates to:
  /// **'Magnitude'**
  String get yearReviewQuakesMagnitudeLabel;

  /// Earthquake card: the city the felt count was computed for
  ///
  /// In en, this message translates to:
  /// **'Counted for {city}'**
  String yearReviewQuakesCity(String city);

  /// Last card: all the headline numbers together
  ///
  /// In en, this message translates to:
  /// **'Your {year} with DPIP'**
  String yearReviewSummaryTitle(int year);

  /// Last card: number of app opens
  ///
  /// In en, this message translates to:
  /// **'App opens'**
  String get yearReviewSummaryOpens;

  /// Last card: distance travelled
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get yearReviewSummaryDistance;

  /// Last card: number of felt earthquakes
  ///
  /// In en, this message translates to:
  /// **'Felt earthquakes'**
  String get yearReviewSummaryQuakes;

  /// Last card: stands in for a number the device has no data for
  ///
  /// In en, this message translates to:
  /// **'No data yet'**
  String get yearReviewSummaryNoData;

  /// A number of times something happened, used on its own
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 time} other{{count} times}}'**
  String yearReviewCount(int count);

  /// A distance in kilometres with its unit
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String yearReviewTrackKm(String km);

  /// Last card: button that exports the card as an image and opens the share sheet
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get yearReviewShare;

  /// Snackbar when exporting or sharing the year-in-review card failed
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t share. Please try again.'**
  String get yearReviewShareFailed;

  /// Text shared alongside the year-in-review image
  ///
  /// In en, this message translates to:
  /// **'My {year} in review'**
  String yearReviewShareSubject(int year);

  /// Places card: title — the townships the year was spent in
  ///
  /// In en, this message translates to:
  /// **'Where you stayed'**
  String get yearReviewPlacesTitle;

  /// Places card and last card: caption of the number of townships visited
  ///
  /// In en, this message translates to:
  /// **'Townships visited'**
  String get yearReviewPlacesTowns;

  /// Places card: header above the five longest stays
  ///
  /// In en, this message translates to:
  /// **'Longest stays'**
  String get yearReviewPlacesTopTitle;

  /// Places card: hours spent in one township
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String yearReviewPlacesHours(String hours);

  /// Places card: one township row, township then county
  ///
  /// In en, this message translates to:
  /// **'{town} ({city})'**
  String yearReviewPlacesRow(String town, String city);

  /// Places card: the township with the most small-hours time
  ///
  /// In en, this message translates to:
  /// **'Most nights'**
  String get yearReviewPlacesOvernight;

  /// Places card: empty state when no movement track was recorded
  ///
  /// In en, this message translates to:
  /// **'Your stops are recorded once background location is on.'**
  String get yearReviewPlacesEmpty;

  /// Weather card: title
  ///
  /// In en, this message translates to:
  /// **'Your local weather'**
  String get yearReviewWeatherTitle;

  /// Weather card: the year's highest temperature
  ///
  /// In en, this message translates to:
  /// **'Hottest'**
  String get yearReviewWeatherHottest;

  /// Weather card: the year's lowest temperature
  ///
  /// In en, this message translates to:
  /// **'Coldest'**
  String get yearReviewWeatherColdest;

  /// Weather card: the wettest hour, in millimetres
  ///
  /// In en, this message translates to:
  /// **'Wettest hour (mm)'**
  String get yearReviewWeatherWettest;

  /// Weather card: days with at least one observation
  ///
  /// In en, this message translates to:
  /// **'Days recorded'**
  String get yearReviewWeatherDays;

  /// Weather card: empty state when nothing has ever been recorded
  ///
  /// In en, this message translates to:
  /// **'No weather recorded yet'**
  String get yearReviewWeatherEmpty;

  /// Weather card: empty state for a year with no rows, given the day recording began
  ///
  /// In en, this message translates to:
  /// **'Recording since {date} — see you next year.'**
  String yearReviewWeatherEmptyDate(String date);

  /// Earthquake-by-month card: title
  ///
  /// In en, this message translates to:
  /// **'Felt earthquakes by month'**
  String get yearReviewQuakeMonthsTitle;

  /// Earthquake-by-month card: header above the monthly bars
  ///
  /// In en, this message translates to:
  /// **'Count per month'**
  String get yearReviewQuakeMonthsByMonth;

  /// Earthquake-by-month card: header above the intensity chips
  ///
  /// In en, this message translates to:
  /// **'By intensity'**
  String get yearReviewQuakeDistribution;

  /// Earthquake-by-month card: header above the most recent felt earthquake
  ///
  /// In en, this message translates to:
  /// **'Most recent'**
  String get yearReviewQuakeLatest;

  /// A month of the year as a chart label, 1 to 12
  ///
  /// In en, this message translates to:
  /// **'{month}'**
  String yearReviewMonthNumber(int month);

  /// Title of the sheet for choosing which year-in-review picture to share
  ///
  /// In en, this message translates to:
  /// **'Choose a picture'**
  String get yearReviewPictureTitle;

  /// Picture choice: every section of the year on one picture
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get yearReviewPictureSummary;

  /// Picture choice: app opens by hour of the day
  ///
  /// In en, this message translates to:
  /// **'App use'**
  String get yearReviewPictureUsage;

  /// Picture choice: map of the townships visited
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get yearReviewPicturePlaces;

  /// Picture choice: one month's movement drawn on a map
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get yearReviewPictureTrack;

  /// Privacy note under the movement picture, before it is shared
  ///
  /// In en, this message translates to:
  /// **'This picture draws roughly where you went in month {month}, to about 1 km. People who see it may work out where you usually are.'**
  String yearReviewPictureTrackNote(int month);

  /// Shown in place of a picture that could not be drawn
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the picture. Please try again.'**
  String get yearReviewPictureFailed;

  /// One line under the summary picture, saying what it shows
  ///
  /// In en, this message translates to:
  /// **'Your whole year on one picture'**
  String get yearReviewPictureSummaryCaption;

  /// One line under the usage picture, saying what it shows
  ///
  /// In en, this message translates to:
  /// **'The hours you open DPIP'**
  String get yearReviewPictureUsageCaption;

  /// One line under the places picture, saying what it shows
  ///
  /// In en, this message translates to:
  /// **'The townships you went to, on the map'**
  String get yearReviewPicturePlacesCaption;

  /// No description provided for @yearReviewTaiwanQuakesTitle.
  ///
  /// In en, this message translates to:
  /// **'Earthquakes in Taiwan this year'**
  String get yearReviewTaiwanQuakesTitle;

  /// No description provided for @yearReviewTaiwanQuakesCount.
  ///
  /// In en, this message translates to:
  /// **'Earthquakes of magnitude 4.0 or higher'**
  String get yearReviewTaiwanQuakesCount;

  /// No description provided for @yearReviewTaiwanQuakesLegend.
  ///
  /// In en, this message translates to:
  /// **'Counties show the strongest intensity they felt this year. ✕ marks an epicenter: the stronger the quake, the larger.'**
  String get yearReviewTaiwanQuakesLegend;

  /// No description provided for @yearReviewTaiwanQuakesByMonth.
  ///
  /// In en, this message translates to:
  /// **'Magnitude 4.0+ earthquakes by month'**
  String get yearReviewTaiwanQuakesByMonth;

  /// No description provided for @yearReviewTaiwanQuakesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nationwide earthquake data is unavailable'**
  String get yearReviewTaiwanQuakesEmpty;

  /// No description provided for @yearReviewTaiwanQuakesNone.
  ///
  /// In en, this message translates to:
  /// **'No magnitude 4.0 or higher earthquakes this year'**
  String get yearReviewTaiwanQuakesNone;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'en',
    'fil',
    'id',
    'ja',
    'ko',
    'th',
    'vi',
    'yue',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script+country codes are specified.
  switch (locale.toString()) {
    case 'zh_Hant_HK':
      return AppLocalizationsZhHantHk();
  }

  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hans':
            return AppLocalizationsZhHans();
        }
        break;
      }
  }

  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fil':
      return AppLocalizationsFil();
    case 'id':
      return AppLocalizationsId();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'th':
      return AppLocalizationsTh();
    case 'vi':
      return AppLocalizationsVi();
    case 'yue':
      return AppLocalizationsYue();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
