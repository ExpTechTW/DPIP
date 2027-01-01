// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '$lat°N';
  }

  @override
  String get onboardingSkipBody =>
      'Without location and notifications, DPIP can\'t alert you to earthquakes and disasters near you in real time. You can still grant them later in Settings.';

  @override
  String get rainInterval24h => '24 h';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return 'Heavy rain likely to stop in $minutes minutes';
  }

  @override
  String get mapTimelineObserved => 'Observed';

  @override
  String get mapTimelineScrubPaused =>
      'Frame updates paused because you\'re scrubbing too fast. Slow down to resume.';

  @override
  String get regionSelectTitle => 'Select a region';

  @override
  String get skyTimeNoon => 'Noon';

  @override
  String get radarCountyOutlineSubtitle =>
      'Keeps county borders legible under the radar echo.';

  @override
  String get mapLayerSatelliteB03 => 'Himawari Red (B03)';

  @override
  String get reportFilterIntensity => 'Intensity';

  @override
  String get mapLayerLightning => 'Lightning';

  @override
  String get restroomTypeMale => 'Male';

  @override
  String get meshtasticLastReceived => 'Last received';

  @override
  String get reportDetailSortByCounty => 'Sort by county';

  @override
  String get onboardingPermUnusedApp => 'Keep app active';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android pauses apps you haven\'t opened in a while and revokes their permissions — which stops disaster alerts reaching your area.';

  @override
  String get onboardingPermBackgroundExec => 'Background activity';

  @override
  String get onboardingPermBackgroundExecDesc =>
      'Without this the app is never woken to report where you are.';

  @override
  String get onboardingPermVendorPower => 'Manufacturer battery settings';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand stops background work for apps you have not opened recently. The app cannot detect or change this — please allow it by hand.';
  }

  @override
  String get homeRainTrendScattered => 'Light showers possible';

  @override
  String get meshtasticUptime => 'Uptime';

  @override
  String get weatherRankingTempExtremes => 'Daily extremes';

  @override
  String get themeLight => 'Light';

  @override
  String get mapTerrainReliefHint =>
      'Show shaded terrain relief on the base map';

  @override
  String get meshtasticEmptyMessage => '(empty message)';

  @override
  String get moreSectionRegion => 'Region';

  @override
  String get mapLayerSatellite => 'Himawari Infrared (B13)';

  @override
  String get aedHoursSaturday => 'Saturday hours';

  @override
  String get moonPhaseNew => 'New moon';

  @override
  String get notifySectionEew => 'Earthquake early warning';

  @override
  String get mapResetNorth => 'Reset north';

  @override
  String get rainInterval2d => '2 d';

  @override
  String get mapTownLabelsHint => 'Show township names when zoomed in';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get notifyOptTsunamiWarning => 'Tsunami warnings only';

  @override
  String get mapLayerSatelliteBtdFog => 'Himawari Night Fog';

  @override
  String get moreSectionAdvanced => 'Advanced';

  @override
  String get moreSectionMesh => 'Mesh network';

  @override
  String get weatherRankingExtremeRange => 'Diurnal range';

  @override
  String get permissionsTitle => 'Permission check';

  @override
  String get permissionsAttention => 'Permissions need attention';

  @override
  String get permissionsBody =>
      'DPIP needs these permissions to alert you in time. A missing one is the usual reason an alert never arrived.';

  @override
  String get notifySettingsMenu => 'Notification settings';

  @override
  String mapAppDefault(String app) {
    return '$app (default)';
  }

  @override
  String get trendRange24h => '24h';

  @override
  String get mapLayerStyleJmaTooltip =>
      'Grayscale base, tinted below −40 °C to highlight cloud-top height';

  @override
  String get mapLayerRain => 'Rainfall';

  @override
  String get mapLayerQpesums => '1h Rain Forecast';

  @override
  String get mapOverlaySectionMap => 'Map';

  @override
  String get mapTerrainRelief => 'Terrain relief';

  @override
  String get mapLegendCollapse => 'Hide legend';

  @override
  String get updateAvailableTitle => 'Update available';

  @override
  String updateAvailableBody(String version) {
    return 'Version $version is out.';
  }

  @override
  String get updateAvailableStoreBody =>
      'A new update is available in the store.';

  @override
  String get updateSkip => 'Skip this one';

  @override
  String get updateViewChangelog => 'View changes';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play Store';

  @override
  String get updateDownload => 'Download';

  @override
  String get updateNow => 'Update now';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String get changelogShowSnapshots => 'Show snapshots';

  @override
  String get changelogTitle => 'Changelog';

  @override
  String get reportFilterOrderDesc => 'Descending';

  @override
  String get meshtasticExcludeMqttSubtitle =>
      'Nodes bridged over the internet, not heard by radio';

  @override
  String get reportFilterIntensityInfoTitle => 'Intensity scales';

  @override
  String get mapLayerTyphoon => 'Typhoon';

  @override
  String get radarOverlayMenuTooltip => 'Radar overlay options';

  @override
  String get meshtasticNodes => 'Nodes';

  @override
  String get meshtasticSend => 'Send';

  @override
  String get typhoonOverlayStormL7Tooltip =>
      'Level-7 wind field + average circle (purple)';

  @override
  String get aedType => 'Type';

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get typhoonLegendCircle25 => 'Storm circle (L10)';

  @override
  String get sponsorTitle => 'Support DPIP';

  @override
  String get mapNavSatellite => 'Satellite';

  @override
  String homeRainTrendUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String get onboardingNext => 'Next';

  @override
  String get weatherRankingMergeTown => 'Township';

  @override
  String get mapLayerMonitor => 'Seismic Monitor';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP Threads';

  @override
  String get moreInstagram => 'DPIP Instagram';

  @override
  String get moreFacebook => 'DPIP Facebook';

  @override
  String get sponsorSubscriptions => 'Subscriptions';

  @override
  String typhoonValueLon(String lon) {
    return '$lon°E';
  }

  @override
  String get skyTime => 'Sky time';

  @override
  String get weatherModeCloudy => 'Cloudy';

  @override
  String get skyTimeDusk => 'Dusk';

  @override
  String get meshtasticFirmware => 'Firmware';

  @override
  String get reportFilterDateEndNote => 'End day: through 24:00 (Taipei)';

  @override
  String get reportFilterSortMagnitude => 'Magnitude';

  @override
  String get meshtasticSilent => 'Silent';

  @override
  String get mapLayerCategoryEarthquake => 'Earthquakes & tsunami';

  @override
  String get mapLayerSatelliteB12 => 'Himawari Ozone (B12)';

  @override
  String get restroomCategoryOther => 'Other';

  @override
  String homeForecastHighLow(String high, String low) {
    return 'High $high°C · Low $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => 'Open settings';

  @override
  String get mapLegendExpand => 'Legend';

  @override
  String get monitorIntensityRanking => 'Intensity ranking';

  @override
  String get eewNone => 'No active earthquake early warning';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => 'Tsunami advisories and warnings';

  @override
  String get meshtasticLayerOptions => 'Node options';

  @override
  String get onboardingAgreeContinue => 'Agree and continue';

  @override
  String get commonRetry => 'Retry';

  @override
  String get meshtasticNodeId => 'Node ID';

  @override
  String reportDetailNumbered(String number) {
    return 'No. $number Significant Earthquake';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => 'With average circle';

  @override
  String get disasterMapOverlayRestroomTooltip => 'Show public restrooms';

  @override
  String get weatherRankingTitle => 'Observation rankings';

  @override
  String get homeRainTrendHeavySustained =>
      'Heavy rain continuing for the next hour';

  @override
  String get notifySectionTsunami => 'Tsunami';

  @override
  String get restroomCategoryPark => 'Park';

  @override
  String get moreLinkOpenFailed => 'Couldn\'t open the link';

  @override
  String get themeDark => 'Dark';

  @override
  String get sponsorRestore => 'Restore purchases';

  @override
  String get meshtasticChannelWorking => 'Setting up the DPIP channel…';

  @override
  String get meshtasticRegionSwitch => 'Switch to TW';

  @override
  String get meshtasticTraffic => 'Traffic';

  @override
  String get mapLayerStyleBdTooltip =>
      'Dvorak BD curve — the stepped grayscale for tropical-cyclone intensity analysis';

  @override
  String get disasterMapOverlayAedTooltip => 'Show AED locations';

  @override
  String get mapLayerHumidity => 'Humidity';

  @override
  String get mapLayerSatelliteTransparentNight =>
      'Night = transparent, the basemap shows';

  @override
  String get meshtasticScanning => 'Scanning…';

  @override
  String regionSelectFull(int max) {
    return 'You can save up to $max regions';
  }

  @override
  String get meshtasticNewMessages => 'NEW';

  @override
  String get meshtasticBatteryHistory => 'Battery history';

  @override
  String get meshtasticStatAvg => 'avg';

  @override
  String get meshtasticStatPeak => 'peak';

  @override
  String get meshtasticStatDrain => 'drain';

  @override
  String get meshtasticStatEta => 'lasts';

  @override
  String get meshtasticStatFull => 'full in';

  @override
  String get meshtasticStatTrend => 'trend';

  @override
  String get meshtasticStatCharging => 'charging';

  @override
  String get meshtasticStatStable => 'stable';

  @override
  String get meshtasticNodesTotal => 'Known';

  @override
  String get meshtasticNodesOnline => 'Online';

  @override
  String get meshtasticRx => 'Received';

  @override
  String get meshtasticTx => 'Sent';

  @override
  String get meshtasticNodesHistory => 'Node history';

  @override
  String get meshtasticTrafficHistory => 'Traffic history';

  @override
  String meshtasticEtaHours(int n) {
    return '~${n}h';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '~${n}d';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'Official website';

  @override
  String get navMore => 'More';

  @override
  String get meshtasticDpipChannel => 'DPIP channel';

  @override
  String get disasterMapOverlaySectionLayers => 'Layers';

  @override
  String get mapLayerSatelliteB05 => 'Himawari Near-Infrared (B05)';

  @override
  String get typhoonLabelNe => 'NE';

  @override
  String get meshtasticCopied => 'Message copied';

  @override
  String get reportListEmpty => 'No earthquake reports';

  @override
  String get reportListEnd => 'End of list';

  @override
  String get mapLayerSatelliteTruecolor => 'Himawari True Color';

  @override
  String get typhoonOverlaySectionExtra => 'Overlays';

  @override
  String get eewSWave => 'S-wave';

  @override
  String get meshtasticBusyTitle => 'Another app is using this radio';

  @override
  String get restroomCategoryCultural => 'Cultural';

  @override
  String get typhoonLabelWind => 'Max. sustained wind near centre';

  @override
  String get radarGlobalOutlineHint => 'Every country\'s outer frame';

  @override
  String get notifyEvacuation => 'Disaster information';

  @override
  String get typhoonLegendCircle15 => 'Gale circle (L7)';

  @override
  String get dataSectionAstronomy => 'Astronomy';

  @override
  String get homeRainTrendLightSustained =>
      'Light rain continuing for the next hour';

  @override
  String get commonError => 'Something went wrong';

  @override
  String get moonPhaseWaningCrescent => 'Waning crescent';

  @override
  String get meshtasticPower => 'Power';

  @override
  String get mapTimelineNow => 'Now';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => 'Report page';

  @override
  String get trendRange7d => '7d';

  @override
  String typhoonWarningAreas(String areas) {
    return 'Areas: $areas';
  }

  @override
  String get rainIntervalSection => 'Time window';

  @override
  String get notifyTitle => 'Notifications';

  @override
  String get meshtasticTxPower => 'TX power';

  @override
  String get restroomCategoryLabel => 'Category';

  @override
  String get sponsorRestoring => 'Restoring purchases…';

  @override
  String get sponsorIntro =>
      'DPIP is dedicated to real-time disaster-prevention information, with no ads or other revenue model. Your support helps us keep the servers running and keep developing.';

  @override
  String get typhoonLabelStormAvg => 'Avg. radius of Beaufort 10 winds';

  @override
  String get restroomCategoryCommercial => 'Commercial';

  @override
  String get aedRegion => 'Region';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return 'Light rain likely to stop in $minutes minutes';
  }

  @override
  String get reportDetailInfo => 'Details';

  @override
  String get mapNavWind => 'Wind';

  @override
  String get windForecastOverlayMenuTooltip => 'Wind forecast overlay options';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute min';
  }

  @override
  String get rainInterval6h => '6 h';

  @override
  String get restroomTypeUnspecified => 'Unspecified';

  @override
  String get typhoonOverlayProbabilityHint => 'Hides the forecast cone';

  @override
  String get mapLayerSatelliteGlobalOutline => 'Country border';

  @override
  String get mapNavTemperature => 'Temperature';

  @override
  String get typhoonLegendForecastPoint => 'Forecast point';

  @override
  String get reportListYesterday => 'Yesterday';

  @override
  String get moreSectionLinks => 'Links';

  @override
  String get feedOffline => 'Connection lost';

  @override
  String freshnessSavedCopy(String age) {
    return 'Can\'t connect · showing data from $age ago';
  }

  @override
  String get freshnessSavedCopyUnknownAge =>
      'Can\'t connect · showing saved data';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => 'Replaying';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => 'Display';

  @override
  String get rainInterval3d => '3 d';

  @override
  String get defaultMapLayerSubtitle =>
      'The Map tab opens on this overlay. The bottom-navigation icon and label follow this choice.';

  @override
  String get aedDescription => 'Notes';

  @override
  String get typhoonOverlayWeatherRadarTooltip =>
      'Radar echo closest to the typhoon bulletin time';

  @override
  String get onboardingPermLocationDesc => 'Target alerts to where you are.';

  @override
  String get mapLayerSatelliteB16 => 'Himawari CO₂ (B16)';

  @override
  String get homeActiveEventsEmpty => 'No active events';

  @override
  String get typhoonLabelPosition => 'Centre location';

  @override
  String get weatherRankingBy => 'Sort by';

  @override
  String get typhoonIntensityMild => 'Mild typhoon';

  @override
  String get windForecastGlobalOutlineHint => 'Every country\'s outer frame';

  @override
  String get rainInterval1h => '1 h';

  @override
  String get eewLocalIntensity => 'Estimated at my location';

  @override
  String get mapLayerRadar => 'Radar Reflectivity';

  @override
  String get restroomCategoryReligious => 'Religious';

  @override
  String get meshtasticRole => 'Role';

  @override
  String get mapLayerSatelliteCloudCloudy => 'Cloudy';

  @override
  String get skyTimeSunrise => 'Sunrise';

  @override
  String get meshtasticJumpToLatest => 'Jump to latest';

  @override
  String get meshtasticNoMessages => 'No messages yet';

  @override
  String get onboardingPermNotifyDesc =>
      'Deliver earthquake, weather, and disaster alerts the moment they happen.';

  @override
  String get radarTownOutline => 'Township borders';

  @override
  String get mapLayerStyleSection => 'Colour style';

  @override
  String get disasterMapOverlayMenuTooltip => 'Disaster map layers';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => 'Heard recently';

  @override
  String get typhoonLabelSw => 'SW';

  @override
  String typhoonForecastLead(String hours) {
    return 'Forecast +$hours h';
  }

  @override
  String get changelogTypeStable => 'Stable';

  @override
  String get mapLayerSatelliteTransparentClear =>
      'Clear sky = transparent, the basemap shows';

  @override
  String get mapOverlaySectionReference => 'Reference layers';

  @override
  String get mapLayerSatelliteB02 => 'Himawari Green (B02)';

  @override
  String get weatherRankingEmpty => 'No observations to rank';

  @override
  String get notifySectionOther => 'Other';

  @override
  String get weatherRankingCurrent => 'Current';

  @override
  String get weatherRankingLatest => 'Latest';

  @override
  String get weatherRankingPickTime => 'Choose data time';

  @override
  String get weatherRankingRainMissingAt => 'No rain data at this time';

  @override
  String weatherRankingMeta(String time, int count) {
    return 'Data time: $time\n$count stations';
  }

  @override
  String get onboardingTermsAgree =>
      'I have read and agree to the Terms of Service';

  @override
  String get mapLayerSatelliteTransparentNoVegetation =>
      'Below 0.1 = transparent (no vegetation)';

  @override
  String get notifyOptLocalIntensity4 => 'Local intensity 4 or above';

  @override
  String get eewArrived => 'Arrived';

  @override
  String get meshtasticNoDevices => 'No Meshtastic devices found';

  @override
  String get mapLayerCategoryLife => 'Daily life';

  @override
  String get reportFilterSortIntensity => 'Intensity';

  @override
  String get meshtasticStateDisconnected => 'Disconnected';

  @override
  String get typhoonIntensityIntense => 'Intense typhoon';

  @override
  String get mapLayerOrderTitle => 'Reorder layers';

  @override
  String get mapLayerShow => 'Show layer';

  @override
  String get mapLayerHide => 'Hide layer';

  @override
  String get mapLayerShowAll => 'Show all';

  @override
  String get mapLayerHideAll => 'Hide all';

  @override
  String get dpmYes => 'Yes';

  @override
  String get meshtasticNoHistory => 'Not enough history yet';

  @override
  String get reportDetailLocalIntensityUnavailable => 'No intensity data';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => 'Depth';

  @override
  String get onboardingScrollHint => 'Scroll down to continue';

  @override
  String get mapNavQpesums => 'Forecast';

  @override
  String get notifyAdvisory => 'Weather advisories';

  @override
  String get reportFilterReset => 'Reset';

  @override
  String get mapLayerSatelliteMndwi => 'Himawari MNDWI';

  @override
  String get typhoonOverlaySectionStorm => 'Storm wind';

  @override
  String get moonPhaseFull => 'Full moon';

  @override
  String meshtasticBinaryPayload(String size) {
    return 'Binary payload · $size';
  }

  @override
  String get moonPhaseWaningGibbous => 'Waning gibbous';

  @override
  String get replayEewWaiting => 'No EEW yet for this instant';

  @override
  String get replayEewRetrying => 'Couldn\'t load the EEW replay — retrying';

  @override
  String get replayEewUnavailable =>
      'The EEW replay is temporarily unavailable';

  @override
  String get replayEewNone => 'No EEW was detected for this replay';

  @override
  String get replayEewNoneDetail =>
      'Sampled the start, middle, and end of the event';

  @override
  String get reportFilterIntensityInfoModernTitle => 'Current (from 2020)';

  @override
  String typhoonDataTime(String time) {
    return 'Data time\n$time';
  }

  @override
  String get restroomTypeAccessible => 'Accessible';

  @override
  String get moreSectionAbout => 'About';

  @override
  String get meshtasticSelectDevice => 'Select a radio';

  @override
  String get onboardingIntroBody =>
      'DPIP is your disaster-prevention companion. It brings together earthquake early warnings, earthquake reports, weather, and hazard information, and alerts you the moment it matters.\n\n• Earthquakes: early warnings, intensity reports, and detailed reports\n• Weather: real-time thunderstorm messages and weather advisories\n• Tsunami and disaster information\n\nNext, we\'ll ask you to review the Terms of Service and grant a few permissions so DPIP can protect you in real time.';

  @override
  String get shelterCapacityLabel => 'Capacity';

  @override
  String get reportShareTitle => 'Earthquake share image';

  @override
  String get reportSharePreview => 'Image preview';

  @override
  String get reportSharePreviewUpdating => 'Updating image preview';

  @override
  String get reportShareFormat => 'Format';

  @override
  String get reportShareStoryFormat => 'Story';

  @override
  String get reportSharePostFormat => 'Social post';

  @override
  String get reportShareLandscapeFormat => 'Landscape';

  @override
  String get reportShareMapMode => 'Map';

  @override
  String get reportShareTheme => 'Appearance';

  @override
  String get reportShareFollowApp => 'Follow App';

  @override
  String get reportShareNoMap => 'No map';

  @override
  String get reportShareCluster => 'Clusters';

  @override
  String get reportShareStations => 'Stations';

  @override
  String get reportShareTowns => 'Townships';

  @override
  String get reportDetailImageSaveSettingsRequired =>
      'Allow photo access in Settings, then try saving again.';

  @override
  String get reportDetailImageSaveRestricted =>
      'Your device restricts access to photos.';

  @override
  String get reportDetailImageSaveUnavailable =>
      'Saving to photos is unavailable on this device.';

  @override
  String get reportShareInstagram => 'Instagram Stories';

  @override
  String get reportShareInstagramAccessibility => 'Share to Instagram Stories';

  @override
  String get reportShareInstagramUnavailable =>
      'Instagram Stories is currently unavailable on this device.';

  @override
  String get reportShareInstagramOpened =>
      'Instagram opened. Check the image in the Stories editor.';

  @override
  String get reportShareInstagramLaunchFailed =>
      'Could not open Instagram Stories. Try again.';

  @override
  String get reportShareOtherMethods => 'Other sharing methods';

  @override
  String get reportShareExporting => 'Exporting image';

  @override
  String get reportShareSend => 'Share';

  @override
  String get reportShareCopy => 'Copy';

  @override
  String get reportShareSave => 'Save';

  @override
  String get reportShareCopied => 'Image copied';

  @override
  String get reportShareCopyFailed => 'Could not copy the image';

  @override
  String get reportShareUnsupportedLanguage =>
      'Earthquake share images currently support Traditional Chinese (Taiwan) only.';

  @override
  String get reportShareUnsupportedReport =>
      'This report lacks the verified data required to create a share image.';

  @override
  String get reportShareRendererUnavailable =>
      'The native image renderer is unavailable in this build.';

  @override
  String get reportShareRendererIncompatible =>
      'The native renderer does not support this format.';

  @override
  String get reportShareCoverageTitle => 'Outside supported map coverage';

  @override
  String get reportShareCoverageMessage =>
      'The map extent of this earthquake report is outside the supported area. You can still share earthquake information using the information card.';

  @override
  String get reportShareSwitchToInformationCard =>
      'Switch to 4:5 information card';

  @override
  String get reportShareTimeout => 'Creating the image timed out. Try again.';

  @override
  String get reportShareRenderFailed =>
      'Could not create the earthquake share image. Try again.';

  @override
  String get reportShareExportFailed =>
      'Could not open system sharing. Try again.';

  @override
  String get reportDetailImage => 'Report image';

  @override
  String get reportDetailIntensityMap => 'Isoseismal map';

  @override
  String get reportDetailPgaMap => 'Peak ground acceleration map';

  @override
  String get reportDetailPgvMap => 'Peak ground velocity map';

  @override
  String get reportDetailIntensityMapUnavailable =>
      'Isoseismal map not yet available';

  @override
  String get reportDetailPgaMapUnavailable =>
      'Peak ground acceleration map not yet available';

  @override
  String get reportDetailPgvMapUnavailable =>
      'Peak ground velocity map not yet available';

  @override
  String get reportDetailImageLoadFailed =>
      'Failed to load image. Please try again.';

  @override
  String get reportDetailImageRetry => 'Retry';

  @override
  String get meshtasticStateConfiguring => 'Configuring…';

  @override
  String get typhoonLabelGaleAvg => 'Avg. radius of Beaufort 7 winds';

  @override
  String get onboardingPermNotify => 'Notifications';

  @override
  String get meshtasticClearMessages => 'Clear messages';

  @override
  String get meshtasticNotifyMessages => 'Notify on new messages';

  @override
  String get defaultMapLayerSettings => 'Default map layer';

  @override
  String get mapRecenterTaiwanTitle => 'Center on Taiwan';

  @override
  String get mapRecenterTaiwanSubtitle =>
      'Re-frame the whole island every time you open the map';

  @override
  String get eewSourceSettings => 'EEW source';

  @override
  String get eewSourceSubtitle =>
      'Choose which agencies\' earthquake early warnings the app shows.';

  @override
  String get eewSourceAll => 'All sources';

  @override
  String get eewSourceAllDescription =>
      'Show earthquake early warnings from every publishing agency.';

  @override
  String get eewSourceCwaOnly => 'CWA only';

  @override
  String get eewSourceCwaOnlyDescription =>
      'Show only earthquake early warnings published by Taiwan\'s Central Weather Administration (CWA).';

  @override
  String get moreSectionNotify => 'Notifications';

  @override
  String get notifyUnavailable =>
      'Push notifications aren\'t ready yet — try again shortly.';

  @override
  String get mapLayerOrderReset => 'Reset order';

  @override
  String get weatherRankingMergeCounty => 'County';

  @override
  String get moreSectionApp => 'Get the app';

  @override
  String get moreSectionBeta => 'Beta';

  @override
  String get moreAndroidBeta => 'Android beta';

  @override
  String get moreTestFlight => 'iOS beta (TestFlight)';

  @override
  String get moreSectionPartners => 'Partners';

  @override
  String get morePartnersNote =>
      'Listed in order of partnership. Thank you to the individuals and companies whose contributions to disaster preparedness made DPIP possible.';

  @override
  String get morePartnerGeoscience => 'Geoscience';

  @override
  String get morePartnerTwds => 'TWDS';

  @override
  String get morePartnerThinktron => 'Thinktron';

  @override
  String get morePartnerJimsun => 'Jimsun Embedded';

  @override
  String get reportFilterIntensityInfoLegacyBody =>
      'Only levels 0–7. No 5− / 5+ / 6− / 6+ split.';

  @override
  String get mapLayerSatelliteSst => 'Himawari Sea Surface Temperature';

  @override
  String get qpesumsOverlayMenuTooltip => 'QPESUMS overlay options';

  @override
  String get mapTimelineFuture => 'Future';

  @override
  String get typhoonLegendCircleAvg => 'Average circle';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth km';
  }

  @override
  String get typhoonLabelSe => 'SE';

  @override
  String get radarTownOutlineHint => 'The finer mesh';

  @override
  String eewCountdown(int seconds) {
    return '$seconds s';
  }

  @override
  String get typhoonLabelGust => 'Peak gust';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => 'Terms of Use';

  @override
  String get restroomTypeGenderNeutral => 'Gender-neutral';

  @override
  String get notifyThunderstorm => 'Thunderstorm alerts';

  @override
  String get skyTimeGolden => 'Golden hour';

  @override
  String get moonAge => 'Age';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => 'Select a township to see the forecast';

  @override
  String get mapLayers => 'Layers';

  @override
  String get mapImmersive => 'Immersive map';

  @override
  String get mapImmersiveExit => 'Exit immersive mode';

  @override
  String get meshtasticHardware => 'Hardware';

  @override
  String get languageSettings => 'Language';

  @override
  String get language => 'Language';

  @override
  String homeForecastFeelsLike(String temp) {
    return 'Feels like $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => 'Aligned to bulletin time';

  @override
  String get skyTimeDawn => 'Dawn';

  @override
  String get skyTimeAfternoon => 'Afternoon';

  @override
  String get meshtasticLastHeard => 'Last heard';

  @override
  String get typhoonWarningTitle => 'Typhoon warning';

  @override
  String get moreSourceCode => 'Source code';

  @override
  String get mapLayerCategoryWeather => 'Weather observations';

  @override
  String get mapLayerSatelliteB09 => 'Himawari Mid Water Vapour (B09)';

  @override
  String get windForecastTownOutlineHint => 'The finer mesh';

  @override
  String get mapLayerSatelliteCloudmask => 'Himawari Cloud Mask';

  @override
  String get mapAppCopyCoordinates => 'Copy coordinates';

  @override
  String get reportFilterIntensityInfoIntro =>
      'CWA changed the felt-intensity scale on 1 Jan 2020 (Taipei time).';

  @override
  String get mapNavEarthquake => 'Earthquake';

  @override
  String get restroomGradeAverage => 'Average';

  @override
  String get mapLayerSatelliteBtdCo2 => 'Himawari Cirrus / Cloud Height';

  @override
  String get onboardingPermBackgroundDesc =>
      'Allow \"Always\" so alerts still target you when the app is closed.';

  @override
  String get mapTimelineForecast => 'Forecast';

  @override
  String get restroomTypeLabel => 'Type';

  @override
  String get navEarthquake => 'Earthquake';

  @override
  String get typhoonOverlayStormL10Tooltip =>
      'Level-10 wind field + average circle (yellow)';

  @override
  String get moonPhaseWaxingGibbous => 'Waxing gibbous';

  @override
  String get reportDetailTitle => 'Earthquake Report';

  @override
  String get moreTremReport => 'TREM detection report';

  @override
  String weatherDataTime(String station, String time) {
    return '$station · Data $time';
  }

  @override
  String get meshtasticNoNodes => 'No nodes heard yet';

  @override
  String get meshtasticViaMqtt => 'Via MQTT (internet)';

  @override
  String get radarCountyOutline => 'County borders';

  @override
  String get commonClose => 'Close';

  @override
  String get restroomGradeLabel => 'Grade';

  @override
  String get rainIntervalNow => 'Today';

  @override
  String get changelogCurrentVersion => 'Current';

  @override
  String get typhoonLabelPressure => 'Central pressure';

  @override
  String get typhoonOverlayForecastCalloutsTooltip =>
      'Show forecast-point detail cards when zoomed in';

  @override
  String get aedOpenRemark => 'Hours note';

  @override
  String get onboardingPermsBody =>
      'So DPIP can alert you the moment disaster strikes, please grant the following. You can change these anytime in system settings.';

  @override
  String get typhoonOverlaySectionWeather => 'Weather underlay';

  @override
  String get notifyOptWeatherLocal => 'Current location only';

  @override
  String get mapNavRain => 'Rain';

  @override
  String get moonDays => 'days';

  @override
  String mapLegendUnit(String unit) {
    return 'Unit: $unit';
  }

  @override
  String get weatherModeClear => 'Clear';

  @override
  String get meshtasticRadio => 'Radio';

  @override
  String get commonEmpty => 'Nothing to show';

  @override
  String get mapLayerSatelliteB01 => 'Himawari Blue (B01)';

  @override
  String get meshtasticExternalPower => 'External power';

  @override
  String get moonPhaseLastQuarter => 'Last quarter';

  @override
  String get reportFilterOrderAsc => 'Ascending';

  @override
  String get reportFilterApply => 'Apply';

  @override
  String get reportDetailImageUnavailable => 'Report image not available';

  @override
  String get reportDetailImageSave => 'Save image';

  @override
  String get reportDetailImageSaved => 'Saved to your photos';

  @override
  String get reportDetailImageSaveFailed => 'Couldn\'t save the image';

  @override
  String get reportDetailImageSavePermissionDenied =>
      'Allow photo access to save the image';

  @override
  String get reportDetailReplay => 'Replay';

  @override
  String get mapLayerRestroom => 'Restrooms';

  @override
  String get restroomCategoryWelfare => 'Welfare';

  @override
  String get restroomGradeExcellent => 'Excellent';

  @override
  String get meshtasticLastSent => 'Last sent';

  @override
  String get meshtasticName => 'Name';

  @override
  String get meshtasticScan => 'Scan';

  @override
  String get mapLayerCategoryForecast => 'Numerical forecast';

  @override
  String get meshtasticChannelFailed => 'Couldn\'t set up the DPIP channel';

  @override
  String get themeSystem => 'System';

  @override
  String get mapLayerSatelliteNdvi => 'Himawari NDVI';

  @override
  String get typhoonLegendForecast => 'Forecast track';

  @override
  String typhoonValueHpa(String n) {
    return '$n hPa';
  }

  @override
  String get weatherPrecipitation => 'Precipitation';

  @override
  String get moonNextFullMoon => 'Next full moon';

  @override
  String get dpmSheetEmpty => 'Tap a marker on the map for details';

  @override
  String get onboardingSkipLeave => 'Skip anyway';

  @override
  String get aedPlaceDesc => 'Placement';

  @override
  String get onboardingSkipTitle => 'Permissions not granted';

  @override
  String get restroomTypeFamily => 'Family';

  @override
  String typhoonValueKm(String n) {
    return '$n km';
  }

  @override
  String get onboardingPermBattery => 'Battery exemption';

  @override
  String get typhoonLabelNw => 'NW';

  @override
  String get moonPhaseWaxingCrescent => 'Waxing crescent';

  @override
  String get restroomCategoryLeisure => 'Leisure';

  @override
  String get mapLayerTemperature => 'Temperature';

  @override
  String get aedCategory => 'Category';

  @override
  String get meshtasticChannels => 'Channels';

  @override
  String get monitorSpectrogramHint =>
      'Felt an earthquake? Check the spectrogram';

  @override
  String get monitorWaiting => 'Waiting for data…';

  @override
  String get typhoonOverlayForecastCallouts => 'Forecast tooltips';

  @override
  String get reportDetailEpicenter => 'Epicenter';

  @override
  String get meshtasticVoltage => 'Voltage';

  @override
  String get mapLayerMeshtasticSubtitle =>
      'LoRa mesh nodes heard by your radio';

  @override
  String get mapLayerWind => 'Wind direction';

  @override
  String get reportDetailMagnitude => 'Magnitude';

  @override
  String get reportDetailAreaIntensity => 'Intensity by area';

  @override
  String get rainInterval12h => '12 h';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => 'Strong-motion monitor';

  @override
  String get onboardingStart => 'Get started';

  @override
  String sponsorPerMonth(String price) {
    return '$price / month';
  }

  @override
  String get mapLayerPressure => 'Pressure';

  @override
  String get mapLayerSatelliteB04 => 'Himawari Near-Infrared (B04)';

  @override
  String get mapLayerSatelliteTransparentZero =>
      'Zero difference = transparent (no signal)';

  @override
  String get shelterIndoorLabel => 'Indoor shelter';

  @override
  String get notifyOptOff => 'Off';

  @override
  String get reportFilterSortTime => 'Time';

  @override
  String get mapLayerSatelliteCloudProbablyClear => 'Probably clear';

  @override
  String get weatherModeThunderstorm => 'Thunderstorm';

  @override
  String get homeViewOnMap => 'View on map';

  @override
  String get reportFilterIntensityInfoLegacyTitle => 'Legacy (before 2020)';

  @override
  String get typhoonLabelSpeed => 'Past movement speed';

  @override
  String mapAppOpenFailed(String app) {
    return 'Could not open $app';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB composite (JMA recipe)';

  @override
  String get meshtasticReceived => 'Received';

  @override
  String get weatherRankingExtremeLow => 'Daily low';

  @override
  String get mapLayerSatelliteB10 => 'Himawari Lower Water Vapour (B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => 'Probably cloudy';

  @override
  String get mapLayerSatelliteTransparentNoWater =>
      '≤ 0 = transparent (no water)';

  @override
  String get shelterCategoryLabel => 'Disaster types';

  @override
  String get meshtasticStateConnecting => 'Connecting…';

  @override
  String get moonTitle => 'Moon';

  @override
  String get weatherRankingGust => 'Gust';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => 'Server status';

  @override
  String get notifySectionWeather => 'Weather';

  @override
  String get meshtasticPreset => 'Modem preset';

  @override
  String get dataSectionSeismic => 'Seismic';

  @override
  String get changelogBodyEmpty => 'No notes for this release.';

  @override
  String get changelogOpenOnGitHub => 'View on GitHub';

  @override
  String get radarGlobalOutline => 'National borders';

  @override
  String get notifyEew => 'Emergency earthquake alert';

  @override
  String get regionNationwide => 'National';

  @override
  String get regionCurrent => 'Location';

  @override
  String get meshtasticNotConnected => 'Not connected to a radio';

  @override
  String get weatherModeSnow => 'Snow';

  @override
  String get mapLayerMeshtastic => 'Meshtastic nodes';

  @override
  String get moreDeveloper => 'Debug info';

  @override
  String get mapLayerSatelliteB14 => 'Himawari Longwave Infrared (B14)';

  @override
  String get meshtasticChannelUse => 'Channel use';

  @override
  String get mapNavLightning => 'Lightning';

  @override
  String get homeForecastEmpty => 'No forecast available';

  @override
  String get sponsorOneTime => 'One-time';

  @override
  String get mapLayerSatelliteBtdSplit => 'Himawari Split Window';

  @override
  String get onboardingPermBackground => 'Background location';

  @override
  String get aedEmergencyPhone => 'Emergency phone';

  @override
  String get dpmOpenInMaps => 'Open in maps';

  @override
  String get meshtasticNotifyNodes => 'Notify on new nodes';

  @override
  String get onboardingPermCriticalDesc =>
      'Let life-threatening earthquake warnings sound even in silent mode or Do Not Disturb.';

  @override
  String get mapLayerSatelliteTransparentWarm =>
      'Clear sky (warm end) = transparent, the basemap shows';

  @override
  String get meshtasticSent => 'Sent';

  @override
  String get homeForecastTitle => '24-hour forecast';

  @override
  String get typhoonLegendWarningAreas => 'Warning areas';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '$count hidden';
  }

  @override
  String get notifyOptLocalIntensity1 => 'Local intensity 1 or above';

  @override
  String get mapTimelinePast => 'Past';

  @override
  String get restroomTypeFemale => 'Female';

  @override
  String get reportListToday => 'Today';

  @override
  String get meshtasticTapNode => 'Tap a node for details';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get typhoonIntensityModerate => 'Moderate typhoon';

  @override
  String get mapLayerSatelliteAsh => 'Himawari Ash';

  @override
  String get rainInterval3h => '3 h';

  @override
  String get mapLayerCategorySatellite => 'Satellite';

  @override
  String get meshtasticChannelReady => 'DPIP channel ready';

  @override
  String get mapLayerSatelliteNightmicrophysics =>
      'Himawari Night Microphysics';

  @override
  String get typhoonIntensityTd => 'Tropical depression';

  @override
  String get reportFilterDate => 'Date';

  @override
  String get sponsorRestoreUnavailable =>
      'Can\'t reach the store. Please try again later.';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => 'No saved regions yet';

  @override
  String get onboardingPermBatteryDesc =>
      'Allow DPIP to keep running in the background so alerts aren\'t delayed or missed.';

  @override
  String get mapNavDisaster => 'Disaster';

  @override
  String get radarScanRangeSubtitle =>
      'Outlines the area the four radars actually observe.';

  @override
  String get aedHoursSunday => 'Sunday hours';

  @override
  String get reportDetailOriginTime => 'Origin time';

  @override
  String get trendNoData => 'No trend data';

  @override
  String get onboardingPermLocation => 'Location';

  @override
  String get moreDiscord => 'Discord community';

  @override
  String get mapNavPressure => 'Pressure';

  @override
  String get mapLayerSatelliteB13 => 'Himawari Infrared (B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => 'No release notes yet';

  @override
  String get reportFilterDateStartNote => 'Start day: from 00:00 (Taipei)';

  @override
  String get eewTitle => 'Earthquake early warning';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '$count/$max selected';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'Himawari SO₂ / Cloud Phase';

  @override
  String get meshtasticStateError => 'Error';

  @override
  String get weatherModeOvercast => 'Overcast';

  @override
  String get reportDetailDepth => 'Depth';

  @override
  String get typhoonOverlayWarningTooltip =>
      'Highlight counties under a typhoon warning';

  @override
  String get reportFilterDatePick => 'Pick dates';

  @override
  String get onboardingSkipStay => 'Go back';

  @override
  String get commonFetchFailed => 'Couldn\'t load data. Please try again.';

  @override
  String get shelterOutdoorLabel => 'Outdoor shelter';

  @override
  String get meshtasticStateConnected => 'Connected';

  @override
  String get mapNavRadar => 'Radar';

  @override
  String get mapLayerSatelliteCloudClear => 'Clear';

  @override
  String eewSummary(String magnitude, String depth) {
    return 'M$magnitude · depth $depth km';
  }

  @override
  String get locationBannerPermission =>
      'Location permission is off — local alerts can\'t target your area.';

  @override
  String get typhoonOverlayWeatherNoneTooltip =>
      'No radar or infrared underlay';

  @override
  String get radarCountyOutlineHint => 'Drawn over the echo';

  @override
  String get windForecastCountyOutlineHint => 'Drawn over the wind field';

  @override
  String get homeRainTrendTitle => 'Next hour precipitation';

  @override
  String get moonPhaseFirstQuarter => 'First quarter';

  @override
  String get mapLayerCategoryTyphoon => 'Typhoon';

  @override
  String get meshtasticUtilization => 'Airtime (24h)';

  @override
  String get restroomTypeMixed => 'Mixed';

  @override
  String get restroomGradeGood => 'Good';

  @override
  String get notifyTsunami => 'Tsunami information';

  @override
  String get navData => 'Data';

  @override
  String get mapLayerSatelliteBtdWvirw => 'Himawari Overshooting Top';

  @override
  String get meshtasticReadingAge => 'Reading taken';

  @override
  String get mapAppCallFailed => 'This device cannot make phone calls';

  @override
  String get reportFilterAny => 'Any';

  @override
  String get weatherRankingMergeTo => 'Merge to';

  @override
  String get notifyIntensity => 'Intensity report';

  @override
  String get rainIntervalMenu => 'Accumulation window';

  @override
  String get reportDetailLocalFelt => 'Local Felt Earthquake';

  @override
  String get meshtasticDevice => 'Device';

  @override
  String get onboardingGrant => 'Grant';

  @override
  String get weatherModeRain => 'Rain';

  @override
  String get shelterVulnerableOkLabel => 'Vulnerable-people friendly';

  @override
  String get stationSheetEmpty => 'Tap a station to see its reading';

  @override
  String get typhoonLegendProbability => 'Strike probability';

  @override
  String get reportFilterMagnitude => 'Magnitude';

  @override
  String get skyTimeMorning => 'Morning';

  @override
  String get experimentalFeatures => 'Experimental features';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count more taps to show the hidden options in Experimental features',
      one: '1 more tap to show the hidden options in Experimental features',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone =>
      'Hidden options are now shown in Experimental features';

  @override
  String get experimentalUnlockAlready =>
      'Hidden options are already shown in Experimental features';

  @override
  String get onboardingTermsBody =>
      'Please read the following notices before using DPIP:\n\n• All information should defer to the content published by the Central Weather Administration (CWA).\n\n• Depending on network, server, app, and upstream data-source conditions, information may not be received; we make every effort to avoid this but cannot guarantee it never happens.\n\n• Strong shaking may reach your location before the notification does.\n\n• Earthquake early warnings are fast-computed results that may carry significant error — understand this and use them with caution.\n\n• Any behavior not sanctioned by the authorities may carry legal risk; please follow all applicable regulations.\n\nIn addition, to provide localized alerts, this service collects and uploads your approximate location and push identifier — in the foreground and background — solely to decide which alerts to send you.\n\nBy tapping \"Agree and continue\" you confirm that you have read, understood, and agree to the above.';

  @override
  String get reportFilterTitle => 'Filters';

  @override
  String get onboardingPermCritical => 'Critical alerts';

  @override
  String get onboardingPermUrgentAndroid => 'Major alerts in Do Not Disturb';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      'Choose which major-alert channels Android may allow during Do Not Disturb. Silent mode, volume, and the active Mode still apply.';

  @override
  String get permissionGuideUrgentAndroid =>
      'In the channel settings, choose whether this notification may interrupt Do Not Disturb, then return to DPIP.';

  @override
  String get urgentNotificationBypassesDnd => 'Allowed during Do Not Disturb';

  @override
  String get urgentNotificationFollowsDnd => 'Follows Do Not Disturb';

  @override
  String trendCumulativeTotal(String total) {
    return 'Cumulative $total mm';
  }

  @override
  String get languageName => 'English';

  @override
  String get reportListEmptyFiltered =>
      'No earthquake reports match these filters';

  @override
  String get meshtasticExcludeMqtt => 'Hide MQTT nodes';

  @override
  String get mapNavTyphoon => 'Typhoon';

  @override
  String get weatherModeSand => 'Dust';

  @override
  String get notifyReport => 'Earthquake report';

  @override
  String get mapAppCoordinatesCopied => 'Coordinates copied';

  @override
  String get skyTimeNight => 'Night';

  @override
  String get sponsorRecommended => 'Recommended';

  @override
  String get mapLayerSatelliteB15 => 'Himawari Longwave Infrared (B15)';

  @override
  String get weatherRankingWind => 'Wind speed';

  @override
  String get feedStale => 'Data may be out of date';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · Force $level';
  }

  @override
  String get navHome => 'Home';

  @override
  String get meshtasticRegionLabel => 'Region';

  @override
  String get mapLayerSatelliteCloudtop => 'Himawari Cloud Top Temperature';

  @override
  String get moonTimelineCaption => 'Phase';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get reportFilterSortDepth => 'Depth';

  @override
  String mapTimelineDataTime(String time) {
    return 'Data $time';
  }

  @override
  String get mapTimelineSemanticsLabel => 'Timeline';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time, $date';
  }

  @override
  String get radarScanRange => 'Show scan range';

  @override
  String get meshtasticHopLimit => 'Hop limit';

  @override
  String get weatherRankingExtremeHigh => 'Daily high';

  @override
  String get sponsorPrivacy => 'Privacy Policy';

  @override
  String get reportDetailLocalIntensity => 'Intensity at your locations';

  @override
  String get mapLayerSatelliteNaturalcolor => 'Himawari Natural Color';

  @override
  String get meshtasticAirtime => 'Air time (TX)';

  @override
  String shelterCapacityValue(int n) {
    return '$n people';
  }

  @override
  String lightningLegendCc(int minutes) {
    return 'Cloud-to-cloud · $minutes min';
  }

  @override
  String get meshtasticSendHint => 'Message to broadcast';

  @override
  String monitorDelay(String value) {
    return 'Delay $value ms';
  }

  @override
  String get dpmNo => 'No';

  @override
  String get mapLayerSatelliteB08 => 'Himawari Upper Water Vapour (B08)';

  @override
  String get meshtasticReconnecting => 'Reconnecting…';

  @override
  String get radarTownOutlineSubtitle =>
      'Keeps township borders legible under the radar echo.';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip =>
      'Infrared closest to the typhoon bulletin time';

  @override
  String get radarScanRangeHint => 'Blank outside means unobserved';

  @override
  String typhoonPickerTd(String no) {
    return 'Tropical depression TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'Himawari Water Vapour';

  @override
  String get regionAddButton => 'Add a region';

  @override
  String get regionSearchHint => 'Search counties, cities and townships';

  @override
  String get regionSearchEmpty => 'No matching counties, cities or townships';

  @override
  String get regionSearchTownHint => 'Search townships';

  @override
  String get regionSearchTownEmpty => 'No matching townships';

  @override
  String get regionSearchTownsHeader => 'Townships';

  @override
  String get displaySettings => 'Display';

  @override
  String get restroomGradePoor => 'Below standard';

  @override
  String get restroomCategoryTourist => 'Tourist';

  @override
  String get locationBannerServiceOff =>
      'Location services are off — local alerts can\'t target your area.';

  @override
  String get mapLayerStyleTooltip => 'Colour style';

  @override
  String lightningLegendCg(int minutes) {
    return 'Cloud-to-ground · $minutes min';
  }

  @override
  String get skyTimeAuto => 'Auto';

  @override
  String get appLogs => 'App logs';

  @override
  String get feedConnecting => 'Connecting…';

  @override
  String get notifyBannerDisabled =>
      'Notifications are off — you won\'t receive disaster alerts.';

  @override
  String get weatherHumidity => 'Humidity';

  @override
  String typhoonValueMs(String n) {
    return '$n m/s';
  }

  @override
  String homeForecastHumidity(String value) {
    return 'Humidity $value%';
  }

  @override
  String get meshtasticBusyBody =>
      'Disconnect it in the other Meshtastic app first. Two apps on one radio take each other\'s messages, so some will go missing.';

  @override
  String get meshtasticChannelNoSlot =>
      'No free channel slot — free one on the radio';

  @override
  String get restroomCategoryTransport => 'Transport';

  @override
  String get meshtasticBattery => 'Battery';

  @override
  String get meshtasticDistance => 'Distance';

  @override
  String get meshtasticSnrTrend => 'Signal trend (SNR)';

  @override
  String get meshtasticBatteryTrend => 'Battery trend';

  @override
  String get typhoonOverlayMenuTooltip => 'Typhoon overlay options';

  @override
  String get mapLayerSatelliteBtdOzone => 'Himawari Tropopause';

  @override
  String meshtasticRegionMismatch(String region) {
    return 'Radio region is $region — DPIP needs TW';
  }

  @override
  String get notifySectionEarthquake => 'Earthquake';

  @override
  String get mapLayerDisasterMap => 'Disaster Map';

  @override
  String get weatherModeFog => 'Fog';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => 'JMA grayscale — colder is whiter';

  @override
  String get moreAnnouncements => 'Announcements';

  @override
  String get moreTagline => 'Disaster Prevention Information Platform';

  @override
  String get moreVersionStable => 'Release';

  @override
  String get moreVersionNotes => 'This update';

  @override
  String get moreVersionNotesHighlightsSubtitle =>
      'What changed in this release';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train key highlights';
  }

  @override
  String get releaseHighlightsTabNormal => 'For users';

  @override
  String get releaseHighlightsTabAdvanced => 'Deep dive';

  @override
  String get releaseHighlightsEmpty => 'Nothing here yet.';

  @override
  String get releaseHighlightsPrev => 'Previous';

  @override
  String get releaseHighlightsNext => 'Next';

  @override
  String get releaseHighlightsDone => 'Done';

  @override
  String get releaseHighlightsSeeNotes => 'Full release notes';

  @override
  String get moreVersionNotesEmpty => 'No changelog for this build';

  @override
  String get reportNotFound => 'That earthquake report is no longer available';

  @override
  String get moreVersionSnapshot => 'Snapshot';

  @override
  String get mapLayerSatelliteTransparentNoData =>
      'No data (land) = transparent';

  @override
  String get restroomCategoryGovernment => 'Government';

  @override
  String get typhoonLegendCurrent => 'Current centre';

  @override
  String get aedAddress => 'Address';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => 'Beta';

  @override
  String get reportFilterIntensityInfoModernBody =>
      'Levels 0–4, 5−, 5+, 6−, 6+, and 7. The filter slider uses this scale; older events still show legacy labels in the list.';

  @override
  String get typhoonOverlayWeatherNone => 'None';

  @override
  String get mapLayerStyleGray => 'Grayscale (JMA)';

  @override
  String get weatherModeAuto => 'Auto';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto ($mode)';
  }

  @override
  String get typhoonLabelProbCircle => '70% probability circle';

  @override
  String get notifyOptAll => 'Receive all';

  @override
  String get displayTheme => 'Theme';

  @override
  String get mapLayerSatelliteB07 => 'Himawari Shortwave Infrared (B07)';

  @override
  String get typhoonLabelDirection => 'Past movement direction';

  @override
  String get regionManageTitle => 'Saved regions';

  @override
  String get regionSaveNote =>
      'Notifications are sent based on your GPS or manually set location. Saved regions are only for viewing information and do not affect notifications. Keep your manual location matched to your actual location to avoid missing local notifications.';

  @override
  String get typhoonLegendCone => 'Forecast cone';

  @override
  String get moreCwaEew => 'CWA earthquake early warning';

  @override
  String get onboardingPermsTitle => 'Permissions';

  @override
  String get mapLayerStyleJma => 'Cloud-top enhancement (JMA)';

  @override
  String get rainInterval10m => '10 min';

  @override
  String get meshtasticConnectAnyway => 'Connect anyway';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'Himawari Near-Infrared (B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance =>
      'Low reflectance / night = transparent, the basemap shows';

  @override
  String chartHourLabel(int hour) {
    return '${hour}h';
  }

  @override
  String get mapLayerShelter => 'Shelters';

  @override
  String get typhoonOverlayProbabilityTooltip =>
      'Show strike probability (hides the forecast cone)';

  @override
  String get mapLayerSatelliteNdwi => 'Himawari NDWI';

  @override
  String get disasterMapOverlayShelterTooltip => 'Show evacuation shelters';

  @override
  String get mapNavHumidity => 'Humidity';

  @override
  String get reportDetailSortByIntensity => 'Sort by intensity';

  @override
  String get homeRainTrendNoData => 'No data';

  @override
  String get mapLayerCategoryRadar => 'Radar';

  @override
  String get meshtasticShortName => 'Short name';

  @override
  String get mapLayerSatelliteAirmass => 'Himawari Airmass';

  @override
  String get dataSectionWeather => 'Weather';

  @override
  String get aedHoursWeekday => 'Weekday hours';

  @override
  String get homeActiveEventsTitle => 'Active events';

  @override
  String get faq => 'FAQ';

  @override
  String eewSerial(int serial) {
    return 'Report $serial';
  }

  @override
  String get reportFilterSort => 'Sort';

  @override
  String get meshtasticRegionConfirm =>
      'Switch this radio to the TW region? It restarts and disconnects for a moment, and every other channel on it moves too.';

  @override
  String get dataEarthquakeSubtitle => 'Earthquake reports';

  @override
  String get typhoonNoActive => 'No active typhoon';

  @override
  String get mapLayerSatelliteB11 => 'Himawari SO₂ / Cloud Phase (B11)';

  @override
  String get navEvents => 'Events';

  @override
  String get onboardingTermsTitle => 'Terms of Service';

  @override
  String get mapOsmOverlay => 'Detailed map';

  @override
  String get mapOsmOverlayHint =>
      'Show more complete roads, buildings, and place labels';

  @override
  String get mapOsmDetails => 'Detailed map layers';

  @override
  String get moreDataSources => 'Data sources';

  @override
  String get dataSourceTremNet => '探索智慧科技有限公司 — TREM-Net';

  @override
  String get dataSourceCwa => '交通部中央氣象署 (CWA)';

  @override
  String get dataSourceJma => '気象庁 (JMA)';

  @override
  String get dataSourceNcdr => '國家災害防救科技中心 (NCDR)';

  @override
  String get dataSourceEcmwf =>
      'European Centre for Medium-Range Weather Forecasts (ECMWF)';

  @override
  String get dataSourceNoaaGfs =>
      'National Oceanic and Atmospheric Administration / National Centers for Environmental Prediction — Global Forecast System (NOAA/NCEP GFS)';

  @override
  String get dataSourceGovernmentOpenData => '政府資料開放平臺';

  @override
  String get dataSourceOpenStreetMap => '© OpenStreetMap contributors';

  @override
  String get dataSourceNasaMoon =>
      'National Aeronautics and Space Administration / Goddard Space Flight Center Scientific Visualization Studio — CGI Moon Kit (NASA/GSFC SVS)';

  @override
  String mapOsmDetailsHint(int enabled, int total) {
    return '$enabled of $total layers enabled';
  }

  @override
  String get mapOsmSurface => 'Surface';

  @override
  String get mapOsmParks => 'Parks';

  @override
  String get mapOsmLandUse => 'Land use';

  @override
  String get mapOsmAirportAreas => 'Airport areas';

  @override
  String get mapOsmWater => 'Water';

  @override
  String get mapOsmRivers => 'Rivers';

  @override
  String get mapOsmBoundaries => 'Boundaries';

  @override
  String get mapOsmBuildings => 'Buildings';

  @override
  String get mapOsmRoads => 'Roads';

  @override
  String get mapOsmRoadNames => 'Road names';

  @override
  String get mapOsmWaterNames => 'Water names';

  @override
  String get mapOsmPeaks => 'Peaks';

  @override
  String get mapOsmAirportNames => 'Airport names';

  @override
  String get mapOsmPlaceNames => 'Place names';

  @override
  String get mapOsmPoi => 'Points of interest';

  @override
  String get mapOsmHouseNumbers => 'House numbers';

  @override
  String get mapOsmRestoreAll => 'Restore all';

  @override
  String get mapOsmSectionNatural => 'Natural features';

  @override
  String get mapOsmSectionRoadsAndBuildings => 'Roads & buildings';

  @override
  String get mapOsmSectionLabelsAndPlaces => 'Labels & places';

  @override
  String get mapTownLabels => 'Township names';

  @override
  String get mapSettingsPanel => 'Map settings panel';

  @override
  String get notifySetFailed => 'Couldn\'t save the setting. Please try again.';

  @override
  String get meshtasticDisconnect => 'Disconnect';

  @override
  String get meshtasticUndecoded => 'Not decrypted';

  @override
  String get notifyAnnouncement => 'Announcements';

  @override
  String get onboardingIntroTitle => 'Welcome to DPIP';

  @override
  String get regionCurrentUnavailable =>
      'Your current location is outside the service area';

  @override
  String get languageSystem => 'System default';

  @override
  String get skyTimeSunset => 'Sunset';

  @override
  String get mapLayerSatelliteDust => 'Himawari Dust';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => 'Edit';

  @override
  String get weatherDynamicState => 'Weather animation';

  @override
  String get moonNow => 'Now';

  @override
  String get moonSectionAppearance => 'Appearance';

  @override
  String get moonSectionRiseSet => 'Rise and set';

  @override
  String get moonSectionUpcoming => 'Upcoming';

  @override
  String get moonSectionCalendar => 'Calendar';

  @override
  String get moonDistance => 'Distance';

  @override
  String get moonKilometres => 'km';

  @override
  String get moonApparentSize => 'Apparent size';

  @override
  String get moonRise => 'Moonrise';

  @override
  String get moonSet => 'Moonset';

  @override
  String get moonNextNewMoon => 'Next new moon';

  @override
  String get moonAlwaysUp => 'Up all day';

  @override
  String get moonNoEvent => 'None today';

  @override
  String get sunTitle => 'Sun';

  @override
  String get sunSectionDaylight => 'Daylight';

  @override
  String get sunSectionTwilight => 'Twilight';

  @override
  String get sunSectionLight => 'Light';

  @override
  String get sunSectionSundial => 'Sundial';

  @override
  String get sunSectionTerms => 'Solar terms';

  @override
  String get sunRise => 'Sunrise';

  @override
  String get sunSet => 'Sunset';

  @override
  String get sunNoon => 'Solar noon';

  @override
  String get sunDayLength => 'Day length';

  @override
  String get sunTwilightCivil => 'Civil';

  @override
  String get sunTwilightNautical => 'Nautical';

  @override
  String get sunTwilightAstronomical => 'Astronomical';

  @override
  String get sunGoldenHourMorning => 'Morning golden hour';

  @override
  String get sunGoldenHourEvening => 'Evening golden hour';

  @override
  String get sunBlueHour => 'Blue hour';

  @override
  String get sunEquationOfTime => 'Equation of time';

  @override
  String get sunMinutes => 'min';

  @override
  String get solarTermNext => 'Next term';

  @override
  String get planetsTitle => 'Planets';

  @override
  String get planetsSectionTonight => 'Right now';

  @override
  String get planetUp => 'Up';

  @override
  String get planetDown => 'Below';

  @override
  String get planetInGlare => 'In glare';

  @override
  String get planetMagnitude => 'Magnitude';

  @override
  String get planetElongation => 'Elongation';

  @override
  String get planetSky => 'Sky';

  @override
  String get planetEvening => 'Evening';

  @override
  String get planetMorning => 'Morning';

  @override
  String get planetDistance => 'Distance';

  @override
  String get planetAu => 'au';

  @override
  String get planetAltitude => 'Altitude';

  @override
  String get planetMercury => 'Mercury';

  @override
  String get planetVenus => 'Venus';

  @override
  String get planetMars => 'Mars';

  @override
  String get planetJupiter => 'Jupiter';

  @override
  String get planetSaturn => 'Saturn';

  @override
  String get planetUranus => 'Uranus';

  @override
  String get planetNeptune => 'Neptune';

  @override
  String get solarTermVernalEquinox => 'Vernal Equinox';

  @override
  String get solarTermPureBrightness => 'Pure Brightness';

  @override
  String get solarTermGrainRain => 'Grain Rain';

  @override
  String get solarTermStartOfSummer => 'Start of Summer';

  @override
  String get solarTermGrainFull => 'Grain Full';

  @override
  String get solarTermGrainInEar => 'Grain in Ear';

  @override
  String get solarTermSummerSolstice => 'Summer Solstice';

  @override
  String get solarTermMinorHeat => 'Minor Heat';

  @override
  String get solarTermMajorHeat => 'Major Heat';

  @override
  String get solarTermStartOfAutumn => 'Start of Autumn';

  @override
  String get solarTermEndOfHeat => 'End of Heat';

  @override
  String get solarTermWhiteDew => 'White Dew';

  @override
  String get solarTermAutumnalEquinox => 'Autumnal Equinox';

  @override
  String get solarTermColdDew => 'Cold Dew';

  @override
  String get solarTermFrostDescent => 'Frost Descent';

  @override
  String get solarTermStartOfWinter => 'Start of Winter';

  @override
  String get solarTermMinorSnow => 'Minor Snow';

  @override
  String get solarTermMajorSnow => 'Major Snow';

  @override
  String get solarTermWinterSolstice => 'Winter Solstice';

  @override
  String get solarTermMinorCold => 'Minor Cold';

  @override
  String get solarTermMajorCold => 'Major Cold';

  @override
  String get solarTermStartOfSpring => 'Start of Spring';

  @override
  String get solarTermRainWater => 'Rain Water';

  @override
  String get solarTermAwakeningOfInsects => 'Awakening of Insects';

  @override
  String get tonightTitle => 'Tonight';

  @override
  String get tonightSectionDark => 'Observing window';

  @override
  String get tonightAstronomicalNight => 'Astronomical night';

  @override
  String get tonightNeverDark => 'Never fully dark';

  @override
  String get tonightDarkWindow => 'Dark window';

  @override
  String get tonightMoonAllNight => 'Moon up all night';

  @override
  String get tonightDarkTotal => 'Total dark';

  @override
  String get tonightMoonlight => 'Moonlight';

  @override
  String get tonightSectionShowers => 'Meteor showers';

  @override
  String get tonightRadiantDown => 'Radiant never rises';

  @override
  String get tonightPerHour => '/h';

  @override
  String get tonightSectionSatellites => 'Satellite passes';

  @override
  String get tonightSectionTargets => 'Targets up now';

  @override
  String get showerQuadrantids => 'Quadrantids';

  @override
  String get showerLyrids => 'Lyrids';

  @override
  String get showerEtaAquariids => 'Eta Aquariids';

  @override
  String get showerDeltaAquariids => 'Delta Aquariids';

  @override
  String get showerPerseids => 'Perseids';

  @override
  String get showerOrionids => 'Orionids';

  @override
  String get showerSouthernTaurids => 'Southern Taurids';

  @override
  String get showerLeonids => 'Leonids';

  @override
  String get showerGeminids => 'Geminids';

  @override
  String get showerUrsids => 'Ursids';

  @override
  String get deepSkyOpenCluster => 'Open cluster';

  @override
  String get deepSkyGlobularCluster => 'Globular cluster';

  @override
  String get deepSkySpiralGalaxy => 'Spiral galaxy';

  @override
  String get deepSkyEllipticalGalaxy => 'Elliptical galaxy';

  @override
  String get deepSkyIrregularGalaxy => 'Irregular galaxy';

  @override
  String get deepSkyPlanetaryNebula => 'Planetary nebula';

  @override
  String get deepSkySupernovaRemnant => 'Supernova remnant';

  @override
  String get deepSkyEmissionNebula => 'Emission nebula';

  @override
  String get deepSkyReflectionNebula => 'Reflection nebula';

  @override
  String get deepSkyAsterism => 'Asterism';

  @override
  String get almanacTitle => 'Almanac';

  @override
  String get almanacSectionToday => 'Today';

  @override
  String get almanacGregorian => 'Gregorian';

  @override
  String get almanacLunar => 'Lunisolar';

  @override
  String get almanacYear => 'Year';

  @override
  String get almanacMonthLength => 'Month length';

  @override
  String get almanacLongMonth => '30 days';

  @override
  String get almanacShortMonth => '29 days';

  @override
  String get almanacLeapPrefix => 'Leap ';

  @override
  String get almanacSectionLunarEclipses => 'Lunar eclipses';

  @override
  String get almanacSectionSolarEclipses => 'Solar eclipses';

  @override
  String get almanacNoSolarEclipse => 'None in range';

  @override
  String get eclipseTotal => 'Total';

  @override
  String get eclipsePartial => 'Partial';

  @override
  String get eclipseAnnular => 'Annular';

  @override
  String get eclipsePenumbral => 'Penumbral';

  @override
  String get zodiacRat => 'Rat';

  @override
  String get zodiacOx => 'Ox';

  @override
  String get zodiacTiger => 'Tiger';

  @override
  String get zodiacRabbit => 'Rabbit';

  @override
  String get zodiacDragon => 'Dragon';

  @override
  String get zodiacSnake => 'Snake';

  @override
  String get zodiacHorse => 'Horse';

  @override
  String get zodiacGoat => 'Goat';

  @override
  String get zodiacMonkey => 'Monkey';

  @override
  String get zodiacRooster => 'Rooster';

  @override
  String get zodiacDog => 'Dog';

  @override
  String get zodiacPig => 'Pig';

  @override
  String get tideTitle => 'Tide';

  @override
  String get tideDisclaimer =>
      'Astronomical forcing only — not a harbour tide table. For water levels use the CWA\'s published tables.';

  @override
  String get tideSectionNow => 'Right now';

  @override
  String get tidePhase => 'Cycle';

  @override
  String get tideSpring => 'Spring';

  @override
  String get tideNeap => 'Neap';

  @override
  String get tideMiddling => 'Middling';

  @override
  String get tideLunarDistanceFactor => 'Lunar pull';

  @override
  String get tideEquilibrium => 'Equilibrium tide';

  @override
  String get tideMetres => 'm';

  @override
  String get tidePerigeanSpring => 'Next perigean spring';

  @override
  String get tideSectionTurningPoints => 'Turning points';

  @override
  String get tideHigh => 'High';

  @override
  String get tideLow => 'Low';

  @override
  String get skyChartTitle => 'Sky chart';

  @override
  String get skyChartNorth => 'N';

  @override
  String get skyChartEast => 'E';

  @override
  String get skyChartSouth => 'S';

  @override
  String get skyChartWest => 'W';

  @override
  String tonightElementAge(int days) {
    return 'elements $days d old';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '${leap}month $month, day $day';
  }

  @override
  String get tonightNoShowers => 'No shower running';

  @override
  String get tonightNoPasses => 'No visible pass in 48 h';

  @override
  String get tonightSatellitesUnavailable => 'Orbit data unavailable';

  @override
  String get tonightNoTargets => 'Nothing high enough';

  @override
  String get skyChartUnavailable => 'Star catalogue unavailable';

  @override
  String get permissionSettingsTitle => 'Grant it in Settings';

  @override
  String get permissionSettingsHint =>
      'The app checks again when you come back.';

  @override
  String get permissionOpenSettings => 'Open Settings';

  @override
  String permissionSettingsMessage(String what) {
    return '“$what” was declined, and the system will not ask again. Turn it on in Settings.';
  }

  @override
  String get permissionGuideNotification =>
      'Open System Settings to allow notifications.';

  @override
  String get permissionGuideForegroundLocation =>
      'Open System Settings to allow precise location.';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return 'In “$option”, choose “Allow all the time”.';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      'Allow background execution in System Settings so notifications are not paused.';

  @override
  String get permissionGuideUnusedPause =>
      'If the app is marked “unused”, choose “Allow” in System Settings.';

  @override
  String get permissionGuideUnusedFreeSpace =>
      'If the app was paused for storage, clear cache and reopen it.';

  @override
  String get permissionGuideUnusedRevoke =>
      'If the app\'s permissions were revoked, grant them again in System Settings.';

  @override
  String get permissionGuideUnusedPlayProtect =>
      'If Play Protect paused the app, check its status in Google Play.';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return 'In “$vendor” power-saving settings, set this app to “Unrestricted”.';
  }

  @override
  String get permissionLiveActivities => 'Live Activities';

  @override
  String get permissionLiveActivitiesDesc =>
      'Keeps an earthquake early warning\'s latest details on the Lock Screen and in the Dynamic Island while it is in effect. Alerts still arrive as notifications when this is off.';

  @override
  String get permissionGuideLiveActivities =>
      'iOS can’t open this switch directly. Settings opens on DPIP’s page; turn on “Live Activities” there.';

  @override
  String get permissionTurnOff => 'Turn off';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      'Keeps an earthquake early warning\'s countdown and latest details in the status bar and notification shade while it is in effect. Alerts still arrive as notifications when this is off.';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS can’t open this switch directly. Settings opens on DPIP’s page; turn off “Live Activities” there.';

  @override
  String get permissionGuideLiveUpdate =>
      'On the system settings page that opens next, allow DPIP to show the Live Update.';

  @override
  String get permissionGuideLiveUpdateOff =>
      'On the system settings page that opens next, turn off DPIP’s Live Update.';

  @override
  String get permissionSwitchOnTitle => 'Turn it on in Settings';

  @override
  String get permissionSwitchOffTitle => 'Turn it off in Settings';

  @override
  String permissionSwitchOnMessage(String what) {
    return '“$what” can only be turned on in Settings.';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '“$what” can only be turned off in Settings. Alerts still arrive as notifications.';
  }

  @override
  String get notifyLivePresentationOn => 'On — tap to turn it off in Settings';

  @override
  String get notifyLivePresentationOff => 'Off — tap to turn it on in Settings';

  @override
  String get permissionStillRequired =>
      'Still needs attention. Check the highlighted option in Settings.';

  @override
  String get permissionVerifyManually =>
      'Please verify this permission is enabled in System Settings.';

  @override
  String get permissionBackgroundLocationOption => '“Allow all the time”';

  @override
  String get displayTextSize => 'Text size';

  @override
  String get displayTextSizeDesc =>
      'Applies to the app interface — map labels keep their own size.';

  @override
  String get displayTextWeight => 'Text weight';

  @override
  String get displayTextWeightDesc => 'Bolder text can be easier to read.';

  @override
  String get displayContrast => 'Contrast';

  @override
  String get displayContrastDesc =>
      'Higher contrast separates text from its background.';

  @override
  String get displayColorVision => 'Colour vision';

  @override
  String get displayColorVisionDesc =>
      'Recolours the whole app, including map colours.';

  @override
  String get displayColorVisionNone => 'Standard colours';

  @override
  String get displayColorVisionProtan => 'Red-weak (protanopia)';

  @override
  String get displayColorVisionDeutan => 'Green-weak (deuteranopia)';

  @override
  String get displayColorVisionTritan => 'Blue-yellow weak (tritanopia)';

  @override
  String get displayPreviewSample => 'Sample earthquake report';

  @override
  String get displayScaleSmall => 'Small';

  @override
  String get displayScaleDefault => 'Default';

  @override
  String get displayScaleLarge => 'Large';

  @override
  String get displayScaleHuge => 'Extra large';

  @override
  String get displayWeightNormal => 'Normal';

  @override
  String get displayWeightMedium => 'Medium';

  @override
  String get displayWeightBold => 'Bold';

  @override
  String get displayContrastStandard => 'Standard';

  @override
  String get displayContrastMedium => 'Medium';

  @override
  String get displayContrastHigh => 'High';

  @override
  String get meshtasticDirect => 'Direct';

  @override
  String meshtasticHopsAway(int n) {
    return '$n hops';
  }

  @override
  String get meshtasticStatRelayShare => 'Relayed for others';

  @override
  String get meshtasticStatRelayShareHint => 'Share of what this radio sent';

  @override
  String get meshtasticStatRelayValue => 'Relays completed';

  @override
  String get meshtasticStatRelaySolePath =>
      'Often the only path — the mesh leans on this node';

  @override
  String get meshtasticStatRelayRedundant => 'Others cover the same hops';

  @override
  String get meshtasticStatRedundancy => 'Duplicate receptions';

  @override
  String get meshtasticStatThinEdge =>
      'Few spare paths — one relay failing could cut you off';

  @override
  String get meshtasticStatWellCovered => 'Several paths reach here';

  @override
  String get meshtasticStatErrorRate => 'Corrupt receptions';

  @override
  String get meshtasticStatErrorRateHint =>
      'Rising while airtime is flat means interference';

  @override
  String get meshtasticTraceRoute => 'Trace route';

  @override
  String get meshtasticTracing => 'Tracing…';

  @override
  String get meshtasticTraceUnreadable => 'Unreadable reply';

  @override
  String get meshtasticTraceOffline => 'Radio not connected';

  @override
  String get meshtasticTraceCooldown => 'Radio limits this to once every 30 s';

  @override
  String get meshtasticTraceNoReply =>
      'No reply — out of range or on another channel key';

  @override
  String get meshtasticTraceDirect => 'Direct — no relays between';

  @override
  String meshtasticTraceHops(int n) {
    return '$n hops';
  }

  @override
  String get moreDumpDiagnostics => 'Dump debug info and logs';

  @override
  String get moreDumpDiagnosticsHint =>
      'Uploads them and copies a link to paste into a report';

  @override
  String get dumpIncludeSensitive => 'Include precise location';

  @override
  String get dumpIncludeSensitiveHint =>
      'Includes coordinates from logs and background location; otherwise they are replaced with null';

  @override
  String get dumpUpload => 'Upload';

  @override
  String get dumpUploaded => 'Uploaded';

  @override
  String get dumpLinkCopied => 'The link is on your clipboard';

  @override
  String get dumpCopyAgain => 'Copy again';

  @override
  String get dumpUploadFailed => 'Upload failed — try again';

  @override
  String get rainScaleSection => 'Colour scale';

  @override
  String get rainScaleFine => 'Fine';

  @override
  String get rainScaleCoarse => 'Coarse';

  @override
  String get notifyTestTitle => 'Test notifications';

  @override
  String get notifyTestIntro =>
      'Tapping a row sends that alert for real. Major alerts play at full volume and sound through the silent switch and Do Not Disturb.';

  @override
  String get notifyTestCriticalDenied =>
      'Critical alerts aren\'t allowed on this device, so major alerts stay silent when your phone is.';

  @override
  String get notifyTestPermissionOff =>
      'Notifications are turned off, so a test won\'t show anything.';

  @override
  String get notifyTestBehaviourOverrides =>
      'Sounds through silent and Do Not Disturb';

  @override
  String get notifyTestBehaviourAlerts =>
      'Sound and a banner, unless your phone is silenced';

  @override
  String get notifyTestBehaviourSounds =>
      'Sound but no banner, unless your phone is silenced';

  @override
  String get notifyTestBehaviourSilent => 'Silent — notification list only';

  @override
  String get notifyTestFailed => 'Couldn\'t send the test notification.';

  @override
  String get notifyTestLiveActivityIos => 'Live Activities';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      'Tap to play a test earthquake for about 30 seconds. Once its cards appear, look at the Lock Screen or the Dynamic Island. Its epicenter is marked 「（測試）」 (test).';

  @override
  String get notifyTestLiveActivityBackground =>
      'A new Live Activity can\'t start while the app is in the background. Stay in the app until all its cards appear.';

  @override
  String get notifyTestLiveUpdateHint =>
      'Tap to play a test earthquake for about 30 seconds, then look at the status bar or pull down the notification shade. Its epicenter is marked 「（測試）」 (test).';

  @override
  String get notifyTestScenarioCwaReports => 'CWA early warning';

  @override
  String get notifyTestScenarioCwaUpgrade => 'CWA warning upgraded to an alert';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM precision improves';

  @override
  String get notifyTestScenarioTremLocalOverride =>
      'TREM local intensity from live data';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM without source parameters';

  @override
  String get notifyTestScenarioTremFinal => 'TREM strong quake to final report';

  @override
  String get notifyTestScenarioTremCancel => 'TREM cancellation';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM, two earthquakes at once';

  @override
  String get moreBugReports => 'Bug reports';

  @override
  String get bugTrackerEmpty => 'No reported bugs yet';

  @override
  String get bugTrackerReplies => 'Replies';

  @override
  String get bugTrackerGoToDiscord =>
      'Can\'t find your issue? Report it on Discord!';

  @override
  String get bugTrackerNoMatch => 'No threads match the selected tags';

  @override
  String get bugTrackerDeveloper => 'Developer';

  @override
  String get bugTrackerCannotDisplay =>
      'This content can\'t be displayed here — view it on Discord';

  @override
  String get bugTrackerJoinDiscussion => 'Join the discussion on Discord';

  @override
  String get bugTrackerSortLast => 'Latest activity';

  @override
  String get bugTrackerSortMostDiscussed => 'Most discussed';

  @override
  String get bugTrackerStaff => 'Staff';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return 'Estimated intensity at your location: $intensity.';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return 'Estimated maximum intensity: $intensity.';
  }

  @override
  String get eewSpokenAnnouncementTitle => 'Speak estimated intensity';

  @override
  String get eewSpokenAnnouncementDescription =>
      'When the seismic monitor is open, the estimated intensity is read aloud before the warning sound plays.';

  @override
  String get mapOverlaySectionData => 'Data layers';

  @override
  String get radarLightningOverlay => 'Show lightning';

  @override
  String get radarLightningOverlayHint => 'Strikes from the frame on screen';

  @override
  String get radarLightningOverlaySubtitle =>
      'Overlays the lightning strikes recorded at the same time as the radar frame you are looking at.';

  @override
  String get radarWindOverlay => 'Show wind';

  @override
  String get radarWindOverlayHint => 'Station wind from the frame on screen';

  @override
  String get radarWindOverlaySubtitle =>
      'Overlays the station wind direction and speed recorded at the same time as the radar frame you are looking at.';

  @override
  String get moreSectionAccessibility => 'Accessibility';

  @override
  String get eewSpokenAnnouncementOn => 'On';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      'The estimated intensity is read aloud first, then the warning sound plays — which delays it by however long the phrase takes.';

  @override
  String get eewSpokenAnnouncementOff => 'Off';

  @override
  String get mapLayerTsunami => 'Tsunami';

  @override
  String get tsunamiCurrent => 'Current';

  @override
  String get tsunamiHistory => 'History';

  @override
  String get tsunamiLegendEpicenter => 'Earthquake epicentre';

  @override
  String get tsunamiEarthquake => 'Source earthquake';

  @override
  String get tsunamiPredictions => 'Predicted arrival time and wave height';

  @override
  String get tsunamiObservations => 'Observed tsunami by station';

  @override
  String get tsunamiBandOver3m => 'Over 3 m';

  @override
  String get tsunamiBand1To3m => '1-3 m';

  @override
  String get tsunamiBand30cmTo1m => '0.3-1 m';

  @override
  String get tsunamiBandUnder30cm => 'Under 0.3 m';

  @override
  String get tsunamiEmpty => 'No tsunami bulletin has been issued';

  @override
  String get tsunamiEvent => 'Event';

  @override
  String get tsunamiHistoryEmpty => 'No past tsunami events';

  @override
  String get tsunamiNoCurrent => 'No tsunami warning event in the last 7 days';

  @override
  String tsunamiReportNumber(int n) {
    return 'Report $n';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String get mapLayerLocationTrack => 'Track';

  @override
  String get mapLayerLocationTrackSubtitle =>
      'Where this phone has been, kept on this device';

  @override
  String get locationTrackRangeToday => 'Today';

  @override
  String get locationTrackRangeDay => 'Day';

  @override
  String get locationTrackRangeWeek => '7 days';

  @override
  String get locationTrackRangeMonth => '30 days';

  @override
  String get locationTrackRangeAll => 'All';

  @override
  String locationTrackRangePoints(String count) {
    return '$count points';
  }

  @override
  String get locationTrackRangeEmpty => 'Nothing recorded in this period';

  @override
  String get locationTrackLocalOnly =>
      'Stored only on this phone and never uploaded. Uninstalling the app or clearing its data deletes it.';

  @override
  String get locationTrackEmpty => 'No track yet';

  @override
  String get locationTrackEmptyBody =>
      'Once background location is allowed, this phone records where it goes on its own.';

  @override
  String get locationTrackStorage => 'Storage';

  @override
  String locationTrackStored(String count, String size) {
    return '$count points stored · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return 'Oldest point: $date';
  }

  @override
  String locationTrackLatest(String time) {
    return 'Latest point: $time';
  }

  @override
  String get locationTrackCapacity =>
      'Up to 50 MB is kept — roughly 3 million points or more. At a typical 100–300 points a day, that is on the order of decades. When it is full, the oldest points are removed first.';

  @override
  String locationTrackGapNote(int hours) {
    return 'Points more than $hours hours apart are not joined by a line.';
  }

  @override
  String get locationTrackClear => 'Clear track';

  @override
  String get locationTrackClearConfirm =>
      'Every point recorded on this phone will be deleted. This cannot be undone.';

  @override
  String get locationTrackCleared => 'Track cleared';

  @override
  String get locationTrackLegendNewer => 'Newer';

  @override
  String get locationTrackLegendOlder => 'Older';

  @override
  String get locationTrackLegendLatest => 'Latest position';

  @override
  String get locationTrackLegendStay => 'Visited place';

  @override
  String get locationTrackTimelineSection => 'Timeline';

  @override
  String get locationTrackMetricDistance => 'Distance';

  @override
  String get locationTrackMetricPlaces => 'Places';

  @override
  String get locationTrackMetricMoving => 'Moving';

  @override
  String get locationTrackStayLabel => 'Visited place';

  @override
  String locationTrackStayDuration(String duration) {
    return 'Stayed $duration';
  }

  @override
  String get locationTrackTripWalking => 'Walking';

  @override
  String get locationTrackTripCycling => 'Cycling';

  @override
  String get locationTrackTripDriving => 'Moving';

  @override
  String get locationTrackPrevDay => 'Previous day';

  @override
  String get locationTrackNextDay => 'Next day';

  @override
  String get locationTrackPickDate => 'Pick a date';

  @override
  String get locationTrackRecenter => 'Fit track';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '${hours}h';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get locationTrackDurationUnderMinute => '< 1 min';

  @override
  String get locationTrackDayEmptyAction => 'View last 7 days';

  @override
  String get locationTrackMoreActions => 'More options';

  @override
  String get locationTrackExportCsvGz => 'Export track (.csv.gz)';

  @override
  String get locationTrackImportMerge => 'Import & merge track';

  @override
  String get locationTrackExportFailed => 'Could not export track';

  @override
  String locationTrackImportMerged(String added, String total) {
    return 'Merged $added new points ($total total)';
  }

  @override
  String get locationTrackImportEmpty => 'No valid track points found in file';

  @override
  String get locationTrackImportFailed => 'Could not import track';

  @override
  String get eewCancelled => 'Cancelled';

  @override
  String get eewCancelledNotice => 'The issuing agency cancelled this alert';

  @override
  String get eewFeedDown => 'Earthquake alerts disconnected — reconnecting…';

  @override
  String get notifyPresetSection => 'Presets';

  @override
  String get notifyPresetRecommended => 'Recommended';

  @override
  String get notifyPresetRecommendedDescription =>
      'Earthquake, weather and hazard alerts for your area, plus tsunami news and announcements — without the earthquake report that repeats the intensity report';

  @override
  String get notifyPresetAll => 'All';

  @override
  String get notifyPresetAllDescription =>
      'Everything on every channel, including earthquakes anywhere in Taiwan';

  @override
  String get notifyPresetEmergencyOnly => 'Emergency only';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      'Only when safety is at stake: earthquake alerts for intensity 4+ where you are, weather and hazard warnings for your area, and tsunami warnings';

  @override
  String get notifyPresetCustom => 'Custom';

  @override
  String get notifyPresetCustomDescription =>
      'Set each channel individually below';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return 'Apply “$preset”?';
  }

  @override
  String get notifyPresetConfirmBody =>
      'Every channel below will change to match it, replacing the settings you picked one by one.';

  @override
  String get notifyPresetApply => 'Apply';

  @override
  String get notifyPresetApplying => 'Applying…';

  @override
  String get onboardingNotifyTitle => 'Your alerts';

  @override
  String get onboardingNotifyBody =>
      'Pick a starting point. You can fine-tune each channel in Notification settings at any time, and every option keeps earthquake early warnings on.';

  @override
  String get onboardingNotifySkip => 'Skip for now';

  @override
  String get seismometerTitle => 'Seismometer';

  @override
  String get seismometerIntensity => 'Instrumental intensity';

  @override
  String seismometerCalibrating(int seconds) {
    return 'Calibrating — keep the phone still ($seconds s)';
  }

  @override
  String seismometerBuffering(int percent) {
    return 'Collecting data $percent%';
  }

  @override
  String get seismometerMeasuring => 'Measuring';

  @override
  String get seismometerUnavailable =>
      'This device has no usable accelerometer';

  @override
  String get seismometerSessionMax => 'Highest intensity';

  @override
  String get seismometerAcceleration => 'Acceleration';

  @override
  String get seismometerPeakAcceleration => 'Peak acceleration';

  @override
  String get seismometerSampleRate => 'Sample rate';

  @override
  String get seismometerReset => 'Reset';

  @override
  String get seismometerDisclaimer =>
      'Lay the phone flat on a steady surface. Phone sensors are imprecise, so this reading is for reference only and is not an official CWA intensity.';

  @override
  String get seismometerAlgorithm =>
      'Computed with the JMA instrumental intensity method used by ES-Net';

  @override
  String get waveformLayerSubtitle =>
      'Live waveform and spectrogram of a station, last 5 minutes';

  @override
  String get waveformBand => 'Vertical velocity, 1–10 Hz';

  @override
  String waveformBehind(int seconds) {
    return '$seconds s behind';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': 'Yonaguni',
      'ISG': 'Ishigaki',
      'JMJ2': 'Miyakojima',
      'JOW': 'Okinawa',
      'HKPS': 'Hong Kong',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String waveformOperator(String network) {
    String _temp0 = intl.Intl.selectLogic(network, {
      'ET': 'ExpTech Studio',
      'TW': '中央研究院地球科學研究所 (IESAS)',
      'IU': 'U.S. Geological Survey (USGS)',
      'JP': '気象庁 (JMA)',
      'PS': '東京大学地震研究所 (ERI)',
      'HK': '香港天文台 (HKO)',
      'other': '$network',
    });
    return '$_temp0';
  }

  @override
  String get waveformMore => 'See more with QuakeNeko';

  @override
  String get waveformTrace => 'Waveform';

  @override
  String get waveformSpectrogram => 'Spectrogram';

  @override
  String get waveformQuiet => 'Quiet';

  @override
  String get waveformStrong => 'Strong';

  @override
  String get waveformUsual => 'Usual';

  @override
  String get waveformDotEmpty => 'No data';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$plot of $station, last 5 minutes';
  }

  @override
  String waveformNewest(String time) {
    return 'Newest data $time';
  }

  @override
  String get waveformNoData => 'This station is not sending data';

  @override
  String get waveformNoStations => 'No station is sending data right now';

  @override
  String get waveformDisclaimer =>
      'Instrument data, for reference only. This is not an official earthquake report or warning.';

  @override
  String get trendRainPastHour => 'Rain in the past hour';

  @override
  String get trendRainHourLastReading =>
      '1-hour rain up to this hour\'s last reading';

  @override
  String get experimentalCategorySound => 'Sound';

  @override
  String get experimentalCategoryGraphics => 'Graphics';

  @override
  String get experimentalCategoryTools => 'Tools';

  @override
  String get experimentalSeismometer => 'Seismometer';

  @override
  String get experimentalSeismometerSubtitle =>
      'Show the seismometer in the Data tab';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle =>
      'LoRa off-grid messaging (still in development)';

  @override
  String get experimentalMeshtasticWarningTitle =>
      'Meshtastic is still being built';

  @override
  String get experimentalMeshtasticWarningBody =>
      'This feature is not finished yet. It may misbehave, or not work at all. Turning it on shows the mesh entry in More and adds the mesh layer to the map.';

  @override
  String get experimentalMeshtasticWarningConfirm => 'Turn it on anyway';

  @override
  String get aiChatTitle => 'AI Assistant';

  @override
  String get aiChatNew => 'New conversation';

  @override
  String get aiChatAbout => 'About the AI assistant';

  @override
  String get aiChatInputHint => 'Ask about earthquakes, weather or typhoons…';

  @override
  String get aiChatSend => 'Send';

  @override
  String get aiChatStop => 'Stop';

  @override
  String get aiChatDisclaimer =>
      'AI can be wrong. In an emergency, follow official alerts.';

  @override
  String get aiChatEmptyTitle => 'What would you like to know?';

  @override
  String get aiChatSuggestionQuakes => 'Any earthquakes recently?';

  @override
  String get aiChatSuggestionRain => 'Will it rain here today?';

  @override
  String get aiChatSuggestionTyphoon => 'Is there a typhoon right now?';

  @override
  String get aiChatSuggestionAlerts => 'What disaster alerts are in effect?';

  @override
  String get aiChatThinking => 'Thinking…';

  @override
  String get aiChatWaiting => 'Waiting for a reply…';

  @override
  String get aiChatStopped => 'Stopped';

  @override
  String get aiChatOpenSettings => 'Open settings';

  @override
  String get aiChatCopied => 'Copied';

  @override
  String get aiChatSetupTitle => 'No AI service set up yet';

  @override
  String get aiChatSetupBody =>
      'Enter your own AI service\'s URL, key and model to start.';

  @override
  String get aiChatSetupAction => 'Set up';

  @override
  String get aiIntroTitle => 'AI Assistant';

  @override
  String get aiIntroBody =>
      'Ask about recent earthquakes, tomorrow\'s weather or a typhoon\'s track. The AI looks the data up in DPIP first, then answers in your language.';

  @override
  String get aiIntroOwnKeyTitle => 'Use your own AI service';

  @override
  String get aiIntroOwnKeyBody =>
      'Enter the URL and key of any OpenAI-compatible AI service that supports tool calls, such as OpenAI, Google Gemini, Anthropic or OpenRouter. Usage and charges are counted by your AI service.';

  @override
  String get aiIntroLocalTitle =>
      'Your key stays on this phone; conversations are not saved';

  @override
  String get aiIntroLocalBody =>
      'The API key is kept in the system\'s key storage (iOS Keychain, Android Keystore). It is never uploaded to ExpTech and is not carried to another phone by a backup. Conversations are not saved: they disappear when the app is closed.';

  @override
  String get aiIntroDataTitle => 'Where your data goes';

  @override
  String get aiIntroDataBody =>
      'Your questions go straight from this phone to the AI service you set up, not through ExpTech. When the AI needs data, the app asks DPIP\'s public data server, sending only the query (such as an area code or a date) — never your key or the conversation. So the AI knows where \"here\" is, it is told your current township and saved townships in the app (names and codes only).';

  @override
  String get aiIntroCautionTitle => 'The AI can be wrong';

  @override
  String get aiIntroCautionBody =>
      'Its answers are for reference only. If you may be in danger, protect yourself first and follow official alerts and instructions from the Central Weather Administration and the government.';

  @override
  String get aiIntroMcpTitle => 'Build your own';

  @override
  String get aiIntroMcpBody =>
      'DPIP\'s data is also open as an MCP server — read-only, no key needed. Connect it to Claude, ChatGPT or any other MCP-capable tool and build something of your own.';

  @override
  String get aiIntroStart => 'Get started';

  @override
  String get aiMcpTitle => 'DPIP MCP server';

  @override
  String get aiMcpBody =>
      'Any MCP client that supports Streamable HTTP can use this address directly.';

  @override
  String get aiMcpCopyUrl => 'Copy URL';

  @override
  String get aiMcpCopyConfig => 'Copy config example';

  @override
  String get aiMcpCopied => 'Copied';

  @override
  String get aiSettingsTitle => 'AI settings';

  @override
  String get aiSettingsService => 'AI service';

  @override
  String get aiSettingsServiceBody =>
      'Any OpenAI-compatible service (/chat/completions) with tool calls works. Tap a service below to fill in its URL.';

  @override
  String get aiSettingsBaseUrl => 'API URL';

  @override
  String get aiSettingsBaseUrlHelper =>
      'The API\'s base URL, usually ending in /v1.';

  @override
  String get aiSettingsUrlEmpty => 'Enter a URL';

  @override
  String get aiSettingsUrlInvalid => 'This is not a valid URL';

  @override
  String get aiSettingsUrlInsecure =>
      'Use https://. Plain http:// is only allowed to this phone itself (localhost).';

  @override
  String get aiSettingsApiKey => 'API key';

  @override
  String get aiSettingsApiKeyHelper =>
      'Stored only in this phone\'s key storage. Leave empty for a service that needs no key.';

  @override
  String get aiSettingsApiKeySaved =>
      'A key is saved. Leave it empty to keep it; changing the service URL deletes it.';

  @override
  String get aiSettingsShowKey => 'Show key';

  @override
  String get aiSettingsHideKey => 'Hide key';

  @override
  String get aiSettingsRemoveKey => 'Delete the saved key';

  @override
  String get aiSettingsKeyRemoved => 'Key deleted';

  @override
  String get aiSettingsModel => 'Model';

  @override
  String get aiSettingsModelHelper =>
      'Must support tool calls (function calling). The button on the right lists the service\'s models.';

  @override
  String get aiSettingsModelEmpty => 'Enter or pick a model';

  @override
  String get aiSettingsFetchModels => 'List models';

  @override
  String get aiSettingsFilterModels => 'Filter models';

  @override
  String get aiSettingsNoModels =>
      'This service lists no models. Type the model name instead.';

  @override
  String get aiSettingsSave => 'Save';

  @override
  String get aiSettingsSaved => 'Saved';

  @override
  String get aiSettingsSaveFailed =>
      'The settings could not be saved. Please try again.';

  @override
  String get aiSettingsPrivacy => 'Privacy';

  @override
  String get aiSettingsPrivacyBody =>
      'The key stays in this phone\'s key storage and is never uploaded to ExpTech. Conversations travel only between this phone and your AI service, and are not saved. When the AI looks data up, only the query goes to DPIP\'s data server.';

  @override
  String get aiSettingsForget => 'Clear all AI settings';

  @override
  String get aiSettingsForgetTitle => 'Clear AI settings?';

  @override
  String get aiSettingsForgetBody =>
      'The URL, model and key will be deleted from this phone.';

  @override
  String get aiSettingsForgetConfirm => 'Clear';

  @override
  String get aiSettingsForgotten => 'AI settings cleared';

  @override
  String get aiToolEarthquake => 'earthquake data';

  @override
  String get aiToolWeather => 'weather data';

  @override
  String get aiToolTyphoon => 'typhoon data';

  @override
  String get aiToolTsunami => 'tsunami data';

  @override
  String get aiToolNotices => 'disaster notices';

  @override
  String get aiToolPlaces => 'places';

  @override
  String get aiToolTimeline => 'data times';

  @override
  String get aiToolOther => 'data';

  @override
  String aiToolRunning(String subject) {
    return 'Looking up $subject…';
  }

  @override
  String aiToolDone(String subject) {
    return 'Looked up $subject';
  }

  @override
  String aiToolFailed(String subject) {
    return 'Couldn\'t look up $subject';
  }

  @override
  String get aiErrorUnauthorized =>
      'The API key is invalid or expired, or has no access to this model.';

  @override
  String get aiErrorNotFound =>
      'The API or the model was not found. Check the URL and the model name.';

  @override
  String get aiErrorRateLimited =>
      'Your AI service\'s rate limit or quota was reached. Try again later or check your plan.';

  @override
  String get aiErrorRejected =>
      'The AI service refused the request. The model may not support tool calls.';

  @override
  String get aiErrorServer => 'The AI service had a problem. Try again later.';

  @override
  String get aiErrorNetwork =>
      'Couldn\'t reach the AI service. Check your connection.';

  @override
  String get aiErrorTimeout => 'The AI service took too long to respond.';

  @override
  String get aiErrorBadResponse =>
      'The AI service\'s reply could not be read. This URL may not be an OpenAI-compatible API.';

  @override
  String get aiErrorToolsUnavailable =>
      'Couldn\'t reach the DPIP data server. Try again later.';

  @override
  String get aiErrorTooManySteps =>
      'The AI looked up data too many times without an answer. Try a more specific question.';

  @override
  String aiErrorServiceSaid(String detail) {
    return 'Service said: $detail';
  }

  @override
  String get locationModeTitle => 'Location and alert area';

  @override
  String get locationModeAuto => 'Automatic (GPS)';

  @override
  String get locationModeAutoSubtitle =>
      'Your location and alert area follow your phone and update as you move. Recommended.';

  @override
  String get locationModeManual => 'Set a township by hand';

  @override
  String get locationModeManualSubtitle =>
      'Always uses the township you pick, and turns GPS off.';

  @override
  String locationModeManualSummary(String place) {
    return 'Set by hand: $place';
  }

  @override
  String locationModeManualBanner(String place) {
    return 'Set by hand. Your location and every alert are fixed to $place, and GPS is off. When you are not there, you may miss emergency alerts for where you are.';
  }

  @override
  String get locationModeSwitchToAuto => 'Switch back to automatic (GPS)';

  @override
  String get locationModeChangeTown => 'Change township';

  @override
  String get locationModeWarningTitle =>
      'Don\'t set your location by hand unless you must';

  @override
  String get locationModeWarningGpsOff =>
      'GPS turns off, and your location no longer follows you';

  @override
  String get locationModeWarningFixedTown =>
      'Every alert — earthquake early warnings included — goes only to the township you pick';

  @override
  String get locationModeWarningMayMiss =>
      'Away from that township, you may miss emergency alerts for where you are';

  @override
  String get locationModeWarningHint =>
      'Keep it automatic unless your phone cannot get a location.';

  @override
  String get locationModeWarningAcknowledge =>
      'I understand I may miss emergency alerts for where I am';

  @override
  String get locationModeWarningContinue => 'Set by hand anyway';

  @override
  String get locationModeKeepAuto => 'Keep automatic';

  @override
  String get locationModePickTownTitle => 'Choose a township';

  @override
  String get locationModeSwitchedToAuto =>
      'Back to automatic — locating with GPS';

  @override
  String get homeManualLocationHint =>
      'Location set by hand — tap to switch back to automatic';

  @override
  String locationModeWarningDismiss(int days) {
    return 'Dismiss for $days days';
  }

  @override
  String get locationModeManualBadge => 'Location set by hand';

  @override
  String get eventHazardEarthquake => 'Earthquake';

  @override
  String get eventHazardTsunami => 'Tsunami';

  @override
  String get eventHazardWind => 'Strong wind';

  @override
  String get eventHazardHeavyRain => 'Heavy rain';

  @override
  String get eventHazardFlood => 'Flooding';

  @override
  String get eventHazardRiverRise => 'River rise';

  @override
  String get eventHazardDamRelease => 'Dam release';

  @override
  String get eventHazardSwell => 'High waves';

  @override
  String get eventHazardDebrisFlow => 'Debris flow';

  @override
  String get eventHazardLandslideDam => 'Landslide dam';

  @override
  String get eventHazardThunderstorm => 'Thunderstorm';

  @override
  String get eventHazardFog => 'Dense fog';

  @override
  String get eventHazardRoadClosure => 'Road closure';

  @override
  String get eventHazardAnnouncement => 'Announcement';

  @override
  String get eventHazardClosure => 'Work & school closure';

  @override
  String get eventHazardOther => 'Other';

  @override
  String get eventStatusCancelled => 'Cancelled';

  @override
  String get eventStatusOpenEnded => 'No end time yet';

  @override
  String get eventStatusActive => 'In effect';

  @override
  String get eventStatusEnded => 'Ended';

  @override
  String eventReportSerial(int serial) {
    return 'Report $serial';
  }

  @override
  String get eventReportKindIssue => 'Issued';

  @override
  String get eventReportKindUpdate => 'Update';

  @override
  String get eventReportKindCorrect => 'Corrected';

  @override
  String get eventReportKindCancel => 'Cancellation';

  @override
  String get eventReportKindUnknown => 'Unknown';

  @override
  String get eventDetailTitle => 'Event details';

  @override
  String get eventDetailReports => 'All reports';

  @override
  String eventDetailEnds(String time) {
    return 'Ends: $time';
  }

  @override
  String get eventDetailEndsUndetermined => 'not yet set';

  @override
  String get eventDetailShowOriginal => 'Show original';

  @override
  String get eventDetailShowTranslation => 'Show translation';

  @override
  String eventDetailShowAll(int count) {
    return 'Show all ($count)';
  }

  @override
  String get eventDetailShowLess => 'Show less';

  @override
  String get eventDetailEewLatest => 'Latest estimate';

  @override
  String get eventDetailIntensityByArea => 'Intensity by area';

  @override
  String get eventDetailMissingStations => 'Stations not reporting';

  @override
  String get eventDetailTsunamiByArea => 'Forecast by area';

  @override
  String get eventDetailTsunamiObserved => 'Observed';

  @override
  String get eventDetailAffectedAreas => 'Affected areas';

  @override
  String get eventDetailStations => 'Stations';

  @override
  String get eventFactMagnitude => 'Magnitude';

  @override
  String get eventFactDepth => 'Depth';

  @override
  String get eventFactMaxIntensity => 'Max intensity';

  @override
  String get eventFactEpicenter => 'Epicenter';

  @override
  String get eventFactOriginTime => 'Origin time';

  @override
  String get eventFactSerial => 'Report';

  @override
  String get eventFactWaveHeight => 'Wave height';

  @override
  String get eventFactArrivalTime => 'Arrival';

  @override
  String get eventFactRainfall => 'Hourly rain';

  @override
  String get eventFactWindSpeed => 'Wind speed';

  @override
  String get eventFactGust => 'Gust';

  @override
  String get eventFactVisibility => 'Visibility';

  @override
  String get eventFactWaterLevel => 'Water level';

  @override
  String get eventFactWarningLevel => 'Alert level';

  @override
  String get eventFactLightningStrikes => 'Lightning strikes';

  @override
  String get eventFactRoad => 'Road';

  @override
  String get eventFactLocation => 'Location';

  @override
  String get eventFactStation => 'Station';

  @override
  String get eventUntranslatedTag => 'Not translated';

  @override
  String get eventUntranslatedNotice =>
      'This hasn\'t been translated into your language yet, so it\'s shown in the original Chinese.';

  @override
  String get liveUpdateChannelName => 'Live earthquake early warning';

  @override
  String get liveUpdateChannelDescription =>
      'Keeps the latest report and the countdown to the shaking in the status bar, silently.';

  @override
  String get liveUpdateKindWarning => 'Emergency earthquake alert';

  @override
  String get liveUpdateKindForecast => 'Earthquake early warning';

  @override
  String get liveUpdateKindCancelled => 'Cancellation';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial (final)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial (cancelled)';
  }

  @override
  String get liveUpdateSourceCwa => 'CWA';

  @override
  String get liveUpdatePrecisionUsable => 'Usable precision';

  @override
  String get liveUpdatePrecisionLow => 'Low precision';

  @override
  String get liveUpdatePrecisionAssumed => 'Assumed epicentre';

  @override
  String get liveUpdateNoSourceParameters => 'No source parameters estimated';

  @override
  String get liveUpdateLocalRealtime => 'Here · live';

  @override
  String get liveUpdateMaxEstimate => 'Max estimate';

  @override
  String get liveUpdateArrived => 'Arrived';

  @override
  String get liveUpdateCancelledChip => 'Cancelled';

  @override
  String get liveUpdateNotProvided => 'N/A';

  @override
  String get liveUpdateNoteCancelled =>
      'The emergency earthquake alert just issued has been cancelled';

  @override
  String get liveUpdateNoteFinal => 'Watch for further information.';

  @override
  String get liveUpdateNoteSevere =>
      'Special warning: severe shaking is expected. Protect yourself.';

  @override
  String get liveUpdateNoteFirstAlert =>
      'An emergency earthquake alert has been issued. Be alert for strong shaking.';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return 'Strong acceleration was detected, so the estimate is intensity $intensity.';
  }

  @override
  String get liveUpdateNoteDirect =>
      'Intensity estimated directly from real-time data.';

  @override
  String get liveUpdateNoteLowPrecision =>
      'Only a few stations were used, so the epicentre may be imprecise.';

  @override
  String get liveUpdateDisclaimer =>
      'Final results are those published by the CWA';

  @override
  String get liveUpdateIntensityLevelSuffix => '';

  @override
  String get liveUpdateIntensityLowerSuffix => '−';

  @override
  String get liveUpdateIntensityUpperSuffix => '+';

  @override
  String get liveUpdateArrivalLabel => 'Arrival';

  @override
  String get notifyVolumeSection => 'Volume';

  @override
  String get notifyVolumeExplain =>
      'Alarm volume usually still sounds when the phone is silenced or on vibrate. Notification volume follows the phone\'s notification volume and stays quiet when it is silenced.';

  @override
  String get notifyVolumeChoiceAlarm => 'Alarm volume';

  @override
  String get notifyVolumeChoiceNotification => 'Notification volume';

  @override
  String get notifyVolumeChoiceByLevel => 'By alert level';

  @override
  String get notifyVolumeChoiceByLevelDetail =>
      'Major alerts on the alarm volume, the rest on the notification volume';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume (default)';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => 'Dew point';

  @override
  String get homeDetailRainChance => 'Rain chance';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return 'Peak $pop% · Avg humidity $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return 'Rain peak $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return 'Strongest wind $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return 'Feels like $min°–$max°';
  }

  @override
  String get homeDetailElevation => 'Elevation';

  @override
  String homeDetailBeaufort(String level) {
    return 'Force $level';
  }

  @override
  String get moreSectionAccount => 'Account';

  @override
  String get accountTitle => 'ExpTech account';

  @override
  String get accountSignedOut => 'Not signed in';

  @override
  String get accountOptional =>
      'Signing in is optional. Earthquake alerts, weather and notifications all work without an account.';

  @override
  String get accountSignIn => 'Sign in or sign up';

  @override
  String get accountSigningIn => 'Signing in…';

  @override
  String get accountSignInHint =>
      'A browser opens. Enter your email and the code sent to it; there is no password. The first sign-in creates an account.';

  @override
  String accountUserId(String id) {
    return 'User ID $id';
  }

  @override
  String get accountManage => 'Manage account';

  @override
  String get accountDelete => 'Delete account';

  @override
  String get accountDeleteHint =>
      'Opens the website, where the deletion is completed.';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountSignOutTitle => 'Sign out of your ExpTech account?';

  @override
  String get accountSignOutBody =>
      'The sign-in is removed from this phone and its access is revoked.';

  @override
  String get accountSignOutNotRevoked =>
      'Signed out on this phone, but the server could not be reached to revoke its access. You can delete the token named “DPIP” on the account page.';

  @override
  String get accountErrorNetwork =>
      'The sign-in server could not be reached. Check the network and try again.';

  @override
  String get accountErrorServer =>
      'The sign-in server has a problem. Please try again later.';

  @override
  String get accountErrorRejected =>
      'The sign-in did not complete. Please try again.';

  @override
  String get accountErrorTooManyTokens =>
      'This account has reached its API token limit. Delete one you no longer use on the account page, then sign in again.';

  @override
  String get accountErrorNoBrowser => 'No browser could be opened.';

  @override
  String get accountErrorStorage =>
      'This phone could not store the sign-in securely, so you are not signed in.';

  @override
  String get accountErrorExpired =>
      'Your sign-in is no longer valid. Please sign in again.';

  @override
  String get mapEventNoArea => 'This event has no area to mark';

  @override
  String get mapEventAreaFailed => 'Couldn\'t load this event\'s area';

  @override
  String yearReviewTitle(int year) {
    return 'Your $year in Review';
  }

  @override
  String get yearReviewBannerSubtitle => 'See the year you spent with DPIP';

  @override
  String get yearReviewClose => 'Close';

  @override
  String yearReviewIntroHeadline(int year) {
    return 'Your $year in review';
  }

  @override
  String get yearReviewIntroBody =>
      'A year of earthquakes, weather and everything DPIP watched with you.';

  @override
  String get yearReviewTapHint => 'Tap to continue';

  @override
  String get yearReviewPrivacyNote =>
      'Your local data is never uploaded to a server.';

  @override
  String get yearReviewUsageTitle => 'How you used the app';

  @override
  String get yearReviewUsageEmpty =>
      'Nothing recorded yet — see you next year.';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return 'Recording since $date — see you next year.';
  }

  @override
  String get yearReviewUsageOpens => 'App opens';

  @override
  String get yearReviewUsageActiveDays => 'Active days';

  @override
  String get yearReviewUsageMinutes => 'Time in the app';

  @override
  String get yearReviewUsageBusiestHour => 'Busiest hour';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => 'Most opened screen';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => 'Where you went';

  @override
  String get yearReviewTrackEmpty =>
      'Your track is recorded once background location is on.';

  @override
  String get yearReviewTrackKmLabel => 'Distance (km)';

  @override
  String yearReviewTrackLoop(String laps) {
    return '$laps laps around Taiwan';
  }

  @override
  String get yearReviewTrackPlaces => 'Places visited';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => 'Location fixes';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fixes',
      one: '1 fix',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => 'Busiest month';

  @override
  String yearReviewTrackMonth(int month) {
    return 'Month $month';
  }

  @override
  String get yearReviewTrackNorth => 'Northernmost';

  @override
  String get yearReviewTrackSouth => 'Southernmost';

  @override
  String get yearReviewTrackEast => 'Easternmost';

  @override
  String get yearReviewTrackWest => 'Westernmost';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => 'Felt earthquakes';

  @override
  String get yearReviewQuakesEmpty => 'Set your location to see this.';

  @override
  String get yearReviewQuakesFelt => 'Times at intensity 1 or above';

  @override
  String get yearReviewQuakesNone => 'No felt earthquakes this year';

  @override
  String get yearReviewQuakesMaxIntensity => 'Strongest intensity';

  @override
  String get yearReviewQuakesStrongest => 'The strongest one';

  @override
  String get yearReviewQuakesMagnitudeLabel => 'Magnitude';

  @override
  String yearReviewQuakesCity(String city) {
    return 'Counted for $city';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return 'Your $year with DPIP';
  }

  @override
  String get yearReviewSummaryOpens => 'App opens';

  @override
  String get yearReviewSummaryDistance => 'Distance';

  @override
  String get yearReviewSummaryQuakes => 'Felt earthquakes';

  @override
  String get yearReviewSummaryNoData => 'No data yet';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km km';
  }

  @override
  String get yearReviewShare => 'Share';

  @override
  String get yearReviewShareFailed => 'Couldn\'t share. Please try again.';

  @override
  String yearReviewShareSubject(int year) {
    return 'My $year in review';
  }

  @override
  String get yearReviewPlacesTitle => 'Where you stayed';

  @override
  String get yearReviewPlacesTowns => 'Townships visited';

  @override
  String get yearReviewPlacesTopTitle => 'Longest stays';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours h';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town ($city)';
  }

  @override
  String get yearReviewPlacesOvernight => 'Most nights';

  @override
  String get yearReviewPlacesEmpty =>
      'Your stops are recorded once background location is on.';

  @override
  String get yearReviewWeatherTitle => 'Your local weather';

  @override
  String get yearReviewWeatherHottest => 'Hottest';

  @override
  String get yearReviewWeatherColdest => 'Coldest';

  @override
  String get yearReviewWeatherWettest => 'Wettest hour (mm)';

  @override
  String get yearReviewWeatherDays => 'Days recorded';

  @override
  String get yearReviewWeatherEmpty => 'No weather recorded yet';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return 'Recording since $date — see you next year.';
  }

  @override
  String get yearReviewQuakeMonthsTitle => 'Felt earthquakes by month';

  @override
  String get yearReviewQuakeMonthsByMonth => 'Count per month';

  @override
  String get yearReviewQuakeDistribution => 'By intensity';

  @override
  String get yearReviewQuakeLatest => 'Most recent';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => 'Choose a picture';

  @override
  String get yearReviewPictureSummary => 'Overview';

  @override
  String get yearReviewPictureUsage => 'App use';

  @override
  String get yearReviewPicturePlaces => 'Places';

  @override
  String get yearReviewPictureTrack => 'Movement';

  @override
  String yearReviewPictureTrackNote(int month) {
    return 'This picture draws roughly where you went in month $month, to about 1 km. People who see it may work out where you usually are.';
  }

  @override
  String get yearReviewPictureFailed =>
      'Couldn\'t create the picture. Please try again.';

  @override
  String get yearReviewPictureSummaryCaption =>
      'Your whole year on one picture';

  @override
  String get yearReviewPictureUsageCaption => 'The hours you open DPIP';

  @override
  String get yearReviewPicturePlacesCaption =>
      'The townships you went to, on the map';

  @override
  String get yearReviewTaiwanQuakesTitle => 'Earthquakes in Taiwan this year';

  @override
  String get yearReviewTaiwanQuakesCount =>
      'Earthquakes of magnitude 4.0 or higher';

  @override
  String get yearReviewTaiwanQuakesLegend =>
      'Counties show the strongest intensity they felt this year. ✕ marks an epicenter: the stronger the quake, the larger.';

  @override
  String get yearReviewTaiwanQuakesByMonth =>
      'Magnitude 4.0+ earthquakes by month';

  @override
  String get yearReviewTaiwanQuakesEmpty =>
      'Nationwide earthquake data is unavailable';

  @override
  String get yearReviewTaiwanQuakesNone =>
      'No magnitude 4.0 or higher earthquakes this year';
}
