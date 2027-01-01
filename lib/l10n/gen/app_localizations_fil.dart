// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Filipino Pilipino (`fil`).
class AppLocalizationsFil extends AppLocalizations {
  AppLocalizationsFil([String locale = 'fil']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '$lat°N';
  }

  @override
  String get onboardingSkipBody =>
      'Kung walang lokasyon at mga notification, hindi ka maaalertuhan ng DPIP nang real time sa mga lindol at sakuna malapit sa iyo. Maaari mo pa ring ibigay ang mga ito sa ibang pagkakataon sa Settings.';

  @override
  String get rainInterval24h => '24 oras';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return 'Baka huminto ang malakas na ulan sa loob ng $minutes minuto';
  }

  @override
  String get mapTimelineObserved => 'Naobserbahan';

  @override
  String get mapTimelineScrubPaused =>
      'Masyadong mabilis ang pag-drag kaya naka-pause ang frame updates. Bagalan upang magpatuloy.';

  @override
  String get regionSelectTitle => 'Pumili ng rehiyon';

  @override
  String get skyTimeNoon => 'Tanghali';

  @override
  String get radarCountyOutlineSubtitle =>
      'Nananatiling mababasa ang mga hangganan sa ilalim ng radar echo.';

  @override
  String get mapLayerSatelliteB03 => 'Himawari Red (B03)';

  @override
  String get reportFilterIntensity => 'Lakas';

  @override
  String get mapLayerLightning => 'Kidlat';

  @override
  String get restroomTypeMale => 'Palikuran ng lalaki';

  @override
  String get meshtasticLastReceived => 'Huling natanggap';

  @override
  String get reportDetailSortByCounty => 'Ayusin ayon sa lalawigan';

  @override
  String get onboardingPermUnusedApp => 'Panatilihing aktibo ang app';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Pinapahinto ng Android ang mga app na matagal mong hindi binuksan at binabawi ang mga pahintulot ng mga ito, kaya hindi na makakarating ang mga babala sa sakuna sa iyong lugar.';

  @override
  String get onboardingPermBackgroundExec => 'Aktibidad sa background';

  @override
  String get onboardingPermBackgroundExecDesc =>
      'Kapag naka-off, hindi ginigising ang app para iulat ang lokasyon mo.';

  @override
  String get onboardingPermVendorPower => 'Setting ng baterya ng manufacturer';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return 'Hinihinto ng $brand ang background na gawain ng mga app na hindi mo binuksan kamakailan. Hindi ito matutukoy o mababago ng app — pakipayagan nang manu-mano.';
  }

  @override
  String get homeRainTrendScattered => 'Posibleng mahinang ulan';

  @override
  String get meshtasticUptime => 'Oras ng pagtakbo';

  @override
  String get weatherRankingTempExtremes => 'Mga sukdulan ng temperatura';

  @override
  String get themeLight => 'Maliwanag';

  @override
  String get mapTerrainReliefHint => 'Ipakita ang anino ng terrain sa base map';

  @override
  String get meshtasticEmptyMessage => '(walang laman na mensahe)';

  @override
  String get moreSectionRegion => 'Rehiyon';

  @override
  String get mapLayerSatellite => 'Himawari Infrared (B13)';

  @override
  String get aedHoursSaturday => 'Oras sa Sabado';

  @override
  String get moonPhaseNew => 'Bagong buwan';

  @override
  String get notifySectionEew => 'Maagang babala sa lindol';

  @override
  String get mapResetNorth => 'Bumalik sa hilaga';

  @override
  String get rainInterval2d => '2 araw';

  @override
  String get mapTownLabelsHint =>
      'Ipakita ang mga pangalan ng bayan kapag naka-zoom';

  @override
  String get commonCancel => 'Kanselahin';

  @override
  String get notifyOptTsunamiWarning => 'Mga babala sa tsunami lamang';

  @override
  String get mapLayerSatelliteBtdFog => 'Himawari Night Fog';

  @override
  String get moreSectionAdvanced => 'Mas advanced';

  @override
  String get moreSectionMesh => 'Mesh network';

  @override
  String get weatherRankingExtremeRange => 'Saklaw sa araw';

  @override
  String get permissionsTitle => 'Pagsusuri ng pahintulot';

  @override
  String get permissionsAttention => 'May pahintulot na kailangang ayusin';

  @override
  String get permissionsBody =>
      'Kailangan ng DPIP ang mga pahintulot na ito para makapag-alerto agad. Kadalasan, ang dahilan ng hindi dumating na alerto ay isang nawawalang pahintulot.';

  @override
  String get notifySettingsMenu => 'Mga setting ng notipikasyon';

  @override
  String mapAppDefault(String app) {
    return '$app (default)';
  }

  @override
  String get trendRange24h => '24 oras';

  @override
  String get mapLayerStyleJmaTooltip =>
      'Grayscale na base, may kulay sa ibaba ng −40 °C para i-highlight ang taas ng ulap';

  @override
  String get mapLayerRain => 'Ulan';

  @override
  String get mapLayerQpesums => 'Pagtaya ng ulan sa susunod na 1 oras';

  @override
  String get mapOverlaySectionMap => 'Mapa';

  @override
  String get mapTerrainRelief => 'Rehiyebo ng terrain';

  @override
  String get mapLegendCollapse => 'Itago ang alamat';

  @override
  String get updateAvailableTitle => 'May bagong bersyon';

  @override
  String updateAvailableBody(String version) {
    return 'Available na ang bersyon $version.';
  }

  @override
  String get updateAvailableStoreBody =>
      'May bagong update na available sa store.';

  @override
  String get updateSkip => 'Laktawan muna';

  @override
  String get updateViewChangelog => 'Tingnan ang mga pagbabago';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play Store';

  @override
  String get updateDownload => 'I-download';

  @override
  String get updateNow => 'I-update ngayon';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return 'Mula $from papuntang $to';
  }

  @override
  String get changelogShowSnapshots => 'Ipakita ang snapshot';

  @override
  String get changelogTitle => 'Changelog';

  @override
  String get reportFilterOrderDesc => 'Pababa';

  @override
  String get meshtasticExcludeMqttSubtitle =>
      'Mga node na konektado sa internet, hindi naririnig sa radyo';

  @override
  String get reportFilterIntensityInfoTitle =>
      'Bagong at lumang intensity scale';

  @override
  String get mapLayerTyphoon => 'Bagyo';

  @override
  String get radarOverlayMenuTooltip => 'Mga opsyon sa layer ng radar';

  @override
  String get meshtasticNodes => 'Mga node';

  @override
  String get meshtasticSend => 'Ipadala';

  @override
  String get typhoonOverlayStormL7Tooltip =>
      'Larangan ng hangin sa antas 7 + average circle (lila)';

  @override
  String get aedType => 'Uri';

  @override
  String get termsOfService => 'Mga Tuntunin ng Serbisyo';

  @override
  String get typhoonLegendCircle25 => 'Storm circle (L10)';

  @override
  String get sponsorTitle => 'Suportahan ang DPIP';

  @override
  String get mapNavSatellite => 'Satellite';

  @override
  String homeRainTrendUpdated(String time) {
    return 'Na-update $time';
  }

  @override
  String get onboardingNext => 'Susunod';

  @override
  String get weatherRankingMergeTown => 'Bayan';

  @override
  String get mapLayerMonitor => 'Seismic Monitor';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'Opisyal na DPIP Threads';

  @override
  String get moreInstagram => 'Opisyal na DPIP Instagram';

  @override
  String get moreFacebook => 'Opisyal na DPIP Facebook page';

  @override
  String get sponsorSubscriptions => 'Mga subscription';

  @override
  String typhoonValueLon(String lon) {
    return '$lon°E';
  }

  @override
  String get skyTime => 'Oras ng langit';

  @override
  String get weatherModeCloudy => 'Maulap';

  @override
  String get skyTimeDusk => 'Takipsilim';

  @override
  String get meshtasticFirmware => 'Firmware';

  @override
  String get reportFilterDateEndNote => 'End day: through 24:00（Taipei）';

  @override
  String get reportFilterSortMagnitude => 'Magnitude';

  @override
  String get meshtasticSilent => 'Tahimik';

  @override
  String get mapLayerCategoryEarthquake => 'Lindol at tsunami';

  @override
  String get mapLayerSatelliteB12 => 'Himawari Ozone (B12)';

  @override
  String get restroomCategoryOther => 'Iba pa';

  @override
  String homeForecastHighLow(String high, String low) {
    return 'T $high°C · B $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => 'Buksan ang mga setting';

  @override
  String get mapLegendExpand => 'Alamat';

  @override
  String get monitorIntensityRanking => 'Ranggo ng intensity';

  @override
  String get eewNone => 'Walang aktibong maagang babala sa lindol';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => 'Mga abiso at babala sa tsunami';

  @override
  String get meshtasticLayerOptions => 'Mga opsyon sa node';

  @override
  String get onboardingAgreeContinue => 'Sumang-ayon at magpatuloy';

  @override
  String get commonRetry => 'Subukan Muli';

  @override
  String get meshtasticNodeId => 'Node ID';

  @override
  String reportDetailNumbered(String number) {
    return 'Blg. $number Makabuluhang Naramdamang Lindol';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => 'May average circle';

  @override
  String get disasterMapOverlayRestroomTooltip =>
      'Ipakita ang mga pampublikong palikuran';

  @override
  String get weatherRankingTitle => 'Mga ranggo ng obserbasyon';

  @override
  String get homeRainTrendHeavySustained =>
      'Tuloy-tuloy na malakas na ulan sa susunod na oras';

  @override
  String get notifySectionTsunami => 'Tsunami';

  @override
  String get restroomCategoryPark => 'Parke';

  @override
  String get moreLinkOpenFailed => 'Hindi mabuksan ang link';

  @override
  String get themeDark => 'Madilim';

  @override
  String get sponsorRestore => 'Ibalik ang mga pagbili';

  @override
  String get meshtasticChannelWorking => 'Ini-set up ang DPIP channel…';

  @override
  String get meshtasticRegionSwitch => 'Lumipat sa TW';

  @override
  String get meshtasticTraffic => 'Trapiko';

  @override
  String get mapLayerStyleBdTooltip =>
      'Dvorak BD curve — ang stepped grayscale para sa pagsusuri ng lakas ng bagyo';

  @override
  String get disasterMapOverlayAedTooltip => 'Ipakita ang mga lokasyon ng AED';

  @override
  String get mapLayerHumidity => 'Halumigmig';

  @override
  String get mapLayerSatelliteTransparentNight =>
      'Gabing transparent, makikita ang basemap';

  @override
  String get meshtasticScanning => 'Nag-scan…';

  @override
  String regionSelectFull(int max) {
    return 'Maaari kang mag-save ng hanggang $max na rehiyon';
  }

  @override
  String get meshtasticNewMessages => 'BAGO';

  @override
  String get meshtasticBatteryHistory => 'Kasaysayan ng baterya';

  @override
  String get meshtasticStatAvg => 'avg';

  @override
  String get meshtasticStatPeak => 'peak';

  @override
  String get meshtasticStatDrain => 'ubos';

  @override
  String get meshtasticStatEta => 'tatagal';

  @override
  String get meshtasticStatFull => 'puno sa';

  @override
  String get meshtasticStatTrend => 'trend';

  @override
  String get meshtasticStatCharging => 'nagcha-charge';

  @override
  String get meshtasticStatStable => 'stable';

  @override
  String get meshtasticNodesTotal => 'Kilala';

  @override
  String get meshtasticNodesOnline => 'Online';

  @override
  String get meshtasticRx => 'Natanggap';

  @override
  String get meshtasticTx => 'Naipadala';

  @override
  String get meshtasticNodesHistory => 'Kasaysayan ng node';

  @override
  String get meshtasticTrafficHistory => 'Kasaysayan ng trapiko';

  @override
  String meshtasticEtaHours(int n) {
    return '~$n oras';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '~$n araw';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'Opisyal na website ng ExpTech';

  @override
  String get navMore => 'Higit Pa';

  @override
  String get meshtasticDpipChannel => 'DPIP channel';

  @override
  String get disasterMapOverlaySectionLayers => 'Mga layer';

  @override
  String get mapLayerSatelliteB05 => 'Himawari Near-Infrared (B05)';

  @override
  String get typhoonLabelNe => 'NE';

  @override
  String get meshtasticCopied => 'Nakopya ang mensahe';

  @override
  String get reportListEmpty => 'Walang ulat ng lindol';

  @override
  String get reportListEnd => 'Dulo ng listahan';

  @override
  String get mapLayerSatelliteTruecolor => 'Himawari True Color';

  @override
  String get typhoonOverlaySectionExtra => 'Mga overlay';

  @override
  String get eewSWave => 'S wave';

  @override
  String get meshtasticBusyTitle => 'May ibang app na gumagamit ng radyong ito';

  @override
  String get restroomCategoryCultural => 'Pook na pangkultura';

  @override
  String get typhoonLabelWind => 'Max. sustained wind malapit sa gitna';

  @override
  String get radarGlobalOutlineHint => 'Panlabas na balangkas ng bawat bansa';

  @override
  String get notifyEvacuation => 'Impormasyon sa sakuna';

  @override
  String get typhoonLegendCircle15 => 'Gale circle (L7)';

  @override
  String get dataSectionAstronomy => 'Astronomiya';

  @override
  String get homeRainTrendLightSustained =>
      'Tuloy-tuloy na mahinang ulan sa susunod na oras';

  @override
  String get commonError => 'May Nangyaring Mali';

  @override
  String get moonPhaseWaningCrescent => 'Lumiit na gasuklay';

  @override
  String get meshtasticPower => 'Kuryente';

  @override
  String get mapTimelineNow => 'Ngayon';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => 'Pahina ng Ulat';

  @override
  String get trendRange7d => '7 araw';

  @override
  String typhoonWarningAreas(String areas) {
    return 'Mga lugar: $areas';
  }

  @override
  String get rainIntervalSection => 'Window ng oras';

  @override
  String get notifyTitle => 'Mga Notipikasyon';

  @override
  String get meshtasticTxPower => 'TX power';

  @override
  String get restroomCategoryLabel => 'Kategorya';

  @override
  String get sponsorRestoring => 'Ibinabalik ang mga pagbili…';

  @override
  String get sponsorIntro =>
      'Nakatuon ang DPIP sa pagbibigay ng real-time na impormasyon sa pag-iwas sa sakuna, nang walang ad o iba pang modelo ng kita. Tumutulong ang inyong suporta na mapanatili ang mga server at magpatuloy sa pagbuo.';

  @override
  String get typhoonLabelStormAvg => 'Avg. radius ng Beaufort 10 na hangin';

  @override
  String get restroomCategoryCommercial => 'Komersyal na establisyimento';

  @override
  String get aedRegion => 'Rehiyon';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return 'Baka huminto ang mahinang ulan sa loob ng $minutes minuto';
  }

  @override
  String get reportDetailInfo => 'Mga Detalye';

  @override
  String get mapNavWind => 'Hangin';

  @override
  String get windForecastOverlayMenuTooltip =>
      'Mga opsyon sa layer ng pagtataya ng hangin';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute min';
  }

  @override
  String get rainInterval6h => '6 oras';

  @override
  String get restroomTypeUnspecified => 'Hindi natukoy';

  @override
  String get typhoonOverlayProbabilityHint => 'Itinatago ang forecast cone';

  @override
  String get mapLayerSatelliteGlobalOutline => 'Border ng bansa';

  @override
  String get mapNavTemperature => 'Temperatura';

  @override
  String get typhoonLegendForecastPoint => 'Punto ng forecast';

  @override
  String get reportListYesterday => 'Kahapon';

  @override
  String get moreSectionLinks => 'Mga Link';

  @override
  String get feedOffline => 'Nawala ang koneksyon';

  @override
  String freshnessSavedCopy(String age) {
    return 'Hindi makakonekta · ipinapakita ang datos mula $age na ang nakalipas';
  }

  @override
  String get freshnessSavedCopyUnknownAge =>
      'Hindi makakonekta · ipinapakita ang naka-save na datos';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minuto',
      one: '1 minuto',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count oras',
      one: '1 oras',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count araw',
      one: '1 araw',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => 'Nire-replay';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => 'Display';

  @override
  String get rainInterval3d => '3 araw';

  @override
  String get defaultMapLayerSubtitle =>
      'Bubukas ang tab ng Mapa sa layer na ito. Susunod ang icon at label ng bottom navigation.';

  @override
  String get aedDescription => 'Tala';

  @override
  String get typhoonOverlayWeatherRadarTooltip =>
      'Radar echo na pinakamalapit sa oras ng bulletin ng bagyo';

  @override
  String get onboardingPermLocationDesc =>
      'Itutok ang mga alerto sa kinaroroonan mo.';

  @override
  String get mapLayerSatelliteB16 => 'Himawari CO₂ (B16)';

  @override
  String get homeActiveEventsEmpty => 'Walang aktibong event';

  @override
  String get typhoonLabelPosition => 'Lokasyon ng gitna';

  @override
  String get weatherRankingBy => 'Ayon sa';

  @override
  String get typhoonIntensityMild => 'Mahinang bagyo';

  @override
  String get windForecastGlobalOutlineHint =>
      'Panlabas na balangkas ng bawat bansa';

  @override
  String get rainInterval1h => '1 oras';

  @override
  String get eewLocalIntensity => 'Tantiya sa lokasyon';

  @override
  String get mapLayerRadar => 'Composite Radar Reflectivity';

  @override
  String get restroomCategoryReligious => 'Relihiyosong lugar';

  @override
  String get meshtasticRole => 'Role';

  @override
  String get mapLayerSatelliteCloudCloudy => 'Maulap';

  @override
  String get skyTimeSunrise => 'Paosmkat ng araw';

  @override
  String get meshtasticJumpToLatest => 'Pumunta sa pinakabago';

  @override
  String get meshtasticNoMessages => 'Wala pang mensahe';

  @override
  String get onboardingPermNotifyDesc =>
      'Ihatid ang mga alerto sa lindol, panahon, at sakuna sa sandaling maganap ang mga ito.';

  @override
  String get radarTownOutline => 'Mga hangganan ng bayan';

  @override
  String get mapLayerStyleSection => 'Estilo ng kulay';

  @override
  String get disasterMapOverlayMenuTooltip => 'Mga layer ng disaster map';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => 'Kamakailang narinig';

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
      'Maaliwalas = transparent, makikita ang basemap';

  @override
  String get mapOverlaySectionReference => 'Layer ng sanggunian';

  @override
  String get mapLayerSatelliteB02 => 'Himawari Green (B02)';

  @override
  String get weatherRankingEmpty => 'Walang obserbasyon na iraranggo';

  @override
  String get notifySectionOther => 'Iba pa';

  @override
  String get weatherRankingCurrent => 'Kasalukuyan';

  @override
  String get weatherRankingLatest => 'Pinakabago';

  @override
  String get weatherRankingPickTime => 'Pumili ng oras ng datos';

  @override
  String get weatherRankingRainMissingAt =>
      'Walang datos ng ulan sa oras na ito';

  @override
  String weatherRankingMeta(String time, int count) {
    return 'Oras ng datos: $time\n$count istasyon';
  }

  @override
  String get onboardingTermsAgree =>
      'Nabasa ko na at sumasang-ayon ako sa Mga Tuntunin ng Serbisyo';

  @override
  String get mapLayerSatelliteTransparentNoVegetation =>
      'Sa ibaba ng 0.1 = transparent (walang vegetation)';

  @override
  String get notifyOptLocalIntensity4 => 'Lokal na intensidad 4 pataas';

  @override
  String get eewArrived => 'Dumating';

  @override
  String get meshtasticNoDevices => 'Walang nahanap na Meshtastic device';

  @override
  String get mapLayerCategoryLife => 'Pang-araw-araw na buhay';

  @override
  String get reportFilterSortIntensity => 'Lakas';

  @override
  String get meshtasticStateDisconnected => 'Naka-disconnect';

  @override
  String get typhoonIntensityIntense => 'Malakas na bagyo';

  @override
  String get mapLayerOrderTitle => 'Ayusin ang ayos ng layer';

  @override
  String get mapLayerShow => 'Ipakita ang layer';

  @override
  String get mapLayerHide => 'Itago ang layer';

  @override
  String get mapLayerShowAll => 'Ipakita lahat';

  @override
  String get mapLayerHideAll => 'Itago lahat';

  @override
  String get dpmYes => 'Oo';

  @override
  String get meshtasticNoHistory => 'Kulang pa sa history';

  @override
  String get reportDetailLocalIntensityUnavailable =>
      'Walang datos ng intensity';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => 'Lalim';

  @override
  String get onboardingScrollHint => 'Mag-scroll pababa para magpatuloy';

  @override
  String get mapNavQpesums => 'Pagtaya';

  @override
  String get notifyAdvisory => 'Mga advisory sa panahon';

  @override
  String get reportFilterReset => 'I-reset';

  @override
  String get mapLayerSatelliteMndwi => 'Himawari MNDWI';

  @override
  String get typhoonOverlaySectionStorm => 'Hanging bagyo';

  @override
  String get moonPhaseFull => 'Kabilugan ng buwan';

  @override
  String meshtasticBinaryPayload(String size) {
    return 'Binary na data · $size';
  }

  @override
  String get moonPhaseWaningGibbous => 'Humihinang bilog';

  @override
  String get replayEewWaiting => 'Wala pang alerto para sa oras na ito';

  @override
  String get replayEewRetrying =>
      'Hindi na-load ang datos ng alerto — sinusubukang muli';

  @override
  String get replayEewUnavailable =>
      'Pansamantalang hindi available ang datos ng alerto';

  @override
  String get replayEewNone => 'Walang nakitang alerto sa replay na ito';

  @override
  String get replayEewNoneDetail =>
      'Na-sample ang simula, gitna, at huli ng pangyayari';

  @override
  String get reportFilterIntensityInfoModernTitle => 'Bago (mula 2020)';

  @override
  String typhoonDataTime(String time) {
    return 'Oras ng datos';
  }

  @override
  String get restroomTypeAccessible => 'Palikurang may accessibility';

  @override
  String get moreSectionAbout => 'Tungkol';

  @override
  String get meshtasticSelectDevice => 'Pumili ng radyo';

  @override
  String get onboardingIntroBody =>
      'Ang DPIP ang iyong kasama sa pag-iwas sa sakuna. Pinagsasama-sama nito ang mga maagang babala sa lindol, ulat ng lindol, panahon, at impormasyon sa panganib, at inaalertuhan ka sa sandaling mahalaga ito.\n\n• Mga lindol: mga maagang babala, ulat ng intensidad, at detalyadong ulat\n• Panahon: real-time na mensahe ng kulog at kidlat at mga advisory sa panahon\n• Impormasyon sa tsunami at sakuna\n\nSusunod, hihilingin naming basahin mo ang Mga Tuntunin ng Serbisyo at magbigay ng ilang pahintulot para maprotektahan ka ng DPIP nang real time.';

  @override
  String get shelterCapacityLabel => 'Kapasidad';

  @override
  String get reportShareTitle => 'Larawan ng lindol para sa pagbabahagi';

  @override
  String get reportSharePreview => 'Preview ng larawan ng lindol';

  @override
  String get reportSharePreviewUpdating => 'Ina-update ang preview ng larawan';

  @override
  String get reportShareFormat => 'Format';

  @override
  String get reportShareStoryFormat => 'Story';

  @override
  String get reportSharePostFormat => 'Post sa social media';

  @override
  String get reportShareLandscapeFormat => 'Pahalang';

  @override
  String get reportShareMapMode => 'Mapa';

  @override
  String get reportShareTheme => 'Hitsura';

  @override
  String get reportShareFollowApp => 'Sundin ang app';

  @override
  String get reportShareNoMap => 'Walang mapa';

  @override
  String get reportShareCluster => 'Mga grupo';

  @override
  String get reportShareStations => 'Mga istasyon';

  @override
  String get reportShareTowns => 'Mga bayan';

  @override
  String get reportDetailImageSaveSettingsRequired =>
      'Payagan ang access sa mga larawan sa Mga Setting, saka subukang mag-save muli.';

  @override
  String get reportDetailImageSaveRestricted =>
      'Nililimitahan ng device mo ang access sa mga larawan.';

  @override
  String get reportDetailImageSaveUnavailable =>
      'Hindi puwedeng mag-save sa mga larawan sa device na ito.';

  @override
  String get reportShareInstagram => 'Instagram Stories';

  @override
  String get reportShareInstagramAccessibility =>
      'Ibahagi sa Instagram Stories';

  @override
  String get reportShareInstagramUnavailable =>
      'Kasalukuyang hindi magagamit ang Instagram Stories sa device na ito.';

  @override
  String get reportShareInstagramOpened =>
      'Binuksan ang Instagram. Tingnan ang larawan sa editor ng Stories.';

  @override
  String get reportShareInstagramLaunchFailed =>
      'Hindi mabuksan ang Instagram Stories. Subukan ulit.';

  @override
  String get reportShareOtherMethods => 'Iba pang paraan ng pagbabahagi';

  @override
  String get reportShareExporting => 'Inie-export ang larawan';

  @override
  String get reportShareSend => 'Ibahagi';

  @override
  String get reportShareCopy => 'Kopyahin';

  @override
  String get reportShareSave => 'I-save';

  @override
  String get reportShareCopied => 'Nakopya na ang larawan';

  @override
  String get reportShareCopyFailed => 'Hindi makopya ang larawan';

  @override
  String get reportShareUnsupportedLanguage =>
      'Traditional Chinese (Taiwan) pa lang ang sinusuportahan ng mga larawang ito.';

  @override
  String get reportShareUnsupportedReport =>
      'Kulang ang beripikadong datos ng ulat para makagawa ng larawan.';

  @override
  String get reportShareRendererUnavailable =>
      'Hindi available ang native na tagagawa ng larawan sa bersyong ito.';

  @override
  String get reportShareRendererIncompatible =>
      'Hindi suportado ng native renderer ang format na ito.';

  @override
  String get reportShareCoverageTitle => 'Labas sa saklaw ng mapa';

  @override
  String get reportShareCoverageMessage =>
      'Ang saklaw ng mapa ng ulat ng lindol na ito ay nasa labas ng suportadong lugar. Maaari mo pa ring ibahagi ang impormasyon gamit ang information card.';

  @override
  String get reportShareSwitchToInformationCard =>
      'Lumipat sa 4:5 information card';

  @override
  String get reportShareTimeout =>
      'Naubos ang oras sa paggawa ng larawan. Subukan ulit.';

  @override
  String get reportShareRenderFailed =>
      'Hindi nagawa ang larawan ng lindol. Subukan ulit.';

  @override
  String get reportShareExportFailed =>
      'Hindi mabuksan ang menu ng pagbabahagi. Subukan ulit.';

  @override
  String get reportDetailImage => 'Larawan ng Ulat';

  @override
  String get reportDetailIntensityMap =>
      'Mapa ng mga linyang magkakapareho ang tindi ng lindol';

  @override
  String get reportDetailPgaMap =>
      'Mapa ng pinakamataas na akselerasyon ng lupa';

  @override
  String get reportDetailPgvMap => 'Mapa ng pinakamataas na bilis ng lupa';

  @override
  String get reportDetailIntensityMapUnavailable =>
      'Wala pang mapa ng mga linyang magkakapareho ang tindi ng lindol';

  @override
  String get reportDetailPgaMapUnavailable =>
      'Wala pang mapa ng pinakamataas na akselerasyon ng lupa';

  @override
  String get reportDetailPgvMapUnavailable =>
      'Wala pang mapa ng pinakamataas na bilis ng lupa';

  @override
  String get reportDetailImageLoadFailed =>
      'Hindi ma-load ang larawan. Pakisubukan ulit.';

  @override
  String get reportDetailImageRetry => 'Subukan ulit';

  @override
  String get meshtasticStateConfiguring => 'Kino-configure…';

  @override
  String get typhoonLabelGaleAvg => 'Avg. radius ng Beaufort 7 na hangin';

  @override
  String get onboardingPermNotify => 'Mga Notipikasyon';

  @override
  String get meshtasticClearMessages => 'I-clear ang mga mensahe';

  @override
  String get meshtasticNotifyMessages => 'Mag-notify sa mga bagong mensahe';

  @override
  String get defaultMapLayerSettings => 'Default na layer ng mapa';

  @override
  String get mapRecenterTaiwanTitle => 'I-center sa Taiwan';

  @override
  String get mapRecenterTaiwanSubtitle =>
      'Ipakita muli ang buong Taiwan tuwing bubuksan ang mapa';

  @override
  String get eewSourceSettings => 'Pinagmulan ng EEW';

  @override
  String get eewSourceSubtitle =>
      'Piliin kung aling mga ahensya ang ipapakitang paunang babala sa lindol.';

  @override
  String get eewSourceAll => 'Lahat ng pinagmulan';

  @override
  String get eewSourceAllDescription =>
      'Ipakita ang paunang babala sa lindol mula sa bawat ahensyang naglalabas nito.';

  @override
  String get eewSourceCwaOnly => 'CWA lang';

  @override
  String get eewSourceCwaOnlyDescription =>
      'Ipakita lamang ang paunang babala sa lindol na inilabas ng Central Weather Administration (CWA) ng Taiwan.';

  @override
  String get moreSectionNotify => 'Mga Abiso';

  @override
  String get notifyUnavailable =>
      'Hindi pa handa ang push notifications — subukan muli mamaya.';

  @override
  String get mapLayerOrderReset => 'I-reset ang ayos';

  @override
  String get weatherRankingMergeCounty => 'Lalawigan';

  @override
  String get moreSectionApp => 'Kunin ang app';

  @override
  String get moreSectionBeta => 'Bersyon ng pagsubok';

  @override
  String get moreAndroidBeta => 'Bersyon ng pagsubok sa Android';

  @override
  String get moreTestFlight => 'Bersyon ng pagsubok sa iOS (TestFlight)';

  @override
  String get moreSectionPartners => 'Mga kasosyo';

  @override
  String get morePartnersNote =>
      'Nakaayos ayon sa tamang panahon ng pakikipagtulungan. Salamat sa mga indibidwal at kompanyang nag-ambag sa paghahanda sa kalamidad; ang kanilang kontribusyon ang nagbigay-daan sa DPIP.';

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
      'Antas 0–7 lang; walang 5−/5+/6−/6+.';

  @override
  String get mapLayerSatelliteSst => 'Himawari Sea Surface Temperature';

  @override
  String get qpesumsOverlayMenuTooltip =>
      'Mga opsyon sa layer ng pagtataya ng pag-ulan';

  @override
  String get mapTimelineFuture => 'Hinaharap';

  @override
  String get typhoonLegendCircleAvg => 'Average circle';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth km';
  }

  @override
  String get typhoonLabelSe => 'SE';

  @override
  String get radarTownOutlineHint => 'Mas pinong hati';

  @override
  String eewCountdown(int seconds) {
    return '$seconds segundo';
  }

  @override
  String get typhoonLabelGust => 'Pinakamalakas na bugso';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => 'Mga Tuntunin ng Paggamit';

  @override
  String get restroomTypeGenderNeutral => 'Palikurang neutral sa kasarian';

  @override
  String get notifyThunderstorm => 'Mga alerto sa kulog at kidlat';

  @override
  String get skyTimeGolden => 'Gintong oras';

  @override
  String get moonAge => 'Edad ng buwan';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable =>
      'Pumili ng bayan para makita ang forecast';

  @override
  String get mapLayers => 'Mga Layer';

  @override
  String get mapImmersive => 'Immersive na mapa';

  @override
  String get mapImmersiveExit => 'Lumabas sa immersive mode';

  @override
  String get meshtasticHardware => 'Hardware';

  @override
  String get languageSettings => 'Wika';

  @override
  String get language => 'Wika';

  @override
  String homeForecastFeelsLike(String temp) {
    return 'Pakiramdam $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => 'Naka-align sa oras ng bulletin';

  @override
  String get skyTimeDawn => 'Bukang-liwayway';

  @override
  String get skyTimeAfternoon => 'Hapon';

  @override
  String get meshtasticLastHeard => 'Huling narinig';

  @override
  String get typhoonWarningTitle => 'Babala ng bagyo';

  @override
  String get moreSourceCode => 'Source code';

  @override
  String get mapLayerCategoryWeather => 'Obserbasyon sa panahon';

  @override
  String get mapLayerSatelliteB09 => 'Himawari Mid Water Vapour (B09)';

  @override
  String get windForecastTownOutlineHint => 'Ang mas pinong mesh';

  @override
  String get mapLayerSatelliteCloudmask => 'Himawari Cloud Mask';

  @override
  String get mapAppCopyCoordinates => 'Kopyahin ang coordinates';

  @override
  String get reportFilterIntensityInfoIntro =>
      'Pinalitan ng CWA ang intensity scale noong 1 Ene 2020 (oras ng Taipei).';

  @override
  String get mapNavEarthquake => 'Lindol';

  @override
  String get restroomGradeAverage => 'Katamtaman';

  @override
  String get mapLayerSatelliteBtdCo2 => 'Himawari Cirrus / Cloud Height';

  @override
  String get onboardingPermBackgroundDesc =>
      'Payagan ang \"Always\" para patuloy kang matukoy ng mga alerto kahit sarado ang app.';

  @override
  String get mapTimelineForecast => 'Pagtaya';

  @override
  String get restroomTypeLabel => 'Uri';

  @override
  String get navEarthquake => 'Lindol';

  @override
  String get typhoonOverlayStormL10Tooltip =>
      'Larangan ng hangin sa antas 10 + average circle (dilaw)';

  @override
  String get moonPhaseWaxingGibbous => 'Lumalaking bilog';

  @override
  String get reportDetailTitle => 'Ulat ng Lindol';

  @override
  String get moreTremReport => 'Ulat ng pagtukoy ng TREM';

  @override
  String weatherDataTime(String station, String time) {
    return '$station · Oras ng datos $time';
  }

  @override
  String get meshtasticNoNodes => 'Wala pang narinig na node';

  @override
  String get meshtasticViaMqtt => 'Sa pamamagitan ng MQTT (internet)';

  @override
  String get radarCountyOutline => 'Mga hangganan ng lalawigan';

  @override
  String get commonClose => 'Isara';

  @override
  String get restroomGradeLabel => 'Baitang';

  @override
  String get rainIntervalNow => 'Ngayon';

  @override
  String get changelogCurrentVersion => 'Kasalukuyan';

  @override
  String get typhoonLabelPressure => 'Central pressure';

  @override
  String get typhoonOverlayForecastCalloutsTooltip =>
      'Ipakita ang mga detalye ng forecast point kapag naka-zoom';

  @override
  String get aedOpenRemark => 'Tala sa oras';

  @override
  String get onboardingPermsBody =>
      'Para maalertuhan ka ng DPIP sa sandaling maganap ang sakuna, mangyaring ibigay ang mga sumusunod. Maaari mo itong baguhin anumang oras sa mga setting ng system.';

  @override
  String get typhoonOverlaySectionWeather => 'Weather underlay';

  @override
  String get notifyOptWeatherLocal => 'Kasalukuyang lokasyon lamang';

  @override
  String get mapNavRain => 'Ulan';

  @override
  String get moonDays => 'araw';

  @override
  String mapLegendUnit(String unit) {
    return 'Yunit: $unit';
  }

  @override
  String get weatherModeClear => 'Maaliwalas';

  @override
  String get meshtasticRadio => 'Radyo';

  @override
  String get commonEmpty => 'Walang Maipakita';

  @override
  String get mapLayerSatelliteB01 => 'Himawari Blue (B01)';

  @override
  String get meshtasticExternalPower => 'Panlabas na kuryente';

  @override
  String get moonPhaseLastQuarter => 'Huling sangkapat';

  @override
  String get reportFilterOrderAsc => 'Pataas';

  @override
  String get reportFilterApply => 'I-apply';

  @override
  String get reportDetailImageUnavailable =>
      'Wala pang available na larawan ng ulat';

  @override
  String get reportDetailImageSave => 'I-save ang larawan';

  @override
  String get reportDetailImageSaved => 'Nai-save sa mga larawan';

  @override
  String get reportDetailImageSaveFailed => 'Hindi ma-save ang larawan';

  @override
  String get reportDetailImageSavePermissionDenied =>
      'Payagan ang access sa mga larawan upang ma-save';

  @override
  String get reportDetailReplay => 'I-replay';

  @override
  String get mapLayerRestroom => 'Pampublikong Palikuran';

  @override
  String get restroomCategoryWelfare => 'Institusyon ng kapakanan';

  @override
  String get restroomGradeExcellent => 'Napakahusay';

  @override
  String get meshtasticLastSent => 'Huling ipinadala';

  @override
  String get meshtasticName => 'Pangalan';

  @override
  String get meshtasticScan => 'I-scan';

  @override
  String get mapLayerCategoryForecast => 'Numerical forecast';

  @override
  String get meshtasticChannelFailed => 'Hindi ma-set up ang DPIP channel';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get mapLayerSatelliteNdvi => 'Himawari NDVI';

  @override
  String get typhoonLegendForecast => 'Tinatayang landas';

  @override
  String typhoonValueHpa(String n) {
    return '$n hPa';
  }

  @override
  String get weatherPrecipitation => 'Pag-ulan';

  @override
  String get moonNextFullMoon => 'Susunod na kabilugan';

  @override
  String get dpmSheetEmpty => 'I-tap ang marker sa mapa para sa detalye';

  @override
  String get onboardingSkipLeave => 'Laktawan pa rin';

  @override
  String get aedPlaceDesc => 'Lokasyon ng paglagay';

  @override
  String get onboardingSkipTitle => 'Hindi pa naibibigay ang mga pahintulot';

  @override
  String get restroomTypeFamily => 'Palikuran ng pamilya';

  @override
  String typhoonValueKm(String n) {
    return '$n km';
  }

  @override
  String get onboardingPermBattery => 'Exemption sa baterya';

  @override
  String get typhoonLabelNw => 'NW';

  @override
  String get moonPhaseWaxingCrescent => 'Lumalaking gasuklay';

  @override
  String get restroomCategoryLeisure => 'Lugar ng libangan';

  @override
  String get mapLayerTemperature => 'Temperatura';

  @override
  String get aedCategory => 'Kategorya';

  @override
  String get meshtasticChannels => 'Mga channel';

  @override
  String get monitorSpectrogramHint =>
      'May naramdamang lindol? Tingnan ang spectrogram';

  @override
  String get monitorWaiting => 'Naghihintay ng data…';

  @override
  String get typhoonOverlayForecastCallouts => 'Forecast tooltips';

  @override
  String get reportDetailEpicenter => 'Coordinates ng Epicenter';

  @override
  String get meshtasticVoltage => 'Boltahe';

  @override
  String get mapLayerMeshtasticSubtitle =>
      'LoRa mesh nodes na narinig ng radyo mo';

  @override
  String get mapLayerWind => 'Hangin';

  @override
  String get reportDetailMagnitude => 'Magnitude';

  @override
  String get reportDetailAreaIntensity => 'Intensity ayon sa lugar';

  @override
  String get rainInterval12h => '12 oras';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => 'Monitor ng malakas na paggalaw';

  @override
  String get onboardingStart => 'Maosmmula';

  @override
  String sponsorPerMonth(String price) {
    return '$price / buwan';
  }

  @override
  String get mapLayerPressure => 'Presyon';

  @override
  String get mapLayerSatelliteB04 => 'Himawari Near-Infrared (B04)';

  @override
  String get mapLayerSatelliteTransparentZero =>
      'Zero difference = transparent (walang signal)';

  @override
  String get shelterIndoorLabel => 'Silungan sa loob';

  @override
  String get notifyOptOff => 'Naka-off';

  @override
  String get reportFilterSortTime => 'Oras';

  @override
  String get mapLayerSatelliteCloudProbablyClear => 'Malamang maaliwalas';

  @override
  String get weatherModeThunderstorm => 'Kulog at Kidlat';

  @override
  String get homeViewOnMap => 'Tingnan sa mapa';

  @override
  String get reportFilterIntensityInfoLegacyTitle => 'Luma (bago ang 2020)';

  @override
  String get typhoonLabelSpeed => 'Bilis ng paggalaw';

  @override
  String mapAppOpenFailed(String app) {
    return 'Hindi mabuksan ang $app';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB composite (JMA recipe)';

  @override
  String get meshtasticReceived => 'Natanggap';

  @override
  String get weatherRankingExtremeLow => 'Pinakamababa ngayong araw';

  @override
  String get mapLayerSatelliteB10 => 'Himawari Lower Water Vapour (B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => 'Malamang maulap';

  @override
  String get mapLayerSatelliteTransparentNoWater =>
      '≤ 0 = transparent (walang tubig)';

  @override
  String get shelterCategoryLabel => 'Mga uri ng kalamidad';

  @override
  String get meshtasticStateConnecting => 'Kumokonekta…';

  @override
  String get moonTitle => 'Buwan';

  @override
  String get weatherRankingGust => 'Bugso';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => 'Katayuan ng server';

  @override
  String get notifySectionWeather => 'Panahon';

  @override
  String get meshtasticPreset => 'Modem preset';

  @override
  String get dataSectionSeismic => 'Seismic';

  @override
  String get changelogBodyEmpty => 'Walang tala para sa release na ito.';

  @override
  String get changelogOpenOnGitHub => 'Tingnan sa GitHub';

  @override
  String get radarGlobalOutline => 'Mga hangganan ng bansa';

  @override
  String get notifyEew => 'Emergency na alerto sa lindol';

  @override
  String get regionNationwide => 'Bansa';

  @override
  String get regionCurrent => 'Lokasyon';

  @override
  String get meshtasticNotConnected => 'Hindi konektado sa radyo';

  @override
  String get weatherModeSnow => 'Niyebe';

  @override
  String get mapLayerMeshtastic => 'Meshtastic nodes';

  @override
  String get moreDeveloper => 'Impormasyon sa debug';

  @override
  String get mapLayerSatelliteB14 => 'Himawari Longwave Infrared (B14)';

  @override
  String get meshtasticChannelUse => 'Paggamit ng channel';

  @override
  String get mapNavLightning => 'Kidlat';

  @override
  String get homeForecastEmpty => 'Walang forecast';

  @override
  String get sponsorOneTime => 'Isang beses';

  @override
  String get mapLayerSatelliteBtdSplit => 'Himawari Split Window';

  @override
  String get onboardingPermBackground => 'Lokasyon sa background';

  @override
  String get aedEmergencyPhone => 'Emergency phone';

  @override
  String get dpmOpenInMaps => 'Buksan sa mapa';

  @override
  String get meshtasticNotifyNodes => 'Mag-notify sa mga bagong node';

  @override
  String get onboardingPermCriticalDesc =>
      'Hayaang tumunog ang mga nakamamatay na babala sa lindol kahit sa silent mode o Do Not Disturb.';

  @override
  String get mapLayerSatelliteTransparentWarm =>
      'Maaliwalas (mainit) = transparent, makikita ang basemap';

  @override
  String get meshtasticSent => 'Ipinadala';

  @override
  String get homeForecastTitle => '24-oras na forecast';

  @override
  String get typhoonLegendWarningAreas => 'Mga lugar ng babala';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '$count nakatago';
  }

  @override
  String get notifyOptLocalIntensity1 => 'Lokal na intensidad 1 pataas';

  @override
  String get mapTimelinePast => 'Nakaraan';

  @override
  String get restroomTypeFemale => 'Palikuran ng babae';

  @override
  String get reportListToday => 'Ngayon';

  @override
  String get meshtasticTapNode => 'I-tap ang node para sa detalye';

  @override
  String get commonLoading => 'Naglo-load…';

  @override
  String get typhoonIntensityModerate => 'Katamtamang bagyo';

  @override
  String get mapLayerSatelliteAsh => 'Himawari Ash';

  @override
  String get rainInterval3h => '3 oras';

  @override
  String get mapLayerCategorySatellite => 'Satellite';

  @override
  String get meshtasticChannelReady => 'Handa na ang DPIP channel';

  @override
  String get mapLayerSatelliteNightmicrophysics =>
      'Himawari Night Microphysics';

  @override
  String get typhoonIntensityTd => 'Tropical depression';

  @override
  String get reportFilterDate => 'Petsa';

  @override
  String get sponsorRestoreUnavailable =>
      'Hindi maabot ang store. Pakisubukan muli mamaya.';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => 'Wala pang naka-save na rehiyon';

  @override
  String get onboardingPermBatteryDesc =>
      'Payagan ang DPIP na patuloy na tumakbo sa background para hindi maantala o mapalampas ang mga alerto.';

  @override
  String get mapNavDisaster => 'Sakuna';

  @override
  String get radarScanRangeSubtitle =>
      'Ipinapakita ang aktwal na saklaw ng apat na radar.';

  @override
  String get aedHoursSunday => 'Oras sa Linggo';

  @override
  String get reportDetailOriginTime => 'Oras ng pangyayari';

  @override
  String get trendNoData => 'Walang trend data';

  @override
  String get onboardingPermLocation => 'Lokasyon';

  @override
  String get moreDiscord => 'Komunidad sa Discord';

  @override
  String get mapNavPressure => 'Presyon';

  @override
  String get mapLayerSatelliteB13 => 'Himawari Infrared (B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => 'Wala pang release notes';

  @override
  String get reportFilterDateStartNote => 'Start day: from 00:00（Taipei）';

  @override
  String get eewTitle => 'Maagang babala sa lindol';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '$count/$max ang napili';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'Himawari SO₂ / Cloud Phase';

  @override
  String get meshtasticStateError => 'Error';

  @override
  String get weatherModeOvercast => 'Makulimlim';

  @override
  String get reportDetailDepth => 'Lalim ng Hypocenter';

  @override
  String get typhoonOverlayWarningTooltip =>
      'I-highlight ang mga county sa ilalim ng babala ng bagyo';

  @override
  String get reportFilterDatePick => 'Pumili ng petsa';

  @override
  String get onboardingSkipStay => 'Bumalik';

  @override
  String get commonFetchFailed => 'Hindi ma-load ang data. Pakisubukan muli.';

  @override
  String get shelterOutdoorLabel => 'Silungan sa labas';

  @override
  String get meshtasticStateConnected => 'Nakakonekta';

  @override
  String get mapNavRadar => 'Radar';

  @override
  String get mapLayerSatelliteCloudClear => 'Maaliwalas';

  @override
  String eewSummary(String magnitude, String depth) {
    return 'M$magnitude · lalim $depth km';
  }

  @override
  String get locationBannerPermission =>
      'Naka-off ang pahintulot sa lokasyon — hindi matutukoy ng mga lokal na alerto ang iyong lugar.';

  @override
  String get typhoonOverlayWeatherNoneTooltip =>
      'Walang radar o infrared underlay';

  @override
  String get radarCountyOutlineHint => 'Iginuguhit sa ibabaw ng echo';

  @override
  String get windForecastCountyOutlineHint =>
      'Iginuhit sa itaas ng patlang ng hangin';

  @override
  String get homeRainTrendTitle => 'Ulan sa susunod na oras';

  @override
  String get moonPhaseFirstQuarter => 'Unang sangkapat';

  @override
  String get mapLayerCategoryTyphoon => 'Bagyo';

  @override
  String get meshtasticUtilization => 'Airtime (24h)';

  @override
  String get restroomTypeMixed => 'Pinagsamang palikuran';

  @override
  String get restroomGradeGood => 'Mahusay';

  @override
  String get notifyTsunami => 'Impormasyon sa tsunami';

  @override
  String get navData => 'Datos';

  @override
  String get mapLayerSatelliteBtdWvirw => 'Himawari Overshooting Top';

  @override
  String get meshtasticReadingAge => 'Oras ng pagsukat';

  @override
  String get mapAppCallFailed => 'Hindi makatawag ang device na ito';

  @override
  String get reportFilterAny => 'Lahat';

  @override
  String get weatherRankingMergeTo => 'Pagsamahin';

  @override
  String get notifyIntensity => 'Ulat ng intensidad';

  @override
  String get rainIntervalMenu => 'Bintana ng akumulasyon';

  @override
  String get reportDetailLocalFelt => 'Lokal na Naramdamang Lindol';

  @override
  String get meshtasticDevice => 'Device';

  @override
  String get onboardingGrant => 'Ibigay';

  @override
  String get weatherModeRain => 'Ulan';

  @override
  String get shelterVulnerableOkLabel => 'Angkop para sa mahihina';

  @override
  String get stationSheetEmpty => 'I-tap ang istasyon para makita ang datos';

  @override
  String get typhoonLegendProbability => 'Strike probability';

  @override
  String get reportFilterMagnitude => 'Magnitude';

  @override
  String get skyTimeMorning => 'Umaga';

  @override
  String get experimentalFeatures => 'Mga experimental na feature';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count tap pa para makita ang mga nakatagong opsyon sa Mga experimental na feature',
      one: '1 tap pa para makita ang mga nakatagong opsyon sa Mga experimental na feature',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone =>
      'Makikita na ang mga nakatagong opsyon sa Mga experimental na feature';

  @override
  String get experimentalUnlockAlready =>
      'Nakikita na ang mga nakatagong opsyon sa Mga experimental na feature';

  @override
  String get onboardingTermsBody =>
      'Mangyaring basahin ang mga sumusunod na paunawa bago gamitin ang DPIP:\n\n• Ang lahat ng impormasyon ay dapat sumunod sa nilalamang inilathala ng Central Weather Administration (CWA).\n\n• Depende sa kalagayan ng network, server, app, at pinagmumulan ng datos, may posibilidad na hindi matanggap ang impormasyon; ginagawa namin ang lahat ng aming makakaya upang maiwasan ito ngunit hindi namin magagarantiya na hindi ito mangyayari.\n\n• Maaaring maunang makarating sa iyong lokasyon ang malakas na pagyanig bago pa dumating ang notipikasyon.\n\n• Ang mga maagang babala sa lindol ay mabilis na kinakalkulang resulta na maaaring magtaglay ng malaking pagkakamali — unawain ito at gamitin nang may pag-iingat.\n\n• Anumang gawaing hindi pinahihintulutan ng mga awtoridad ay maaaring magdala ng panganib sa batas; mangyaring sundin ang lahat ng naaangkop na regulasyon.\n\nBukod dito, upang magbigay ng lokal na mga alerto, kinokolekta at ini-upload ng serbisyong ito ang iyong tinatayang lokasyon at push identifier — sa foreground at background — para lamang matukoy kung aling mga alerto ang ipapadala sa iyo.\n\nSa pamamagitan ng pag-tap sa \"Sumang-ayon at magpatuloy\" kinukumpirma mo na nabasa, naunawaan, at sinasang-ayunan mo ang nasa itaas.';

  @override
  String get reportFilterTitle => 'Mga filter';

  @override
  String get onboardingPermCritical => 'Mga kritikal na alerto';

  @override
  String get onboardingPermUrgentAndroid =>
      'Mahahalagang alerto sa Do Not Disturb';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      'Suriin ang bawat mahalagang channel para payagan ito ng Android sa Do Not Disturb. Nalalapat pa rin ang silent mode, volume, at kasalukuyang Mode.';

  @override
  String get permissionGuideUrgentAndroid =>
      'Sa channel settings, piliin kung maaaring gambalain ng notification na ito ang Do Not Disturb, pagkatapos ay bumalik sa DPIP.';

  @override
  String get urgentNotificationBypassesDnd => 'Pinapayagan sa Do Not Disturb';

  @override
  String get urgentNotificationFollowsDnd => 'Sumusunod sa Do Not Disturb';

  @override
  String trendCumulativeTotal(String total) {
    return 'Kabuuang $total mm';
  }

  @override
  String get languageName => 'Filipino';

  @override
  String get reportListEmptyFiltered =>
      'Walang ulat na tumutugma sa mga filter';

  @override
  String get meshtasticExcludeMqtt => 'Itago ang mga MQTT node';

  @override
  String get mapNavTyphoon => 'Bagyo';

  @override
  String get weatherModeSand => 'Alikabok';

  @override
  String get notifyReport => 'Ulat ng lindol';

  @override
  String get mapAppCoordinatesCopied => 'Na-kopya ang coordinates';

  @override
  String get skyTimeNight => 'Gabi';

  @override
  String get sponsorRecommended => 'Inirerekomenda';

  @override
  String get mapLayerSatelliteB15 => 'Himawari Longwave Infrared (B15)';

  @override
  String get weatherRankingWind => 'Bilis ng hangin';

  @override
  String get feedStale => 'Maaaring luma na ang datos';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · Lakas $level';
  }

  @override
  String get navHome => 'Tahanan';

  @override
  String get meshtasticRegionLabel => 'Rehiyon';

  @override
  String get mapLayerSatelliteCloudtop => 'Himawari Cloud Top Temperature';

  @override
  String get moonTimelineCaption => 'Porsyento';

  @override
  String get openSourceLicenses => 'Mga lisensya ng open-source';

  @override
  String get reportFilterSortDepth => 'Lalim';

  @override
  String mapTimelineDataTime(String time) {
    return 'Oras ng data $time';
  }

  @override
  String get mapTimelineSemanticsLabel => 'Timeline';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time, $date';
  }

  @override
  String get radarScanRange => 'Ipakita ang saklaw ng pag-scan';

  @override
  String get meshtasticHopLimit => 'Hop limit';

  @override
  String get weatherRankingExtremeHigh => 'Pinakamataas ngayong araw';

  @override
  String get sponsorPrivacy => 'Patakaran sa Privacy';

  @override
  String get reportDetailLocalIntensity => 'Intensity sa iyong lokasyon';

  @override
  String get mapLayerSatelliteNaturalcolor => 'Himawari Natural Color';

  @override
  String get meshtasticAirtime => 'Air time (TX)';

  @override
  String shelterCapacityValue(int n) {
    return '$n katao';
  }

  @override
  String lightningLegendCc(int minutes) {
    return 'Ulap–ulap · $minutes min';
  }

  @override
  String get meshtasticSendHint => 'Mensaheng ipapadala';

  @override
  String monitorDelay(String value) {
    return 'Pagkaantala $value ms';
  }

  @override
  String get dpmNo => 'Hindi';

  @override
  String get mapLayerSatelliteB08 => 'Himawari Upper Water Vapour (B08)';

  @override
  String get meshtasticReconnecting => 'Kumokonekta ulit…';

  @override
  String get radarTownOutlineSubtitle =>
      'Nananatiling mababasa ang mga hangganan ng bayan sa ilalim ng radar echo.';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip =>
      'Infrared na pinakamalapit sa oras ng bulletin ng bagyo';

  @override
  String get radarScanRangeHint => 'Sa labas: hindi naoobserbahan';

  @override
  String typhoonPickerTd(String no) {
    return 'Tropical depression TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'Himawari Water Vapour';

  @override
  String get regionAddButton => 'Magdagdag ng rehiyon';

  @override
  String get regionSearchHint => 'Maghanap ng lalawigan, lungsod o bayan';

  @override
  String get regionSearchEmpty => 'Walang tumugmang lalawigan, lungsod o bayan';

  @override
  String get regionSearchTownHint => 'Maghanap ng mga bayan';

  @override
  String get regionSearchTownEmpty => 'Walang tumugmang bayan';

  @override
  String get regionSearchTownsHeader => 'Mga bayan';

  @override
  String get displaySettings => 'Pagpapakita';

  @override
  String get restroomGradePoor => 'Mas mababa sa pamantayan';

  @override
  String get restroomCategoryTourist => 'Lugar para sa turista';

  @override
  String get locationBannerServiceOff =>
      'Naka-off ang mga serbisyo ng lokasyon — hindi matutukoy ng mga lokal na alerto ang iyong lugar.';

  @override
  String get mapLayerStyleTooltip => 'Estilo ng kulay';

  @override
  String lightningLegendCg(int minutes) {
    return 'Ulap–lupa · $minutes min';
  }

  @override
  String get skyTimeAuto => 'Awtomatiko';

  @override
  String get appLogs => 'Mga log ng app';

  @override
  String get feedConnecting => 'Kumokonekta…';

  @override
  String get notifyBannerDisabled =>
      'Naka-off ang mga notification — hindi ka makakatanggap ng mga alerto sa sakuna.';

  @override
  String get weatherHumidity => 'Halumigmig';

  @override
  String typhoonValueMs(String n) {
    return '$n m/s';
  }

  @override
  String homeForecastHumidity(String value) {
    return 'Halumigmig $value%';
  }

  @override
  String get meshtasticBusyBody =>
      'I-disconnect muna ito sa ibang Meshtastic app. Dalawang app sa isang radyo ang nag-aagawan sa mensahe, kaya may mawawala.';

  @override
  String get meshtasticChannelNoSlot =>
      'Walang libreng channel slot — magbakante sa radyo';

  @override
  String get restroomCategoryTransport => 'Transportasyon';

  @override
  String get meshtasticBattery => 'Baterya';

  @override
  String get meshtasticDistance => 'Distansya';

  @override
  String get meshtasticSnrTrend => 'Trend ng signal (SNR)';

  @override
  String get meshtasticBatteryTrend => 'Trend ng baterya';

  @override
  String get typhoonOverlayMenuTooltip => 'Mga opsyon sa typhoon overlay';

  @override
  String get mapLayerSatelliteBtdOzone => 'Himawari Tropopause';

  @override
  String meshtasticRegionMismatch(String region) {
    return 'Ang region ng radyo ay $region — kailangan ng DPIP ang TW';
  }

  @override
  String get notifySectionEarthquake => 'Lindol';

  @override
  String get mapLayerDisasterMap => 'Disaster Map';

  @override
  String get weatherModeFog => 'Makapal na Hamog';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip =>
      'JMA grayscale — mas malamig ay mas puti';

  @override
  String get moreAnnouncements => 'Mga Anunsyo';

  @override
  String get moreTagline =>
      'Platform para sa Integral na Impormasyon sa Kalamidad';

  @override
  String get moreVersionStable => 'Pormal na bersyon';

  @override
  String get moreVersionNotes => 'Update na ito';

  @override
  String get moreVersionNotesHighlightsSubtitle =>
      'Ano ang nagbago sa bersyon na ito';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train buod';
  }

  @override
  String get releaseHighlightsTabNormal => 'Para sa mga user';

  @override
  String get releaseHighlightsTabAdvanced => 'Mas malalim';

  @override
  String get releaseHighlightsEmpty => 'Wala pang laman.';

  @override
  String get releaseHighlightsPrev => 'Nakaraan';

  @override
  String get releaseHighlightsNext => 'Susunod';

  @override
  String get releaseHighlightsDone => 'Tapos na';

  @override
  String get releaseHighlightsSeeNotes => 'Buong tala ng release';

  @override
  String get moreVersionNotesEmpty => 'Walang changelog para sa build na ito';

  @override
  String get reportNotFound => 'Hindi mahanap ang ulat ng lindol na ito';

  @override
  String get moreVersionSnapshot => 'Bersyon ng pagsubok';

  @override
  String get mapLayerSatelliteTransparentNoData =>
      'Walang data (lupa) = transparent';

  @override
  String get restroomCategoryGovernment => 'Opisina ng gobyerno';

  @override
  String get typhoonLegendCurrent => 'Kasalukuyang sentro';

  @override
  String get aedAddress => 'Address';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => 'Beta';

  @override
  String get reportFilterIntensityInfoModernBody =>
      'Antas 0–4, 5−, 5+, 6−, 6+, 7. Gamit ng filter ang bagong scale; ang mga lumang event ay may legacy label sa listahan.';

  @override
  String get typhoonOverlayWeatherNone => 'Wala';

  @override
  String get mapLayerStyleGray => 'Grayscale (JMA)';

  @override
  String get weatherModeAuto => 'Awtomatiko';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto ($mode)';
  }

  @override
  String get typhoonLabelProbCircle => '70% probability circle';

  @override
  String get notifyOptAll => 'Tumanggap ng lahat';

  @override
  String get displayTheme => 'Tema';

  @override
  String get mapLayerSatelliteB07 => 'Himawari Shortwave Infrared (B07)';

  @override
  String get typhoonLabelDirection => 'Direksyon ng paggalaw';

  @override
  String get regionManageTitle => 'Mga naka-save na rehiyon';

  @override
  String get regionSaveNote =>
      'Ipinapadala ang mga abiso batay sa lokasyon mula sa GPS o sa manu-manong itinakdang lokasyon. Ang mga naka-save na rehiyon ay para lang sa pagtingin ng impormasyon at hindi nakaaapekto sa pagpapadala ng mga abiso. Itugma ang manu-manong lokasyon sa aktuwal mong lokasyon para hindi mapalampas ang mga lokal na abiso.';

  @override
  String get typhoonLegendCone => 'Kono ng forecast';

  @override
  String get moreCwaEew => 'Maagang babala sa lindol ng CWA';

  @override
  String get onboardingPermsTitle => 'Mga Pahintulot';

  @override
  String get mapLayerStyleJma => 'Cloud-top enhancement (JMA)';

  @override
  String get rainInterval10m => '10 min';

  @override
  String get meshtasticConnectAnyway => 'Kumonekta pa rin';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'Himawari Near-Infrared (B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance =>
      'Mababang reflectance / gabi = transparent, makikita ang basemap';

  @override
  String chartHourLabel(int hour) {
    return '${hour}h';
  }

  @override
  String get mapLayerShelter => 'Silungan';

  @override
  String get typhoonOverlayProbabilityTooltip =>
      'Ipakita ang strike probability (itinatago ang forecast cone)';

  @override
  String get mapLayerSatelliteNdwi => 'Himawari NDWI';

  @override
  String get disasterMapOverlayShelterTooltip => 'Ipakita ang mga silungan';

  @override
  String get mapNavHumidity => 'Halumigmig';

  @override
  String get reportDetailSortByIntensity => 'Ayusin ayon sa intensity';

  @override
  String get homeRainTrendNoData => 'Walang data';

  @override
  String get mapLayerCategoryRadar => 'Radar';

  @override
  String get meshtasticShortName => 'Maikling pangalan';

  @override
  String get mapLayerSatelliteAirmass => 'Himawari Airmass';

  @override
  String get dataSectionWeather => 'Panahon';

  @override
  String get aedHoursWeekday => 'Oras sa weekday';

  @override
  String get homeActiveEventsTitle => 'Mga aktibong event';

  @override
  String get faq => 'Mga FAQ';

  @override
  String eewSerial(int serial) {
    return 'Ulat $serial';
  }

  @override
  String get reportFilterSort => 'Pagkakasunud-sunod';

  @override
  String get meshtasticRegionConfirm =>
      'Lumipat ba ang radyong ito sa TW region? Magre-restart at magdi-disconnect saglit, at lilipat din ang lahat ng ibang channel.';

  @override
  String get dataEarthquakeSubtitle => 'Mga ulat ng lindol';

  @override
  String get typhoonNoActive => 'Walang aktibong bagyo';

  @override
  String get mapLayerSatelliteB11 => 'Himawari SO₂ / Cloud Phase (B11)';

  @override
  String get navEvents => 'Kaganapan';

  @override
  String get onboardingTermsTitle => 'Mga Tuntunin ng Serbisyo';

  @override
  String get mapOsmOverlay => 'Detalyadong mapa';

  @override
  String get mapOsmOverlayHint =>
      'Ipakita ang mas kumpletong mga kalsada, gusali, at pangalan ng lugar';

  @override
  String get mapOsmDetails => 'Mga detalye ng layer';

  @override
  String get moreDataSources => 'Mga pinagmulan ng data';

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
    return '$enabled sa $total na layer ang naka-enable';
  }

  @override
  String get mapOsmSurface => 'Ibabaw';

  @override
  String get mapOsmParks => 'Mga parke';

  @override
  String get mapOsmLandUse => 'Paggamit ng lupa';

  @override
  String get mapOsmAirportAreas => 'Mga lugar ng paliparan';

  @override
  String get mapOsmWater => 'Tubig';

  @override
  String get mapOsmRivers => 'Mga ilog';

  @override
  String get mapOsmBoundaries => 'Mga hangganan';

  @override
  String get mapOsmBuildings => 'Mga gusali';

  @override
  String get mapOsmRoads => 'Mga kalsada';

  @override
  String get mapOsmRoadNames => 'Pangalan ng kalsada';

  @override
  String get mapOsmWaterNames => 'Pangalan ng tubig';

  @override
  String get mapOsmPeaks => 'Mga taluktok';

  @override
  String get mapOsmAirportNames => 'Pangalan ng paliparan';

  @override
  String get mapOsmPlaceNames => 'Pangalan ng lugar';

  @override
  String get mapOsmPoi => 'Mga lugar ng interes';

  @override
  String get mapOsmHouseNumbers => 'Mga numero ng bahay';

  @override
  String get mapOsmRestoreAll => 'Ibalik lahat';

  @override
  String get mapOsmSectionNatural => 'Mga likas na anyo';

  @override
  String get mapOsmSectionRoadsAndBuildings => 'Mga kalsada at gusali';

  @override
  String get mapOsmSectionLabelsAndPlaces => 'Mga label at lugar';

  @override
  String get mapTownLabels => 'Mga pangalan ng bayan';

  @override
  String get mapSettingsPanel => 'Panel ng mga setting ng mapa';

  @override
  String get notifySetFailed => 'Hindi ma-save ang setting. Pakisubukan muli.';

  @override
  String get meshtasticDisconnect => 'I-disconnect';

  @override
  String get meshtasticUndecoded => 'Hindi nade-decrypt';

  @override
  String get notifyAnnouncement => 'Mga Anunsyo';

  @override
  String get onboardingIntroTitle => 'Maligayang pagdating sa DPIP';

  @override
  String get regionCurrentUnavailable =>
      'Ang kasalukuyang lokasyon ay nasa labas ng saklaw ng serbisyo';

  @override
  String get languageSystem => 'Default ng system';

  @override
  String get skyTimeSunset => 'Paglubog ng araw';

  @override
  String get mapLayerSatelliteDust => 'Himawari Dust';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => 'I-edit';

  @override
  String get weatherDynamicState => 'Animation ng panahon';

  @override
  String get moonNow => 'Ngayon';

  @override
  String get moonSectionAppearance => 'Anyo';

  @override
  String get moonSectionRiseSet => 'Paosmkat at paglubog';

  @override
  String get moonSectionUpcoming => 'Susunod';

  @override
  String get moonSectionCalendar => 'Kalendaryo';

  @override
  String get moonDistance => 'Distansya';

  @override
  String get moonKilometres => 'km';

  @override
  String get moonApparentSize => 'Lapad sa langit';

  @override
  String get moonRise => 'Paosmkat ng buwan';

  @override
  String get moonSet => 'Paglubog ng buwan';

  @override
  String get moonNextNewMoon => 'Susunod na bagong buwan';

  @override
  String get moonAlwaysUp => 'Nasa itaas buong araw';

  @override
  String get moonNoEvent => 'Wala sa araw na ito';

  @override
  String get sunTitle => 'Araw';

  @override
  String get sunSectionDaylight => 'Liwanag ng araw';

  @override
  String get sunSectionTwilight => 'Takipsilim';

  @override
  String get sunSectionLight => 'Liwanag';

  @override
  String get sunSectionSundial => 'Orasang araw';

  @override
  String get sunSectionTerms => 'Solar terms';

  @override
  String get sunRise => 'Paosmkat ng araw';

  @override
  String get sunSet => 'Paglubog ng araw';

  @override
  String get sunNoon => 'Tanghaling tapat';

  @override
  String get sunDayLength => 'Haba ng araw';

  @override
  String get sunTwilightCivil => 'Sibil';

  @override
  String get sunTwilightNautical => 'Nautical';

  @override
  String get sunTwilightAstronomical => 'Astronomical';

  @override
  String get sunGoldenHourMorning => 'Golden hour sa umaga';

  @override
  String get sunGoldenHourEvening => 'Golden hour sa hapon';

  @override
  String get sunBlueHour => 'Blue hour';

  @override
  String get sunEquationOfTime => 'Equation of time';

  @override
  String get sunMinutes => 'min';

  @override
  String get solarTermNext => 'Susunod na termino';

  @override
  String get planetsTitle => 'Mga planeta';

  @override
  String get planetsSectionTonight => 'Ngayon';

  @override
  String get planetUp => 'Nasa itaas';

  @override
  String get planetDown => 'Nasa ibaba';

  @override
  String get planetInGlare => 'Malapit sa araw';

  @override
  String get planetMagnitude => 'Magnitude';

  @override
  String get planetElongation => 'Elongation';

  @override
  String get planetSky => 'Panahon';

  @override
  String get planetEvening => 'Gabi';

  @override
  String get planetMorning => 'Umaga';

  @override
  String get planetDistance => 'Distansya';

  @override
  String get planetAu => 'au';

  @override
  String get planetAltitude => 'Taas';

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
  String get solarTermStartOfSummer => 'Simula ng Tag-init';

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
  String get solarTermStartOfAutumn => 'Simula ng Taglagas';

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
  String get solarTermStartOfWinter => 'Simula ng Taglamig';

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
  String get solarTermStartOfSpring => 'Simula ng Taosmbol';

  @override
  String get solarTermRainWater => 'Rain Water';

  @override
  String get solarTermAwakeningOfInsects => 'Awakening of Insects';

  @override
  String get tonightTitle => 'Ngayong gabi';

  @override
  String get tonightSectionDark => 'Oras ng obserbasyon';

  @override
  String get tonightAstronomicalNight => 'Astronomical na gabi';

  @override
  String get tonightNeverDark => 'Hindi tuluyang dumidilim';

  @override
  String get tonightDarkWindow => 'Madilim na yugto';

  @override
  String get tonightMoonAllNight => 'Buwan nasa langit buong gabi';

  @override
  String get tonightDarkTotal => 'Kabuuang dilim';

  @override
  String get tonightMoonlight => 'Liwanag ng buwan';

  @override
  String get tonightSectionShowers => 'Mga meteor shower';

  @override
  String get tonightRadiantDown => 'Hindi sumisikat ang radiant';

  @override
  String get tonightPerHour => '/oras';

  @override
  String get tonightSectionSatellites => 'Pagdaan ng satelayt';

  @override
  String get tonightSectionTargets => 'Nakikita ngayon';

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
  String get almanacTitle => 'Almanake';

  @override
  String get almanacSectionToday => 'Ngayon';

  @override
  String get almanacGregorian => 'Gregorian';

  @override
  String get almanacLunar => 'Lunisolar';

  @override
  String get almanacYear => 'Taon';

  @override
  String get almanacMonthLength => 'Haba ng buwan';

  @override
  String get almanacLongMonth => '30 araw';

  @override
  String get almanacShortMonth => '29 araw';

  @override
  String get almanacLeapPrefix => 'Leap ';

  @override
  String get almanacSectionLunarEclipses => 'Eklipse ng buwan';

  @override
  String get almanacSectionSolarEclipses => 'Eklipse ng araw';

  @override
  String get almanacNoSolarEclipse => 'Wala sa saklaw';

  @override
  String get eclipseTotal => 'Total';

  @override
  String get eclipsePartial => 'Parsyal';

  @override
  String get eclipseAnnular => 'Annular';

  @override
  String get eclipsePenumbral => 'Penumbral';

  @override
  String get zodiacRat => 'Daga';

  @override
  String get zodiacOx => 'Baka';

  @override
  String get zodiacTiger => 'Tigre';

  @override
  String get zodiacRabbit => 'Kuneho';

  @override
  String get zodiacDragon => 'Dragon';

  @override
  String get zodiacSnake => 'Ahas';

  @override
  String get zodiacHorse => 'Kabayo';

  @override
  String get zodiacGoat => 'Kambing';

  @override
  String get zodiacMonkey => 'Unggoy';

  @override
  String get zodiacRooster => 'Manok';

  @override
  String get zodiacDog => 'Aso';

  @override
  String get zodiacPig => 'Baboy';

  @override
  String get tideTitle => 'Taog';

  @override
  String get tideDisclaimer =>
      'Astronomikal na puwersa lamang — hindi talaan ng taog sa daungan. Para sa lebel ng tubig, gamitin ang talaan ng CWA.';

  @override
  String get tideSectionNow => 'Ngayon';

  @override
  String get tidePhase => 'Siklo';

  @override
  String get tideSpring => 'Spring';

  @override
  String get tideNeap => 'Neap';

  @override
  String get tideMiddling => 'Katamtaman';

  @override
  String get tideLunarDistanceFactor => 'Hila ng buwan';

  @override
  String get tideEquilibrium => 'Equilibrium tide';

  @override
  String get tideMetres => 'm';

  @override
  String get tidePerigeanSpring => 'Susunod na perigean spring';

  @override
  String get tideSectionTurningPoints => 'Mga turning point';

  @override
  String get tideHigh => 'Taas';

  @override
  String get tideLow => 'Baba';

  @override
  String get skyChartTitle => 'Mapa ng langit';

  @override
  String get skyChartNorth => 'H';

  @override
  String get skyChartEast => 'S';

  @override
  String get skyChartSouth => 'T';

  @override
  String get skyChartWest => 'K';

  @override
  String tonightElementAge(int days) {
    return '$days araw nang luma ang elements';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '${leap}buwan $month, araw $day';
  }

  @override
  String get tonightNoShowers => 'Walang shower ngayon';

  @override
  String get tonightNoPasses => 'Walang nakikitang pass sa 48 oras';

  @override
  String get tonightSatellitesUnavailable => 'Hindi mabasa ang orbit data';

  @override
  String get tonightNoTargets => 'Walang sapat na taas';

  @override
  String get skyChartUnavailable => 'Hindi mabasa ang star catalogue';

  @override
  String get permissionSettingsTitle => 'Payagan ito sa Settings';

  @override
  String get permissionSettingsHint => 'Susuriin muli ng app pagbalik mo.';

  @override
  String get permissionOpenSettings => 'Buksan ang Settings';

  @override
  String permissionSettingsMessage(String what) {
    return 'Tinanggihan ang “$what” at hindi na magtatanong ang sistema. I-on ito sa Settings.';
  }

  @override
  String get permissionGuideNotification =>
      'Buksan ang System Settings upang payagan ang mga notipikasyon.';

  @override
  String get permissionGuideForegroundLocation =>
      'Buksan ang System Settings upang payagan ang tumpak na lokasyon.';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return 'Sa “$option”, piliin ang “Payagan sa lahat ng oras”.';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      'Payagan ang background execution sa System Settings upang hindi i-pause ang mga notipikasyon.';

  @override
  String get permissionGuideUnusedPause =>
      'Kung minarkahan ang app na “hindi ginagamit”, piliin ang “Payagan” sa System Settings.';

  @override
  String get permissionGuideUnusedFreeSpace =>
      'Kung na-pause ang app dahil sa storage, i-clear ang cache at buksan muli.';

  @override
  String get permissionGuideUnusedRevoke =>
      'Kung binawi ang mga pahintulot ng app, ibigay muli sa System Settings.';

  @override
  String get permissionGuideUnusedPlayProtect =>
      'Kung i-pause ng Play Protect ang app, tingnan ang katayuan nito sa Google Play.';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return 'Sa mga setting ng pagtitipid ng kuryente ng “$vendor”, itakda ang app na ito sa “Walang limitasyon”.';
  }

  @override
  String get permissionLiveActivities => 'Live Activities';

  @override
  String get permissionLiveActivitiesDesc =>
      'Ipinapakita ang pinakabagong detalye ng babala sa lindol sa Lock Screen at sa Dynamic Island habang may bisa ito. Kapag naka-off, darating pa rin ang mga babala bilang notipikasyon.';

  @override
  String get permissionGuideLiveActivities =>
      'Hindi direktang mabubuksan ng iOS ang switch na ito. Magbubukas ang Settings sa page ng DPIP; i-on doon ang “Live Activities”.';

  @override
  String get permissionTurnOff => 'I-off';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      'Ipinapakita ang countdown at pinakabagong detalye ng babala sa lindol sa status bar at notification shade habang may bisa ito. Kapag naka-off, darating pa rin ang mga babala bilang notipikasyon.';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'Hindi direktang mabubuksan ng iOS ang switch na ito. Magbubukas ang Settings sa page ng DPIP; i-off doon ang “Live Activities”.';

  @override
  String get permissionGuideLiveUpdate =>
      'Sa susunod na page ng system settings na magbubukas, payagan ang DPIP na ipakita ang Live Update.';

  @override
  String get permissionGuideLiveUpdateOff =>
      'Sa susunod na page ng system settings na magbubukas, i-off ang Live Update ng DPIP.';

  @override
  String get permissionSwitchOnTitle => 'I-on ito sa Settings';

  @override
  String get permissionSwitchOffTitle => 'I-off ito sa Settings';

  @override
  String permissionSwitchOnMessage(String what) {
    return 'Sa Settings lang mao-on ang “$what”.';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return 'Sa Settings lang mao-off ang “$what”. Darating pa rin ang mga babala bilang notipikasyon.';
  }

  @override
  String get notifyLivePresentationOn =>
      'Naka-on — i-tap para i-off sa Settings';

  @override
  String get notifyLivePresentationOff =>
      'Naka-off — i-tap para i-on sa Settings';

  @override
  String get permissionStillRequired =>
      'Kailangan pa rin — buksan ang Settings para paganahin.';

  @override
  String get permissionVerifyManually =>
      'Mangyaring i-verify nang manu-mano na naka-enable ang pahintulot na ito sa System Settings.';

  @override
  String get permissionBackgroundLocationOption => '“Payagan sa lahat ng oras”';

  @override
  String get displayTextSize => 'Laki ng teksto';

  @override
  String get displayTextSizeDesc =>
      'Nalalapat sa teksto ng app, hindi sa mga label sa mapa.';

  @override
  String get displayTextWeight => 'Kapal ng teksto';

  @override
  String get displayTextWeightDesc =>
      'Maaaring mas madaling basahin ang mas makapal na teksto.';

  @override
  String get displayContrast => 'Contrast';

  @override
  String get displayContrastDesc =>
      'Inihihiwalay ng mas mataas na contrast ang teksto sa background nito.';

  @override
  String get displayColorVision => 'Paningin sa kulay';

  @override
  String get displayColorVisionDesc =>
      'Binabago ang mga kulay sa buong app, pati na sa mapa.';

  @override
  String get displayColorVisionNone => 'Karaniwang kulay';

  @override
  String get displayColorVisionProtan => 'Mahina sa pula (protan)';

  @override
  String get displayColorVisionDeutan => 'Mahina sa berde (deutan)';

  @override
  String get displayColorVisionTritan => 'Mahina sa asul at dilaw (tritan)';

  @override
  String get displayPreviewSample => 'Halimbawang ulat ng lindol';

  @override
  String get displayScaleSmall => 'Maliit';

  @override
  String get displayScaleDefault => 'Default';

  @override
  String get displayScaleLarge => 'Malaki';

  @override
  String get displayScaleHuge => 'Napakalaki';

  @override
  String get displayWeightNormal => 'Normal';

  @override
  String get displayWeightMedium => 'Katamtaman';

  @override
  String get displayWeightBold => 'Makapal';

  @override
  String get displayContrastStandard => 'Karaniwan';

  @override
  String get displayContrastMedium => 'Katamtaman';

  @override
  String get displayContrastHigh => 'Mataas';

  @override
  String get meshtasticDirect => 'Direkta';

  @override
  String meshtasticHopsAway(int n) {
    return '$n hop';
  }

  @override
  String get meshtasticStatRelayShare => 'Ipinasa para sa iba';

  @override
  String get meshtasticStatRelayShareHint => 'Bahagi ng ipinadala nito';

  @override
  String get meshtasticStatRelayValue => 'Natapos na relay';

  @override
  String get meshtasticStatRelaySolePath =>
      'Madalas ang tanging daan — umaasa ang mesh dito';

  @override
  String get meshtasticStatRelayRedundant => 'May iba ring sumasaklaw';

  @override
  String get meshtasticStatRedundancy => 'Doblang natanggap';

  @override
  String get meshtasticStatThinEdge =>
      'Kaunti ang alternatibong daan — puwedeng maputol';

  @override
  String get meshtasticStatWellCovered => 'Maraming daan ang umaabot dito';

  @override
  String get meshtasticStatErrorRate => 'Sirang natanggap';

  @override
  String get meshtasticStatErrorRateHint =>
      'Tumataas habang patag ang airtime = interference';

  @override
  String get meshtasticTraceRoute => 'Sundan ang ruta';

  @override
  String get meshtasticTracing => 'Sinusundan…';

  @override
  String get meshtasticTraceUnreadable => 'Hindi mabasang tugon';

  @override
  String get meshtasticTraceOffline => 'Hindi nakakonekta sa radyo';

  @override
  String get meshtasticTraceCooldown =>
      'Isang beses kada 30 s lang ang pinapayagan ng radyo';

  @override
  String get meshtasticTraceNoReply =>
      'Walang tugon — wala sa saklaw o ibang key';

  @override
  String get meshtasticTraceDirect => 'Direkta — walang relay';

  @override
  String meshtasticTraceHops(int n) {
    return '$n na relay';
  }

  @override
  String get moreDumpDiagnostics => 'I-upload ang debug info at mga log';

  @override
  String get moreDumpDiagnosticsHint =>
      'Iuupload at kokopyahin ang link para ilakip sa ulat';

  @override
  String get dumpIncludeSensitive => 'Isama ang eksaktong lokasyon';

  @override
  String get dumpIncludeSensitiveHint =>
      'Isinasama ang mga coordinate mula sa log at lokasyon sa background; kapag hindi pinili, papalitan ng null';

  @override
  String get dumpUpload => 'I-upload';

  @override
  String get dumpUploaded => 'Na-upload';

  @override
  String get dumpLinkCopied => 'Nakopya ang link sa clipboard';

  @override
  String get dumpCopyAgain => 'Kopyahin ulit';

  @override
  String get dumpUploadFailed => 'Nabigong mag-upload';

  @override
  String get rainScaleSection => 'Antas ng kulay';

  @override
  String get rainScaleFine => 'Pino';

  @override
  String get rainScaleCoarse => 'Magaspang';

  @override
  String get notifyTestTitle => 'Subukan ang mga notipikasyon';

  @override
  String get notifyTestIntro =>
      'Ang pag-tap sa isang row ay talagang magpapadala ng alertong iyon. Ang mga mahalagang alerto ay tutunog nang pinakamalakas at dadaan sa silent switch at Do Not Disturb.';

  @override
  String get notifyTestCriticalDenied =>
      'Hindi pinapayagan ang critical alerts sa device na ito, kaya mananatiling tahimik ang mga mahalagang alerto kapag naka-silent ang telepono.';

  @override
  String get notifyTestPermissionOff =>
      'Naka-off ang mga notipikasyon, kaya walang lalabas kapag sinubukan.';

  @override
  String get notifyTestBehaviourOverrides =>
      'Tutunog kahit naka-silent o Do Not Disturb';

  @override
  String get notifyTestBehaviourAlerts =>
      'May tunog at banner, maliban kung naka-silent ang telepono';

  @override
  String get notifyTestBehaviourSounds =>
      'May tunog, walang banner, maliban kung naka-silent ang telepono';

  @override
  String get notifyTestBehaviourSilent =>
      'Tahimik — sa listahan ng notipikasyon lang';

  @override
  String get notifyTestFailed =>
      'Hindi naipadala ang pansubok na notipikasyon.';

  @override
  String get notifyTestLiveActivityIos => 'Mga Live Activity';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      'I-tap para magpatugtog ng pansubok na lindol nang mga 30 segundo. Kapag lumabas na ang mga card, tingnan sa Lock Screen o Dynamic Island. May markang 「（測試）」 ang episentro.';

  @override
  String get notifyTestLiveActivityBackground =>
      'Hindi makapagsimula ng bagong Live Activity habang nasa background ang app. Manatili sa app hanggang lumabas ang lahat ng card.';

  @override
  String get notifyTestLiveUpdateHint =>
      'I-tap para magpatugtog ng pansubok na lindol nang mga 30 segundo, saka tingnan sa status bar o hilahin pababa ang notification shade. May markang 「（測試）」 ang episentro.';

  @override
  String get notifyTestScenarioCwaReports => 'CWA maagang babala';

  @override
  String get notifyTestScenarioCwaUpgrade => 'CWA itinaas sa alerto';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM bumuti ang katumpakan';

  @override
  String get notifyTestScenarioTremLocalOverride =>
      'TREM lokal na intensity mula sa live na datos';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM walang source parameter';

  @override
  String get notifyTestScenarioTremFinal =>
      'TREM malakas na lindol hanggang huling ulat';

  @override
  String get notifyTestScenarioTremCancel => 'TREM pagkansela';

  @override
  String get notifyTestScenarioTremTwoQuakes =>
      'TREM, dalawang lindol nang sabay';

  @override
  String get moreBugReports => 'Mga naulat na bug';

  @override
  String get bugTrackerEmpty => 'Wala pang naulat na bug';

  @override
  String get bugTrackerReplies => 'Mga sagot';

  @override
  String get bugTrackerGoToDiscord =>
      'Hindi mo makita ang iyong problema? Iulat ito sa Discord!';

  @override
  String get bugTrackerNoMatch => 'Walang bug na tumutugma sa mga piling tag';

  @override
  String get bugTrackerDeveloper => 'Developer';

  @override
  String get bugTrackerCannotDisplay =>
      'Hindi maipakita ang nilalaman na ito — tingnan sa Discord';

  @override
  String get bugTrackerJoinDiscussion => 'Makilahok sa talakayan sa Discord';

  @override
  String get bugTrackerSortLast => 'Pinakabagong aktibidad';

  @override
  String get bugTrackerSortMostDiscussed => 'Pinakamaraming talakayan';

  @override
  String get bugTrackerStaff => 'Kawani';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return 'Tinatayang intensidad sa iyong lokasyon: $intensity.';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return 'Tinatayang pinakamataas na intensidad: $intensity.';
  }

  @override
  String get eewSpokenAnnouncementTitle => 'Basahin ang tinatayang intensidad';

  @override
  String get eewSpokenAnnouncementDescription =>
      'Kapag bukas ang seismic monitor, binabasa nang malakas ang tinatayang intensidad bago tumunog ang babala.';

  @override
  String get mapOverlaySectionData => 'Mga layer ng datos';

  @override
  String get radarLightningOverlay => 'Ipakita ang kidlat';

  @override
  String get radarLightningOverlayHint => 'Kidlat sa oras ng frame na nakikita';

  @override
  String get radarLightningOverlaySubtitle =>
      'Ipinapatong ang mga kidlat na naitala sa parehong oras ng radar na tinitingnan mo.';

  @override
  String get radarWindOverlay => 'Ipakita ang hangin';

  @override
  String get radarWindOverlayHint =>
      'Hangin ng istasyon sa oras ng frame na nakikita';

  @override
  String get radarWindOverlaySubtitle =>
      'Ipinapatong ang direksyon at bilis ng hangin mula sa mga istasyon na naitala sa parehong oras ng radar na tinitingnan mo.';

  @override
  String get moreSectionAccessibility => 'Accessibility';

  @override
  String get eewSpokenAnnouncementOn => 'Naka-on';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      'Babasahin muna nang malakas ang tinatayang intensidad bago tumunog ang babala — kaya naaantala ito nang kasinghaba ng pangungusap.';

  @override
  String get eewSpokenAnnouncementOff => 'Naka-off';

  @override
  String get mapLayerTsunami => 'Babala sa tsunami';

  @override
  String get tsunamiCurrent => 'Kasalukuyan';

  @override
  String get tsunamiHistory => 'Kasaysayan';

  @override
  String get tsunamiLegendEpicenter => 'Episentro ng lindol';

  @override
  String get tsunamiEarthquake => 'Lindol na pinagmulan';

  @override
  String get tsunamiPredictions =>
      'Tinatayang oras ng pagdating at taas ng alon';

  @override
  String get tsunamiObservations => 'Tsunami na naobserbahan sa bawat istasyon';

  @override
  String get tsunamiBandOver3m => 'Higit sa 3 m';

  @override
  String get tsunamiBand1To3m => '1-3 m';

  @override
  String get tsunamiBand30cmTo1m => '0.3-1 m';

  @override
  String get tsunamiBandUnder30cm => 'Mas mababa sa 0.3 m';

  @override
  String get tsunamiEmpty => 'Walang inilabas na bulletin ng tsunami sa ngayon';

  @override
  String get tsunamiEvent => 'Tsunami';

  @override
  String get tsunamiHistoryEmpty => 'Walang nakaraang kaganapan ng tsunami';

  @override
  String get tsunamiNoCurrent =>
      'Walang kaganapan ng babala sa tsunami sa nakaraang 7 araw';

  @override
  String tsunamiReportNumber(int n) {
    return 'Ulat $n';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String get mapLayerLocationTrack => 'Ruta';

  @override
  String get mapLayerLocationTrackSubtitle =>
      'Mga napuntahan ng teleponong ito, nasa device lang';

  @override
  String get locationTrackRangeToday => 'Ngayon';

  @override
  String get locationTrackRangeDay => 'Araw';

  @override
  String get locationTrackRangeWeek => '7 araw';

  @override
  String get locationTrackRangeMonth => '30 araw';

  @override
  String get locationTrackRangeAll => 'Lahat';

  @override
  String locationTrackRangePoints(String count) {
    return '$count na punto';
  }

  @override
  String get locationTrackRangeEmpty => 'Walang naitala sa panahong ito';

  @override
  String get locationTrackLocalOnly =>
      'Nakaimbak lang sa teleponong ito at hindi kailanman ina-upload. Mabubura ito kapag in-uninstall ang app o binura ang data nito.';

  @override
  String get locationTrackEmpty => 'Wala pang ruta';

  @override
  String get locationTrackEmptyBody =>
      'Kapag pinayagan ang lokasyon sa background, kusang itatala ng teleponong ito ang mga dinaraanan nito.';

  @override
  String get locationTrackStorage => 'Storage';

  @override
  String locationTrackStored(String count, String size) {
    return '$count na punto ang naka-store · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return 'Pinakalumang punto: $date';
  }

  @override
  String locationTrackLatest(String time) {
    return 'Pinakabagong punto: $time';
  }

  @override
  String get locationTrackCapacity =>
      'Hanggang 50 MB ang itinatabi — humigit-kumulang 3 milyong punto o higit pa. Sa karaniwang 100–300 punto bawat araw, katumbas ito ng ilang dekada. Kapag puno na, ang pinakalumang mga punto ang unang buburahin.';

  @override
  String locationTrackGapNote(int hours) {
    return 'Hindi pinagdudugtong ng linya ang mga puntong mahigit $hours oras ang pagitan.';
  }

  @override
  String get locationTrackClear => 'I-clear ang ruta';

  @override
  String get locationTrackClearConfirm =>
      'Mabubura ang lahat ng rutang naitala sa teleponong ito. Hindi na ito maibabalik.';

  @override
  String get locationTrackCleared => 'Na-clear na ang ruta';

  @override
  String get locationTrackLegendNewer => 'Mas bago';

  @override
  String get locationTrackLegendOlder => 'Mas luma';

  @override
  String get locationTrackLegendLatest => 'Pinakabagong lokasyon';

  @override
  String get locationTrackLegendStay => 'Pinuntahang lugar';

  @override
  String get locationTrackTimelineSection => 'Timeline';

  @override
  String get locationTrackMetricDistance => 'Distansya';

  @override
  String get locationTrackMetricPlaces => 'Mga lugar';

  @override
  String get locationTrackMetricMoving => 'Paggalaw';

  @override
  String get locationTrackStayLabel => 'Pinuntahang lugar';

  @override
  String locationTrackStayDuration(String duration) {
    return 'Namalagi nang $duration';
  }

  @override
  String get locationTrackTripWalking => 'Naglalakad';

  @override
  String get locationTrackTripCycling => 'Nagbibisikleta';

  @override
  String get locationTrackTripDriving => 'Pagbiyahe';

  @override
  String get locationTrackPrevDay => 'Nakaraang araw';

  @override
  String get locationTrackNextDay => 'Susunod na araw';

  @override
  String get locationTrackPickDate => 'Pumili ng petsa';

  @override
  String get locationTrackRecenter => 'Ipakita ang buong ruta';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours oras $minutes min';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours oras';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get locationTrackDurationUnderMinute => '< 1 min';

  @override
  String get locationTrackDayEmptyAction => 'Tingnan ang nakaraang 7 araw';

  @override
  String get locationTrackMoreActions => 'Iba pang opsyon';

  @override
  String get locationTrackExportCsvGz => 'I-export ang ruta (.csv.gz)';

  @override
  String get locationTrackImportMerge => 'I-import at isama ang ruta';

  @override
  String get locationTrackExportFailed => 'Hindi ma-export ang ruta';

  @override
  String locationTrackImportMerged(String added, String total) {
    return 'Naisama ang $added bagong punto ($total kabuuan)';
  }

  @override
  String get locationTrackImportEmpty =>
      'Walang nakitang wastong punto ng ruta sa file';

  @override
  String get locationTrackImportFailed => 'Hindi ma-import ang ruta';

  @override
  String get eewCancelled => 'Kinansela';

  @override
  String get eewCancelledNotice =>
      'Kinansela ng naglabas na ahensya ang alertong ito';

  @override
  String get eewFeedDown =>
      'Naputol ang koneksyon sa babala sa lindol — kumokonekta muli…';

  @override
  String get notifyPresetSection => 'Mabilisang setting';

  @override
  String get notifyPresetRecommended => 'Inirerekomenda';

  @override
  String get notifyPresetRecommendedDescription =>
      'Mga alerto sa lindol, panahon, at sakuna sa iyong lugar, kasama ang impormasyon sa tsunami at mga anunsyo — maliban sa ulat ng lindol na umuulit sa ulat ng intensidad';

  @override
  String get notifyPresetAll => 'Lahat';

  @override
  String get notifyPresetAllDescription =>
      'Lahat sa bawat channel, kasama ang mga lindol saanman sa Taiwan';

  @override
  String get notifyPresetEmergencyOnly => 'Emergency lamang';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      'Kapag may panganib lamang: mga alerto sa lindol na intensidad 4 pataas sa iyong lokasyon, mga babala sa panahon at sakuna sa iyong lugar, at mga babala sa tsunami';

  @override
  String get notifyPresetCustom => 'Custom';

  @override
  String get notifyPresetCustomDescription =>
      'Itakda ang bawat channel sa ibaba';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return 'Ilapat ang “$preset”?';
  }

  @override
  String get notifyPresetConfirmBody =>
      'Magbabago ang bawat channel sa ibaba para tumugma rito, at papalitan ang mga setting na isa-isa mong pinili.';

  @override
  String get notifyPresetApply => 'Ilapat';

  @override
  String get notifyPresetApplying => 'Inilalapat…';

  @override
  String get onboardingNotifyTitle => 'Iyong mga alerto';

  @override
  String get onboardingNotifyBody =>
      'Pumili ng panimulang setting. Maaari mong ayusin ang bawat channel sa Mga setting ng notipikasyon anumang oras, at bawat opsyon ay nananatiling may emergency na alerto sa lindol.';

  @override
  String get onboardingNotifySkip => 'Laktawan muna';

  @override
  String get seismometerTitle => 'Seismometer';

  @override
  String get seismometerIntensity => 'Instrumental na intensidad';

  @override
  String seismometerCalibrating(int seconds) {
    return 'Nagka-calibrate — huwag galawin ang telepono ($seconds s)';
  }

  @override
  String seismometerBuffering(int percent) {
    return 'Kinokolekta ang data $percent%';
  }

  @override
  String get seismometerMeasuring => 'Sinusukat';

  @override
  String get seismometerUnavailable =>
      'Walang magagamit na accelerometer ang device na ito';

  @override
  String get seismometerSessionMax => 'Pinakamataas na intensidad';

  @override
  String get seismometerAcceleration => 'Akselerasyon';

  @override
  String get seismometerPeakAcceleration => 'Pinakamataas na akselerasyon';

  @override
  String get seismometerSampleRate => 'Rate ng sampling';

  @override
  String get seismometerReset => 'I-reset';

  @override
  String get seismometerDisclaimer =>
      'Ihiga nang patag ang telepono sa matatag na ibabaw. Limitado ang katumpakan ng sensor ng telepono, kaya sanggunian lang ang pagbasang ito at hindi ito opisyal na intensidad ng CWA.';

  @override
  String get seismometerAlgorithm =>
      'Kinukuwenta gamit ang paraan ng instrumental intensity ng JMA na ginagamit ng ES-Net';

  @override
  String get waveformLayerSubtitle =>
      'Live na waveform at spectrogram ng istasyon, huling 5 minuto';

  @override
  String get waveformBand => 'Patayong bilis, 1–10 Hz';

  @override
  String waveformBehind(int seconds) {
    return 'Huli nang $seconds segundo';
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
  String get waveformMore => 'Tumingin pa sa QuakeNeko';

  @override
  String get waveformTrace => 'Waveform';

  @override
  String get waveformSpectrogram => 'Spectrogram';

  @override
  String get waveformQuiet => 'Mahina';

  @override
  String get waveformStrong => 'Malakas';

  @override
  String get waveformUsual => 'Karaniwan';

  @override
  String get waveformDotEmpty => 'Walang data';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$plot ng $station, huling 5 minuto';
  }

  @override
  String waveformNewest(String time) {
    return 'Pinakabagong data $time';
  }

  @override
  String get waveformNoData => 'Hindi nagpapadala ng data ang istasyong ito';

  @override
  String get waveformNoStations =>
      'Walang istasyong nagpapadala ng data ngayon';

  @override
  String get waveformDisclaimer =>
      'Data ng instrumento, sanggunian lang. Hindi ito opisyal na ulat o babala sa lindol.';

  @override
  String get trendRainPastHour => 'Ulan sa nakaraang 1 oras';

  @override
  String get trendRainHourLastReading =>
      'Ulan sa 1 oras hanggang sa huling sukat ng oras na ito';

  @override
  String get experimentalCategorySound => 'Tunog';

  @override
  String get experimentalCategoryGraphics => 'Graphics';

  @override
  String get experimentalCategoryTools => 'Mga tool';

  @override
  String get experimentalSeismometer => 'Seismometer';

  @override
  String get experimentalSeismometerSubtitle =>
      'Ipakita ang seismometer sa tab ng Datos';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle =>
      'LoRa off-grid na pagmemensahe (ginagawa pa)';

  @override
  String get experimentalMeshtasticWarningTitle =>
      'Ginagawa pa lang ang Meshtastic';

  @override
  String get experimentalMeshtasticWarningBody =>
      'Hindi pa tapos ang feature na ito. Maaaring magkaroon ng problema o hindi gumana. Kapag binuksan, lalabas ang Mesh sa Iba pa at magkakaroon ng Mesh layer ang mapa.';

  @override
  String get experimentalMeshtasticWarningConfirm => 'Buksan pa rin';

  @override
  String get aiChatTitle => 'AI Assistant';

  @override
  String get aiChatNew => 'Bagong usapan';

  @override
  String get aiChatAbout => 'Tungkol dito';

  @override
  String get aiChatInputHint => 'Magtanong tungkol sa lindol, panahon o bagyo…';

  @override
  String get aiChatSend => 'Ipadala';

  @override
  String get aiChatStop => 'Itigil';

  @override
  String get aiChatDisclaimer =>
      'Maaaring magkamali ang AI. Sa emergency, sundin ang opisyal na babala.';

  @override
  String get aiChatEmptyTitle => 'Ano ang gusto mong malaman?';

  @override
  String get aiChatSuggestionQuakes => 'May lindol ba kamakailan?';

  @override
  String get aiChatSuggestionRain => 'Uulan ba rito ngayong araw?';

  @override
  String get aiChatSuggestionTyphoon => 'May bagyo ba ngayon?';

  @override
  String get aiChatSuggestionAlerts =>
      'Anong mga babala sa sakuna ang umiiral?';

  @override
  String get aiChatThinking => 'Nag-iisip…';

  @override
  String get aiChatWaiting => 'Hinihintay ang sagot…';

  @override
  String get aiChatStopped => 'Itinigil';

  @override
  String get aiChatOpenSettings => 'Buksan ang settings';

  @override
  String get aiChatCopied => 'Nakopya';

  @override
  String get aiChatSetupTitle => 'Hindi pa naka-set up ang AI service';

  @override
  String get aiChatSetupBody =>
      'Ilagay ang URL, key at model ng sarili mong AI service para magsimula.';

  @override
  String get aiChatSetupAction => 'I-set up';

  @override
  String get aiIntroTitle => 'AI Assistant';

  @override
  String get aiIntroBody =>
      'Magtanong tungkol sa mga kamakailang lindol, panahon bukas o daan ng bagyo. Hahanapin muna ng AI ang datos ng DPIP nang real-time, saka sasagot sa iyong wika.';

  @override
  String get aiIntroOwnKeyTitle => 'Gamitin ang sarili mong AI service';

  @override
  String get aiIntroOwnKeyBody =>
      'Ilagay ang URL at key ng anumang AI service na compatible sa OpenAI at sumusuporta sa tool calls, gaya ng OpenAI, Google Gemini, Anthropic o OpenRouter. Ang paggamit at singil ay kinukuwenta ng iyong AI service.';

  @override
  String get aiIntroLocalTitle =>
      'Sa teleponong ito lang ang key; hindi sine-save ang usapan';

  @override
  String get aiIntroLocalBody =>
      'Nakatago ang API key sa key storage ng system (iOS Keychain, Android Keystore). Hindi ito ina-upload sa ExpTech at hindi nadadala sa ibang telepono sa pamamagitan ng backup. Hindi sine-save ang mga usapan: nawawala ang mga ito kapag isinara ang app.';

  @override
  String get aiIntroDataTitle => 'Saan napupunta ang datos';

  @override
  String get aiIntroDataBody =>
      'Direktang ipinapadala ang mga tanong mo mula sa teleponong ito papunta sa AI service na itinakda mo, hindi dumadaan sa ExpTech. Kapag kailangan ng AI ng datos, nagtatanong ang app sa pampublikong data server ng DPIP at ipinapadala lang ang query (gaya ng area code o petsa), hindi ang key o ang usapan. Para malaman ng AI kung saan ang \"dito\", sinasabi rin sa kaniya ang kasalukuyang township at mga naka-save na township sa app (pangalan at code lang).';

  @override
  String get aiIntroCautionTitle => 'Maaaring magkamali ang AI';

  @override
  String get aiIntroCautionBody =>
      'Para sa sanggunian lang ang mga sagot. Kapag maaaring may panganib, protektahan muna ang sarili at sundin ang opisyal na babala at tagubilin ng Central Weather Administration at ng pamahalaan.';

  @override
  String get aiIntroMcpTitle => 'Gumawa ng sarili mo';

  @override
  String get aiIntroMcpBody =>
      'Bukas din ang datos ng DPIP bilang MCP server — read-only, walang key na kailangan. Ikonekta ito sa Claude, ChatGPT o anumang tool na may MCP at gumawa ng sarili mong app.';

  @override
  String get aiIntroStart => 'Simulan ang setup';

  @override
  String get aiMcpTitle => 'DPIP MCP server';

  @override
  String get aiMcpBody =>
      'Magagamit agad ang address na ito ng anumang MCP client na sumusuporta sa Streamable HTTP.';

  @override
  String get aiMcpCopyUrl => 'Kopyahin ang URL';

  @override
  String get aiMcpCopyConfig => 'Kopyahin ang halimbawang config';

  @override
  String get aiMcpCopied => 'Nakopya';

  @override
  String get aiSettingsTitle => 'Settings ng AI';

  @override
  String get aiSettingsService => 'AI service';

  @override
  String get aiSettingsServiceBody =>
      'Gumagana ang anumang serbisyong compatible sa OpenAI (/chat/completions) na may tool calls. I-tap ang isang serbisyo sa ibaba para ilagay ang URL nito.';

  @override
  String get aiSettingsBaseUrl => 'API URL';

  @override
  String get aiSettingsBaseUrlHelper =>
      'Ang base URL ng API, karaniwang nagtatapos sa /v1.';

  @override
  String get aiSettingsUrlEmpty => 'Maglagay ng URL';

  @override
  String get aiSettingsUrlInvalid => 'Hindi ito wastong URL';

  @override
  String get aiSettingsUrlInsecure =>
      'Gumamit ng https://. Pinapayagan lang ang http:// para sa teleponong ito mismo (localhost).';

  @override
  String get aiSettingsApiKey => 'API key';

  @override
  String get aiSettingsApiKeyHelper =>
      'Sa key storage lang ng teleponong ito nakatago. Iwanang blangko kung walang key na kailangan ang serbisyo.';

  @override
  String get aiSettingsApiKeySaved =>
      'May naka-save nang key. Iwanang blangko para panatilihin ito; buburahin ito kapag pinalitan ang URL ng serbisyo.';

  @override
  String get aiSettingsShowKey => 'Ipakita ang key';

  @override
  String get aiSettingsHideKey => 'Itago ang key';

  @override
  String get aiSettingsRemoveKey => 'Burahin ang naka-save na key';

  @override
  String get aiSettingsKeyRemoved => 'Nabura ang key';

  @override
  String get aiSettingsModel => 'Model';

  @override
  String get aiSettingsModelHelper =>
      'Dapat sumusuporta sa tool calls (function calling). Ipinapakita ng button sa kanan ang mga model ng serbisyo.';

  @override
  String get aiSettingsModelEmpty => 'Maglagay o pumili ng model';

  @override
  String get aiSettingsFetchModels => 'Ilista ang mga model';

  @override
  String get aiSettingsFilterModels => 'Hanapin ang model';

  @override
  String get aiSettingsNoModels =>
      'Walang inililistang model ang serbisyong ito. I-type na lang ang pangalan ng model.';

  @override
  String get aiSettingsSave => 'I-save';

  @override
  String get aiSettingsSaved => 'Na-save';

  @override
  String get aiSettingsSaveFailed =>
      'Hindi na-save ang mga setting. Pakisubukang muli.';

  @override
  String get aiSettingsPrivacy => 'Privacy';

  @override
  String get aiSettingsPrivacyBody =>
      'Nasa key storage ng teleponong ito ang key at hindi ito ina-upload sa ExpTech. Sa pagitan lang ng teleponong ito at ng iyong AI service dumadaan ang usapan, at hindi ito sine-save. Kapag naghahanap ng datos ang AI, ang query lang ang ipinapadala sa data server ng DPIP.';

  @override
  String get aiSettingsForget => 'Burahin lahat ng settings ng AI';

  @override
  String get aiSettingsForgetTitle => 'Burahin ang settings ng AI?';

  @override
  String get aiSettingsForgetBody =>
      'Buburahin sa teleponong ito ang URL, model at key.';

  @override
  String get aiSettingsForgetConfirm => 'Burahin';

  @override
  String get aiSettingsForgotten => 'Nabura ang settings ng AI';

  @override
  String get aiToolEarthquake => 'datos ng lindol';

  @override
  String get aiToolWeather => 'datos ng panahon';

  @override
  String get aiToolTyphoon => 'datos ng bagyo';

  @override
  String get aiToolTsunami => 'datos ng tsunami';

  @override
  String get aiToolNotices => 'abiso sa sakuna';

  @override
  String get aiToolPlaces => 'lugar';

  @override
  String get aiToolTimeline => 'oras ng datos';

  @override
  String get aiToolOther => 'datos';

  @override
  String aiToolRunning(String subject) {
    return 'Hinahanap ang $subject…';
  }

  @override
  String aiToolDone(String subject) {
    return 'Nahanap ang $subject';
  }

  @override
  String aiToolFailed(String subject) {
    return 'Hindi mahanap ang $subject';
  }

  @override
  String get aiErrorUnauthorized =>
      'Hindi wasto o expired ang API key, o wala itong access sa model na ito.';

  @override
  String get aiErrorNotFound =>
      'Hindi nahanap ang API o model. Suriin ang URL at pangalan ng model.';

  @override
  String get aiErrorRateLimited =>
      'Naabot na ang rate limit o quota ng iyong AI service. Subukang muli mamaya o suriin ang iyong plan.';

  @override
  String get aiErrorRejected =>
      'Tinanggihan ng AI service ang request. Maaaring hindi sumusuporta sa tool calls ang model.';

  @override
  String get aiErrorServer =>
      'Nagkaproblema ang AI service. Subukang muli mamaya.';

  @override
  String get aiErrorNetwork =>
      'Hindi maabot ang AI service. Suriin ang iyong koneksyon.';

  @override
  String get aiErrorTimeout =>
      'Masyadong natagalan ang AI service sa pagsagot.';

  @override
  String get aiErrorBadResponse =>
      'Hindi mabasa ang sagot ng AI service. Maaaring hindi API na compatible sa OpenAI ang URL na ito.';

  @override
  String get aiErrorToolsUnavailable =>
      'Hindi maabot ang data server ng DPIP. Subukang muli mamaya.';

  @override
  String get aiErrorTooManySteps =>
      'Masyadong maraming beses naghanap ng datos ang AI nang walang sagot. Subukan ang mas tiyak na tanong.';

  @override
  String aiErrorServiceSaid(String detail) {
    return 'Sabi ng serbisyo: $detail';
  }

  @override
  String get locationModeTitle => 'Lokasyon at lugar ng alerto';

  @override
  String get locationModeAuto => 'Awtomatiko (GPS)';

  @override
  String get locationModeAutoSubtitle =>
      'Sinusundan ng lokasyon at lugar ng alerto ang iyong telepono at kusang nag-a-update habang gumagalaw ka. Inirerekomenda.';

  @override
  String get locationModeManual => 'Manwal na pumili ng bayan';

  @override
  String get locationModeManualSubtitle =>
      'Laging ginagamit ang bayang pinili mo, at pinapatay ang GPS.';

  @override
  String locationModeManualSummary(String place) {
    return 'Manwal: $place';
  }

  @override
  String locationModeManualBanner(String place) {
    return 'Manwal na nakatakda. Nakapirmi sa $place ang iyong lokasyon at lahat ng alerto, at nakapatay ang GPS. Kapag wala ka roon, maaaring hindi mo matanggap ang mga emergency alert para sa kinaroroonan mo.';
  }

  @override
  String get locationModeSwitchToAuto => 'Bumalik sa awtomatiko (GPS)';

  @override
  String get locationModeChangeTown => 'Palitan ang bayan';

  @override
  String get locationModeWarningTitle =>
      'Huwag itakda nang manwal ang lokasyon maliban kung kailangan';

  @override
  String get locationModeWarningGpsOff =>
      'Papatayin ang GPS, at hindi na susunod sa iyo ang lokasyon mo';

  @override
  String get locationModeWarningFixedTown =>
      'Lahat ng alerto — kasama ang earthquake early warning — ay para lang sa bayang pinili mo';

  @override
  String get locationModeWarningMayMiss =>
      'Kapag wala ka sa bayang iyon, maaaring hindi mo matanggap ang mga emergency alert para sa kinaroroonan mo';

  @override
  String get locationModeWarningHint =>
      'Panatilihin itong awtomatiko maliban kung hindi makakuha ng lokasyon ang telepono mo.';

  @override
  String get locationModeWarningAcknowledge =>
      'Naiintindihan kong maaaring hindi ko matanggap ang mga emergency alert para sa kinaroroonan ko';

  @override
  String get locationModeWarningContinue => 'Itakda pa rin nang manwal';

  @override
  String get locationModeKeepAuto => 'Manatiling awtomatiko';

  @override
  String get locationModePickTownTitle => 'Pumili ng bayan';

  @override
  String get locationModeSwitchedToAuto =>
      'Bumalik sa awtomatiko — hinahanap ang lokasyon gamit ang GPS';

  @override
  String get homeManualLocationHint =>
      'Manwal na nakatakda ang lokasyon — i-tap para bumalik sa awtomatiko';

  @override
  String locationModeWarningDismiss(int days) {
    return 'Isara nang $days araw';
  }

  @override
  String get locationModeManualBadge => 'Manwal na nakatakda ang lokasyon';

  @override
  String get eventHazardEarthquake => 'Lindol';

  @override
  String get eventHazardTsunami => 'Tsunami';

  @override
  String get eventHazardWind => 'Malakas na hangin';

  @override
  String get eventHazardHeavyRain => 'Malakas na ulan';

  @override
  String get eventHazardFlood => 'Baha';

  @override
  String get eventHazardRiverRise => 'Pagtaas ng ilog';

  @override
  String get eventHazardDamRelease => 'Pagpapakawala ng dam';

  @override
  String get eventHazardSwell => 'Malalaking alon';

  @override
  String get eventHazardDebrisFlow => 'Daloy ng putik at bato';

  @override
  String get eventHazardLandslideDam => 'Landslide dam';

  @override
  String get eventHazardThunderstorm => 'Bagyong may kulog';

  @override
  String get eventHazardFog => 'Makapal na hamog';

  @override
  String get eventHazardRoadClosure => 'Sarado ang kalsada';

  @override
  String get eventHazardAnnouncement => 'Anunsyo';

  @override
  String get eventHazardClosure => 'Walang pasok sa trabaho at klase';

  @override
  String get eventHazardOther => 'Iba pa';

  @override
  String get eventStatusCancelled => 'Binawi';

  @override
  String get eventStatusOpenEnded => 'Wala pang oras ng pagtatapos';

  @override
  String get eventStatusActive => 'Umiiral';

  @override
  String get eventStatusEnded => 'Natapos na';

  @override
  String eventReportSerial(int serial) {
    return 'Ulat $serial';
  }

  @override
  String get eventReportKindIssue => 'Inilabas';

  @override
  String get eventReportKindUpdate => 'Update';

  @override
  String get eventReportKindCorrect => 'Naiwasto na';

  @override
  String get eventReportKindCancel => 'Pagbawi';

  @override
  String get eventReportKindUnknown => 'Hindi alam';

  @override
  String get eventDetailTitle => 'Detalye ng kaganapan';

  @override
  String get eventDetailReports => 'Lahat ng ulat';

  @override
  String eventDetailEnds(String time) {
    return 'Matatapos: $time';
  }

  @override
  String get eventDetailEndsUndetermined => 'hindi pa tiyak';

  @override
  String get eventDetailShowOriginal => 'Ipakita ang orihinal';

  @override
  String get eventDetailShowTranslation => 'Ipakita ang salin';

  @override
  String eventDetailShowAll(int count) {
    return 'Ipakita lahat ($count)';
  }

  @override
  String get eventDetailShowLess => 'Ipakita ang mas kaunti';

  @override
  String get eventDetailEewLatest => 'Pinakabagong tantiya';

  @override
  String get eventDetailIntensityByArea => 'Intensity bawat lugar';

  @override
  String get eventDetailMissingStations => 'Mga istasyong hindi nag-uulat';

  @override
  String get eventDetailTsunamiByArea => 'Tantiya bawat lugar';

  @override
  String get eventDetailTsunamiObserved => 'Naobserbahan';

  @override
  String get eventDetailAffectedAreas => 'Mga apektadong lugar';

  @override
  String get eventDetailStations => 'Mga istasyon';

  @override
  String get eventFactMagnitude => 'Magnitude';

  @override
  String get eventFactDepth => 'Lalim';

  @override
  String get eventFactMaxIntensity => 'Pinakamataas na intensity';

  @override
  String get eventFactEpicenter => 'Epicenter';

  @override
  String get eventFactOriginTime => 'Oras ng pangyayari';

  @override
  String get eventFactSerial => 'Ulat';

  @override
  String get eventFactWaveHeight => 'Taas ng alon';

  @override
  String get eventFactArrivalTime => 'Oras ng pagdating';

  @override
  String get eventFactRainfall => 'Ulan kada oras';

  @override
  String get eventFactWindSpeed => 'Bilis ng hangin';

  @override
  String get eventFactGust => 'Bugso';

  @override
  String get eventFactVisibility => 'Visibility';

  @override
  String get eventFactWaterLevel => 'Lebel ng tubig';

  @override
  String get eventFactWarningLevel => 'Lebel ng babala';

  @override
  String get eventFactLightningStrikes => 'Bilang ng kidlat';

  @override
  String get eventFactRoad => 'Kalsada';

  @override
  String get eventFactLocation => 'Lokasyon';

  @override
  String get eventFactStation => 'Istasyon';

  @override
  String get eventUntranslatedTag => 'Hindi pa naisasalin';

  @override
  String get eventUntranslatedNotice =>
      'Hindi pa ito naisasalin sa iyong wika, kaya ipinapakita ang orihinal na Chinese.';

  @override
  String get liveUpdateChannelName =>
      'Live na update ng maagang babala sa lindol';

  @override
  String get liveUpdateChannelDescription =>
      'Ipinapakita sa status bar ang pinakabagong ulat at ang countdown bago dumating ang pagyanig, nang walang tunog.';

  @override
  String get liveUpdateKindWarning => 'Emergency na alerto sa lindol';

  @override
  String get liveUpdateKindForecast => 'Maagang babala sa lindol';

  @override
  String get liveUpdateKindCancelled => 'Ulat ng pagkansela';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial (huli)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial (kinansela)';
  }

  @override
  String get liveUpdateSourceCwa => 'CWA';

  @override
  String get liveUpdatePrecisionUsable => 'Sapat ang katumpakan';

  @override
  String get liveUpdatePrecisionLow => 'Mababa ang katumpakan';

  @override
  String get liveUpdatePrecisionAssumed => 'Ipinapalagay na episentro';

  @override
  String get liveUpdateNoSourceParameters =>
      'Walang tantiya ng source parameter';

  @override
  String get liveUpdateLocalRealtime => 'Dito · live';

  @override
  String get liveUpdateMaxEstimate => 'Pinakamataas na tantiya';

  @override
  String get liveUpdateArrived => 'Dumating';

  @override
  String get liveUpdateCancelledChip => 'Kinansela';

  @override
  String get liveUpdateNotProvided => 'Wala';

  @override
  String get liveUpdateNoteCancelled =>
      'Kinansela ang emergency na alerto sa lindol kanina';

  @override
  String get liveUpdateNoteFinal => 'Abangan ang mga susunod na impormasyon.';

  @override
  String get liveUpdateNoteSevere =>
      'Espesyal na babala ng emergency na alerto sa lindol, ingatan ang sarili.';

  @override
  String get liveUpdateNoteFirstAlert =>
      'Naglabas ng emergency na alerto sa lindol, mag-ingat sa malakas na pagyanig.';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return 'May natukoy na malakas na acceleration, kaya tinatayang intensity $intensity.';
  }

  @override
  String get liveUpdateNoteDirect =>
      'Intensity na direktang tinantiya mula sa real-time na datos.';

  @override
  String get liveUpdateNoteLowPrecision =>
      'Kaunting istasyon lang ang ginamit, kaya maaaring mababa ang katumpakan ng episentro.';

  @override
  String get liveUpdateDisclaimer =>
      'Ang huling resulta ay ang inilabas ng CWA';

  @override
  String get liveUpdateIntensityLevelSuffix => '';

  @override
  String get liveUpdateIntensityLowerSuffix => '−';

  @override
  String get liveUpdateIntensityUpperSuffix => '+';

  @override
  String get liveUpdateArrivalLabel => 'Pagdating';

  @override
  String get notifyVolumeSection => 'Volume';

  @override
  String get notifyVolumeExplain =>
      'Karaniwang tumutunog pa rin ang volume ng alarm kahit naka-silent o naka-vibrate ang phone. Sumusunod ang volume ng notification sa volume ng notification ng phone at hindi tumutunog kapag naka-silent.';

  @override
  String get notifyVolumeChoiceAlarm => 'Volume ng alarm';

  @override
  String get notifyVolumeChoiceNotification => 'Volume ng notification';

  @override
  String get notifyVolumeChoiceByLevel => 'Ayon sa antas ng alerto';

  @override
  String get notifyVolumeChoiceByLevelDetail =>
      'Volume ng alarm para sa malalaking alerto, volume ng notification para sa iba';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume (default)';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => 'Punto ng hamog';

  @override
  String get homeDetailRainChance => 'Tyansa ng ulan';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return 'Pinakamataas $pop% · Avg na halumigmig $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return 'Rurok ng ulan $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return 'Pinakamalakas na hangin $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return 'Pakiramdam $min°–$max°';
  }

  @override
  String get homeDetailElevation => 'Taas';

  @override
  String homeDetailBeaufort(String level) {
    return 'Antas $level';
  }

  @override
  String get moreSectionAccount => 'Account';

  @override
  String get accountTitle => 'ExpTech account';

  @override
  String get accountSignedOut => 'Hindi naka-sign in';

  @override
  String get accountOptional =>
      'Opsyonal ang pag-sign in. Gumagana ang mga alerto sa lindol, lagay ng panahon at notification kahit walang account.';

  @override
  String get accountSignIn => 'Mag-sign in o mag-sign up';

  @override
  String get accountSigningIn => 'Nagsa-sign in…';

  @override
  String get accountSignInHint =>
      'Magbubukas ang browser. Ilagay ang email mo at ang verification code na matatanggap mo; walang password. Gagawa ng account sa unang pag-sign in.';

  @override
  String accountUserId(String id) {
    return 'User ID $id';
  }

  @override
  String get accountManage => 'Pamahalaan ang account';

  @override
  String get accountDelete => 'I-delete ang account';

  @override
  String get accountDeleteHint =>
      'Magbubukas ang website, kung saan matatapos ang pag-delete.';

  @override
  String get accountSignOut => 'Mag-sign out';

  @override
  String get accountSignOutTitle => 'Mag-sign out sa ExpTech account?';

  @override
  String get accountSignOutBody =>
      'Aalisin ang sign-in sa teleponong ito at babawiin ang access nito.';

  @override
  String get accountSignOutNotRevoked =>
      'Naka-sign out na sa teleponong ito, pero hindi maabot ang server kaya hindi nabawi ang access. Puwede mong burahin ang token na “DPIP” sa pahina ng account.';

  @override
  String get accountErrorNetwork =>
      'Hindi maabot ang sign-in server. Suriin ang network at subukan ulit.';

  @override
  String get accountErrorServer =>
      'May problema ang sign-in server. Subukan ulit mamaya.';

  @override
  String get accountErrorRejected =>
      'Hindi natapos ang pag-sign in. Subukan ulit.';

  @override
  String get accountErrorTooManyTokens =>
      'Naabot na ng account na ito ang limitasyon ng API token. Burahin ang hindi na ginagamit sa pahina ng account, saka mag-sign in ulit.';

  @override
  String get accountErrorNoBrowser => 'Walang mabuksang browser.';

  @override
  String get accountErrorStorage =>
      'Hindi ligtas na mai-save ng teleponong ito ang sign-in, kaya hindi ka naka-sign in.';

  @override
  String get accountErrorExpired =>
      'Hindi na valid ang sign-in mo. Mag-sign in ulit.';

  @override
  String get mapEventNoArea => 'Walang lugar na maimarka ang kaganapang ito';

  @override
  String get mapEventAreaFailed => 'Hindi ma-load ang lugar ng kaganapan';

  @override
  String yearReviewTitle(int year) {
    return 'Ang $year Mo sa Pagbabalik-tanaw';
  }

  @override
  String get yearReviewBannerSubtitle => 'Tingnan ang taon mo kasama ang DPIP';

  @override
  String get yearReviewClose => 'Isara';

  @override
  String yearReviewIntroHeadline(int year) {
    return 'Ang $year mo sa pagbabalik-tanaw';
  }

  @override
  String get yearReviewIntroBody =>
      'Isang taon ng lindol at panahon na sabay nating binantayan.';

  @override
  String get yearReviewTapHint => 'I-tap para magpatuloy';

  @override
  String get yearReviewPrivacyNote =>
      'Hindi kailanman ina-upload sa server ang lokal na data.';

  @override
  String get yearReviewUsageTitle => 'Paggamit ng app';

  @override
  String get yearReviewUsageEmpty =>
      'Wala pang naitalang paggamit — kita tayo sa susunod na taon.';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return 'Nagsimulang magtala noong $date — kita tayo sa susunod na taon.';
  }

  @override
  String get yearReviewUsageOpens => 'Bilang ng pagbukas';

  @override
  String get yearReviewUsageActiveDays => 'Aktibong araw';

  @override
  String get yearReviewUsageMinutes => 'Oras sa app';

  @override
  String get yearReviewUsageBusiestHour => 'Pinakabusyng oras';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => 'Pinakamadalas buksan';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count araw',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minuto',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => 'Mga napuntahan';

  @override
  String get yearReviewTrackEmpty =>
      'Magre-record ang trail kapag nakabukas ang background na lokasyon.';

  @override
  String get yearReviewTrackKmLabel => 'Distansya (km)';

  @override
  String yearReviewTrackLoop(String laps) {
    return '$laps ikot sa Taiwan';
  }

  @override
  String get yearReviewTrackPlaces => 'Mga lugar na binisita';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lugar',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => 'Mga location fix';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fix',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => 'Pinakabusyng buwan';

  @override
  String yearReviewTrackMonth(int month) {
    return 'Buwan $month';
  }

  @override
  String get yearReviewTrackNorth => 'Pinakahilaga';

  @override
  String get yearReviewTrackSouth => 'Pinakatimog';

  @override
  String get yearReviewTrackEast => 'Pinakasilangan';

  @override
  String get yearReviewTrackWest => 'Pinakakanluran';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => 'Mga lindol na naramdaman';

  @override
  String get yearReviewQuakesEmpty =>
      'Itakda ang iyong lokasyon para makita ito.';

  @override
  String get yearReviewQuakesFelt => 'Bilang ng intensity 1 pataas';

  @override
  String get yearReviewQuakesNone => 'Walang naramdamang lindol ngayong taon';

  @override
  String get yearReviewQuakesMaxIntensity => 'Pinakamalakas na intensity';

  @override
  String get yearReviewQuakesStrongest => 'Ang pinakamalakas';

  @override
  String get yearReviewQuakesMagnitudeLabel => 'Magnitude';

  @override
  String yearReviewQuakesCity(String city) {
    return 'Kinuwenta para sa $city';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return 'Ang $year mo kasama ang DPIP';
  }

  @override
  String get yearReviewSummaryOpens => 'Bilang ng pagbukas';

  @override
  String get yearReviewSummaryDistance => 'Distansya';

  @override
  String get yearReviewSummaryQuakes => 'Naramdamang lindol';

  @override
  String get yearReviewSummaryNoData => 'Wala pang data';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count beses',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km km';
  }

  @override
  String get yearReviewShare => 'Ibahagi';

  @override
  String get yearReviewShareFailed => 'Hindi maibahagi. Subukan muli.';

  @override
  String yearReviewShareSubject(int year) {
    return 'Ang $year kong pagbabalik-tanaw';
  }

  @override
  String get yearReviewPlacesTitle => 'Kung saan ka nagtagal';

  @override
  String get yearReviewPlacesTowns => 'Mga bayan na napuntahan';

  @override
  String get yearReviewPlacesTopTitle => 'Pinakamatagal na tinirhan';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours oras';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town ($city)';
  }

  @override
  String get yearReviewPlacesOvernight => 'Pinakamadalas matulugan';

  @override
  String get yearReviewPlacesEmpty =>
      'Magre-record ang mga napuntahan kapag nakabukas ang background na lokasyon.';

  @override
  String get yearReviewWeatherTitle => 'Panahon sa iyong lokasyon';

  @override
  String get yearReviewWeatherHottest => 'Pinakamainit';

  @override
  String get yearReviewWeatherColdest => 'Pinakamalamig';

  @override
  String get yearReviewWeatherWettest =>
      'Pinakamalakas na ulan sa isang oras (mm)';

  @override
  String get yearReviewWeatherDays => 'Mga araw na naitala';

  @override
  String get yearReviewWeatherEmpty => 'Wala pang naitalang panahon';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return 'Nagsimulang magtala noong $date — kita tayo sa susunod na taon.';
  }

  @override
  String get yearReviewQuakeMonthsTitle => 'Naramdamang lindol bawat buwan';

  @override
  String get yearReviewQuakeMonthsByMonth => 'Bilang bawat buwan';

  @override
  String get yearReviewQuakeDistribution => 'Pagkakahati ayon sa intensity';

  @override
  String get yearReviewQuakeLatest => 'Pinakabago';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => 'Pumili ng larawan';

  @override
  String get yearReviewPictureSummary => 'Buod';

  @override
  String get yearReviewPictureUsage => 'Paggamit ng app';

  @override
  String get yearReviewPicturePlaces => 'Mga lugar';

  @override
  String get yearReviewPictureTrack => 'Paggalaw';

  @override
  String yearReviewPictureTrackNote(int month) {
    return 'Ipinapakita ng larawang ito ang tinatayang dinaanan mo noong ika-$month buwan, hanggang mga 1 km. Maaaring mahulaan ng makakakita kung saan ka madalas.';
  }

  @override
  String get yearReviewPictureFailed =>
      'Hindi magawa ang larawan. Subukan muli.';

  @override
  String get yearReviewPictureSummaryCaption =>
      'Ang buong taon mo sa isang larawan';

  @override
  String get yearReviewPictureUsageCaption =>
      'Mga oras na binubuksan mo ang DPIP';

  @override
  String get yearReviewPicturePlacesCaption =>
      'Mga bayan na napuntahan mo, sa mapa';

  @override
  String get yearReviewTaiwanQuakesTitle => 'Mga lindol sa Taiwan ngayong taon';

  @override
  String get yearReviewTaiwanQuakesCount =>
      'Mga lindol na magnitude 4.0 pataas';

  @override
  String get yearReviewTaiwanQuakesLegend =>
      'Ipinapakita ng kulay ng mga county ang pinakamalakas na intensity na naramdaman nila ngayong taon. Ang ✕ ay sentro ng lindol: mas malaki kapag mas malakas.';

  @override
  String get yearReviewTaiwanQuakesByMonth =>
      'Mga lindol na magnitude 4.0 pataas ayon sa buwan';

  @override
  String get yearReviewTaiwanQuakesEmpty =>
      'Hindi makuha ang datos ng lindol sa buong bansa';

  @override
  String get yearReviewTaiwanQuakesNone =>
      'Walang lindol na magnitude 4.0 pataas ngayong taon';
}
