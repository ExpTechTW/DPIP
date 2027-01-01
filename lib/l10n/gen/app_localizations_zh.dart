// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '北緯 $lat 度';
  }

  @override
  String get onboardingSkipBody =>
      '未授權定位與通知,DPIP 將無法即時通知你所在地的地震與災害。你仍可稍後在設定中開啟。';

  @override
  String get rainInterval24h => '24 時';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return '預計 $minutes 分鐘後停止下大雨';
  }

  @override
  String get mapTimelineObserved => '觀測';

  @override
  String get mapTimelineScrubPaused => '拖動過快，影格更新已暫停；放慢速度即可恢復。';

  @override
  String get regionSelectTitle => '選擇地區';

  @override
  String get skyTimeNoon => '正午';

  @override
  String get radarCountyOutlineSubtitle => '讓縣市界線在雷達回波下仍然清楚。';

  @override
  String get mapLayerSatelliteB03 => 'ひまわり 可見光-紅(B03)';

  @override
  String get reportFilterIntensity => '震度';

  @override
  String get mapLayerLightning => '閃電';

  @override
  String get restroomTypeMale => '男廁所';

  @override
  String get meshtasticLastReceived => '最近接收';

  @override
  String get reportDetailSortByCounty => '依縣市排序';

  @override
  String get onboardingPermUnusedApp => '保持 App 啟用';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android 會暫停你長期未開啟的 App 並撤銷其權限，這會讓災害警報無法送達你所在地。';

  @override
  String get onboardingPermBackgroundExec => '背景執行';

  @override
  String get onboardingPermBackgroundExecDesc => '關閉時，App 不會被喚醒回報你的位置。';

  @override
  String get onboardingPermVendorPower => '手機廠商省電設定';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand 會停止你最近沒開過的 App 的背景作業。App 無法偵測或變更，請手動允許。';
  }

  @override
  String get homeRainTrendScattered => '可能會有零星降雨';

  @override
  String get meshtasticUptime => '運行時間';

  @override
  String get weatherRankingTempExtremes => '溫度極值';

  @override
  String get themeLight => '淺色';

  @override
  String get mapTerrainReliefHint => '在底圖上顯示立體地形陰影';

  @override
  String get meshtasticEmptyMessage => '（空白訊息）';

  @override
  String get moreSectionRegion => '地區';

  @override
  String get mapLayerSatellite => 'ひまわり 紅外線(B13)';

  @override
  String get aedHoursSaturday => '週六開放時間';

  @override
  String get moonPhaseNew => '新月';

  @override
  String get notifySectionEew => '地震速報';

  @override
  String get mapResetNorth => '回到北方';

  @override
  String get rainInterval2d => '2 日';

  @override
  String get mapTownLabelsHint => '放大時顯示鄉鎮名稱';

  @override
  String get commonCancel => '取消';

  @override
  String get notifyOptTsunamiWarning => '只接收海嘯警報';

  @override
  String get mapLayerSatelliteBtdFog => 'ひまわり 夜間霧';

  @override
  String get moreSectionAdvanced => '進階';

  @override
  String get moreSectionMesh => 'Mesh 網路';

  @override
  String get weatherRankingExtremeRange => '日溫差';

  @override
  String get permissionsTitle => '權限檢查';

  @override
  String get permissionsAttention => '權限需要處理';

  @override
  String get permissionsBody => 'DPIP 需要這些權限才能即時通知你。收不到警報時，通常就是其中一項尚未開啟。';

  @override
  String get notifySettingsMenu => '通知設定';

  @override
  String mapAppDefault(String app) {
    return '$app（預設）';
  }

  @override
  String get trendRange24h => '24 小時';

  @override
  String get mapLayerStyleJmaTooltip => '灰階為底，−40 °C 以下上色，凸顯雲頂高度';

  @override
  String get mapLayerRain => '雨量';

  @override
  String get mapLayerQpesums => '未來 1 小時降水預報';

  @override
  String get mapOverlaySectionMap => '地圖';

  @override
  String get mapTerrainRelief => '地形立體感';

  @override
  String get mapLegendCollapse => '收合圖例';

  @override
  String get updateAvailableTitle => '有新版本';

  @override
  String updateAvailableBody(String version) {
    return '新版本 $version 已發布。';
  }

  @override
  String get updateAvailableStoreBody => '商店已有新的更新可供下載。';

  @override
  String get updateSkip => '略過此次';

  @override
  String get updateViewChangelog => '查看更新內容';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play 商店';

  @override
  String get updateDownload => '下載更新';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '從 $from 更新至 $to';
  }

  @override
  String get changelogShowSnapshots => '顯示測試版';

  @override
  String get changelogTitle => '更新日誌';

  @override
  String get reportFilterOrderDesc => '降序';

  @override
  String get meshtasticExcludeMqttSubtitle => '經網際網路橋接、並非無線電聽到的節點';

  @override
  String get reportFilterIntensityInfoTitle => '震度新制與舊制';

  @override
  String get mapLayerTyphoon => '颱風';

  @override
  String get radarOverlayMenuTooltip => '雷達圖層選項';

  @override
  String get meshtasticNodes => '節點';

  @override
  String get meshtasticSend => '傳送';

  @override
  String get typhoonOverlayStormL7Tooltip => '七級暴風圈＋平均圓（紫色）';

  @override
  String get aedType => '場所類型';

  @override
  String get termsOfService => '服務條款';

  @override
  String get typhoonLegendCircle25 => '十級風暴風圈';

  @override
  String get sponsorTitle => '支援 DPIP';

  @override
  String get mapNavSatellite => '衛星';

  @override
  String homeRainTrendUpdated(String time) {
    return '更新 $time';
  }

  @override
  String get onboardingNext => '下一步';

  @override
  String get weatherRankingMergeTown => '鄉鎮';

  @override
  String get mapLayerMonitor => '強震監視器';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP 官方 Threads';

  @override
  String get moreInstagram => 'DPIP 官方 Instagram';

  @override
  String get moreFacebook => 'DPIP Facebook 粉專';

  @override
  String get sponsorSubscriptions => '訂閱制';

  @override
  String typhoonValueLon(String lon) {
    return '東經 $lon 度';
  }

  @override
  String get skyTime => '天空時間';

  @override
  String get weatherModeCloudy => '多雲';

  @override
  String get skyTimeDusk => '暮色';

  @override
  String get meshtasticFirmware => '韌體';

  @override
  String get reportFilterDateEndNote => '結束日：當日 24:00（臺北時間）';

  @override
  String get reportFilterSortMagnitude => '規模';

  @override
  String get meshtasticSilent => '已靜默';

  @override
  String get mapLayerCategoryEarthquake => '地震與海嘯';

  @override
  String get mapLayerSatelliteB12 => 'ひまわり 臭氧(B12)';

  @override
  String get restroomCategoryOther => '其他';

  @override
  String homeForecastHighLow(String high, String low) {
    return '最高 $high°C · 最低 $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => '開啟設定';

  @override
  String get mapLegendExpand => '圖例';

  @override
  String get monitorIntensityRanking => '各地震度排行';

  @override
  String get eewNone => '目前沒有地震速報';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => '海嘯消息、海嘯警報';

  @override
  String get meshtasticLayerOptions => '節點選項';

  @override
  String get onboardingAgreeContinue => '同意並繼續';

  @override
  String get commonRetry => '重試';

  @override
  String get meshtasticNodeId => '節點 ID';

  @override
  String reportDetailNumbered(String number) {
    return '編號 $number 顯著有感地震';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => '含平均圓';

  @override
  String get disasterMapOverlayRestroomTooltip => '顯示公廁';

  @override
  String get weatherRankingTitle => '觀測排行';

  @override
  String get homeRainTrendHeavySustained => '未來 1 小時會有持續大雨';

  @override
  String get notifySectionTsunami => '海嘯';

  @override
  String get restroomCategoryPark => '公園';

  @override
  String get moreLinkOpenFailed => '無法開啟連結';

  @override
  String get themeDark => '深色';

  @override
  String get sponsorRestore => '恢復購買';

  @override
  String get meshtasticChannelWorking => '正在設定 DPIP 頻道…';

  @override
  String get meshtasticRegionSwitch => '切換為 TW';

  @override
  String get meshtasticTraffic => '流量';

  @override
  String get mapLayerStyleBdTooltip => 'Dvorak BD 曲線——熱帶氣旋強度分析的階梯灰階';

  @override
  String get disasterMapOverlayAedTooltip => '顯示 AED 位置';

  @override
  String get mapLayerHumidity => '濕度';

  @override
  String get mapLayerSatelliteTransparentNight => '夜間 = 透明,顯示底圖';

  @override
  String get meshtasticScanning => '掃描中…';

  @override
  String regionSelectFull(int max) {
    return '最多只能選擇 $max 個地區';
  }

  @override
  String get meshtasticNewMessages => '新訊息';

  @override
  String get meshtasticBatteryHistory => '電量歷史';

  @override
  String get meshtasticStatAvg => '平均';

  @override
  String get meshtasticStatPeak => '峰值';

  @override
  String get meshtasticStatDrain => '掉電';

  @override
  String get meshtasticStatEta => '預估可用';

  @override
  String get meshtasticStatFull => '充滿';

  @override
  String get meshtasticStatTrend => '趨勢';

  @override
  String get meshtasticStatCharging => '充電中';

  @override
  String get meshtasticStatStable => '穩定';

  @override
  String get meshtasticNodesTotal => '已知';

  @override
  String get meshtasticNodesOnline => '在線';

  @override
  String get meshtasticRx => '接收';

  @override
  String get meshtasticTx => '發送';

  @override
  String get meshtasticNodesHistory => '節點數歷史';

  @override
  String get meshtasticTrafficHistory => '流量歷史';

  @override
  String meshtasticEtaHours(int n) {
    return '約 $n 小時';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '約 $n 天';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'ExpTech 官方網站';

  @override
  String get navMore => '更多';

  @override
  String get meshtasticDpipChannel => 'DPIP 頻道';

  @override
  String get disasterMapOverlaySectionLayers => '圖層';

  @override
  String get mapLayerSatelliteB05 => 'ひまわり 近紅外(B05)';

  @override
  String get typhoonLabelNe => '東北側';

  @override
  String get meshtasticCopied => '已複製訊息';

  @override
  String get reportListEmpty => '目前沒有地震報告';

  @override
  String get reportListEnd => '已到最後一頁';

  @override
  String get mapLayerSatelliteTruecolor => 'ひまわり 真彩色';

  @override
  String get typhoonOverlaySectionExtra => '覆蓋層';

  @override
  String get eewSWave => '震波';

  @override
  String get meshtasticBusyTitle => '另一個 App 正在使用這台裝置';

  @override
  String get restroomCategoryCultural => '文化育樂活動場所';

  @override
  String get typhoonLabelWind => '近中心最大風速';

  @override
  String get radarGlobalOutlineHint => '各國國界外框';

  @override
  String get notifyEvacuation => '防災資訊';

  @override
  String get typhoonLegendCircle15 => '七級風暴風圈';

  @override
  String get dataSectionAstronomy => '天文';

  @override
  String get homeRainTrendLightSustained => '未來 1 小時會有持續小雨';

  @override
  String get commonError => '發生錯誤';

  @override
  String get moonPhaseWaningCrescent => '殘月';

  @override
  String get meshtasticPower => '電力';

  @override
  String get mapTimelineNow => '現在';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => '報告頁面';

  @override
  String get trendRange7d => '7 天';

  @override
  String typhoonWarningAreas(String areas) {
    return '警戒區域：$areas';
  }

  @override
  String get rainIntervalSection => '統計時間';

  @override
  String get notifyTitle => '通知';

  @override
  String get meshtasticTxPower => '發射功率';

  @override
  String get restroomCategoryLabel => '類別';

  @override
  String get sponsorRestoring => '正在恢復購買…';

  @override
  String get sponsorIntro =>
      'DPIP 致力於提供即時防災資訊，沒有廣告或其他營利模式。您的支援能幫助我們維持伺服器運作並持續開發。';

  @override
  String get typhoonLabelStormAvg => '十級風平均暴風半徑';

  @override
  String get restroomCategoryCommercial => '商業營業場所';

  @override
  String get aedRegion => '縣市區域';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return '預計 $minutes 分鐘後停止下小雨';
  }

  @override
  String get reportDetailInfo => '詳細資訊';

  @override
  String get mapNavWind => '風向';

  @override
  String get windForecastOverlayMenuTooltip => '風場預報圖層選項';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute分';
  }

  @override
  String get rainInterval6h => '6 時';

  @override
  String get restroomTypeUnspecified => '未設定';

  @override
  String get typhoonOverlayProbabilityHint => '會隱藏預測圓錐';

  @override
  String get mapLayerSatelliteGlobalOutline => '國界';

  @override
  String get mapNavTemperature => '溫度';

  @override
  String get typhoonLegendForecastPoint => '預測點';

  @override
  String get reportListYesterday => '昨天';

  @override
  String get moreSectionLinks => '相關連結';

  @override
  String get feedOffline => '連線中斷';

  @override
  String freshnessSavedCopy(String age) {
    return '無法連線・顯示 $age前的資料';
  }

  @override
  String get freshnessSavedCopyUnknownAge => '無法連線・顯示先前儲存的資料';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分鐘',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小時',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => '重播中';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '顯示';

  @override
  String get rainInterval3d => '3 日';

  @override
  String get defaultMapLayerSubtitle => '開啟地圖分頁時顯示此圖層，底部導覽列圖示與文字會一併更新。';

  @override
  String get aedDescription => '備註';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '雷達回波（對齊颱風報文時間）';

  @override
  String get onboardingPermLocationDesc => '依你所在位置推送在地警報。';

  @override
  String get mapLayerSatelliteB16 => 'ひまわり 二氧化碳(B16)';

  @override
  String get homeActiveEventsEmpty => '目前沒有生效中的事件';

  @override
  String get typhoonLabelPosition => '中心位置';

  @override
  String get weatherRankingBy => '依';

  @override
  String get typhoonIntensityMild => '輕度颱風';

  @override
  String get windForecastGlobalOutlineHint => '各國國界外框';

  @override
  String get rainInterval1h => '1 時';

  @override
  String get eewLocalIntensity => '所在地預估';

  @override
  String get mapLayerRadar => '雷達合成回波圖';

  @override
  String get restroomCategoryReligious => '宗教禮儀場所';

  @override
  String get meshtasticRole => '角色';

  @override
  String get mapLayerSatelliteCloudCloudy => '有雲';

  @override
  String get skyTimeSunrise => '日出';

  @override
  String get meshtasticJumpToLatest => '跳到最新';

  @override
  String get meshtasticNoMessages => '尚無訊息';

  @override
  String get onboardingPermNotifyDesc => '在地震、天氣與災害發生時,即時傳遞警報通知。';

  @override
  String get radarTownOutline => '鄉鎮界線';

  @override
  String get mapLayerStyleSection => '顯示樣式';

  @override
  String get disasterMapOverlayMenuTooltip => '防災地圖圖層';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => '近期聽到';

  @override
  String get typhoonLabelSw => '西南側';

  @override
  String typhoonForecastLead(String hours) {
    return '預測 +$hours 小時';
  }

  @override
  String get changelogTypeStable => '正式版';

  @override
  String get mapLayerSatelliteTransparentClear => '晴空 = 透明,顯示底圖';

  @override
  String get mapOverlaySectionReference => '參考圖層';

  @override
  String get mapLayerSatelliteB02 => 'ひまわり 可見光-綠(B02)';

  @override
  String get weatherRankingEmpty => '目前沒有可排序的觀測';

  @override
  String get notifySectionOther => '其他';

  @override
  String get weatherRankingCurrent => '當下';

  @override
  String get weatherRankingLatest => '最新';

  @override
  String get weatherRankingPickTime => '選擇資料時間';

  @override
  String get weatherRankingRainMissingAt => '此時間沒有雨量資料';

  @override
  String weatherRankingMeta(String time, int count) {
    return '資料時間：$time\n共 $count 觀測點';
  }

  @override
  String get onboardingTermsAgree => '我已閱讀並同意服務條款';

  @override
  String get mapLayerSatelliteTransparentNoVegetation => '< 0.1 = 透明(無植被)';

  @override
  String get notifyOptLocalIntensity4 => '所在地震度4以上';

  @override
  String get eewArrived => '已抵達';

  @override
  String get meshtasticNoDevices => '找不到 Meshtastic 裝置';

  @override
  String get mapLayerCategoryLife => '生活';

  @override
  String get reportFilterSortIntensity => '震度';

  @override
  String get meshtasticStateDisconnected => '未連線';

  @override
  String get typhoonIntensityIntense => '強烈颱風';

  @override
  String get mapLayerOrderTitle => '調整圖層順序';

  @override
  String get mapLayerShow => '顯示圖層';

  @override
  String get mapLayerHide => '隱藏圖層';

  @override
  String get mapLayerShowAll => '全部顯示';

  @override
  String get mapLayerHideAll => '全部隱藏';

  @override
  String get dpmYes => '是';

  @override
  String get meshtasticNoHistory => '歷史紀錄還不夠';

  @override
  String get reportDetailLocalIntensityUnavailable => '沒有震度訊息';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => '深度';

  @override
  String get onboardingScrollHint => '往下捲動以繼續';

  @override
  String get mapNavQpesums => '預報';

  @override
  String get notifyAdvisory => '天氣警特報';

  @override
  String get reportFilterReset => '重設';

  @override
  String get mapLayerSatelliteMndwi => 'ひまわり 改良水體指數';

  @override
  String get typhoonOverlaySectionStorm => '暴風圈';

  @override
  String get moonPhaseFull => '滿月';

  @override
  String meshtasticBinaryPayload(String size) {
    return '二進位內容 · $size';
  }

  @override
  String get moonPhaseWaningGibbous => '虧凸月';

  @override
  String get replayEewWaiting => '目前重播時間尚無速報資料';

  @override
  String get replayEewRetrying => '速報資料載入失敗，正在重試';

  @override
  String get replayEewUnavailable => '速報資料暫時無法取得';

  @override
  String get replayEewNone => '此次重播未偵測到速報資料';

  @override
  String get replayEewNoneDetail => '已取樣事件開始、中段與結束';

  @override
  String get reportFilterIntensityInfoModernTitle => '新制（2020 起）';

  @override
  String typhoonDataTime(String time) {
    return '資料時間\n$time';
  }

  @override
  String get restroomTypeAccessible => '無障礙廁所';

  @override
  String get moreSectionAbout => '關於';

  @override
  String get meshtasticSelectDevice => '選擇裝置';

  @override
  String get onboardingIntroBody =>
      'DPIP 是與你並肩的防災夥伴,整合強震即時警報、地震報告、天氣與各類災害資訊,在關鍵時刻即時通知你。\n\n• 地震:強震即時警報、震度速報與地震報告\n• 天氣:雷雨即時訊息、天氣警特報\n• 海嘯與防災資訊\n\n接下來,我們會請你閱讀服務條款,並授權幾項讓 DPIP 能即時守護你的權限。';

  @override
  String get shelterCapacityLabel => '收容人數';

  @override
  String get reportShareTitle => '地震分享圖';

  @override
  String get reportSharePreview => '地震分享圖預覽';

  @override
  String get reportSharePreviewUpdating => '地震分享圖預覽更新中';

  @override
  String get reportShareFormat => '格式';

  @override
  String get reportShareStoryFormat => '限時動態';

  @override
  String get reportSharePostFormat => '社群貼文';

  @override
  String get reportShareLandscapeFormat => '橫式圖片';

  @override
  String get reportShareMapMode => '地圖';

  @override
  String get reportShareTheme => '外觀';

  @override
  String get reportShareFollowApp => '跟隨 App';

  @override
  String get reportShareNoMap => '無地圖';

  @override
  String get reportShareCluster => '群集';

  @override
  String get reportShareStations => '測站';

  @override
  String get reportShareTowns => '鄉鎮';

  @override
  String get reportDetailImageSaveSettingsRequired => '請在設定中允許取用照片，再試一次儲存。';

  @override
  String get reportDetailImageSaveRestricted => '這部裝置限制了相簿取用權限。';

  @override
  String get reportDetailImageSaveUnavailable => '這部裝置不支援儲存到相簿。';

  @override
  String get reportShareInstagram => 'Instagram 限時動態';

  @override
  String get reportShareInstagramAccessibility => '分享到 Instagram 限時動態';

  @override
  String get reportShareInstagramUnavailable => '這部裝置目前無法使用 Instagram 限時動態。';

  @override
  String get reportShareInstagramOpened => '已開啟 Instagram。請在限時動態編輯器確認圖片。';

  @override
  String get reportShareInstagramLaunchFailed => '無法開啟 Instagram 限時動態，請重試。';

  @override
  String get reportShareOtherMethods => '其他分享方式';

  @override
  String get reportShareExporting => '正在匯出圖片';

  @override
  String get reportShareSend => '分享';

  @override
  String get reportShareCopy => '複製';

  @override
  String get reportShareSave => '儲存';

  @override
  String get reportShareCopied => '已複製圖片';

  @override
  String get reportShareCopyFailed => '無法複製圖片';

  @override
  String get reportShareUnsupportedLanguage => '地震分享圖目前僅支援繁體中文（臺灣）。';

  @override
  String get reportShareUnsupportedReport => '這份地震報告缺少可驗證的資料，無法產生分享圖。';

  @override
  String get reportShareRendererUnavailable => '此版本無法載入地震分享圖的原生函式庫。';

  @override
  String get reportShareRendererIncompatible => '原生函式庫不支援此格式。';

  @override
  String get reportShareCoverageTitle => '超出地圖支援範圍';

  @override
  String get reportShareCoverageMessage => '此地震報告的地圖範圍超出目前支援區域，你仍可使用資訊卡分享地震資訊。';

  @override
  String get reportShareSwitchToInformationCard => '切換至 4:5 資訊卡';

  @override
  String get reportShareTimeout => '產生分享圖逾時，請重試。';

  @override
  String get reportShareRenderFailed => '無法產生地震分享圖，請重試。';

  @override
  String get reportShareExportFailed => '無法開啟系統分享，請重試。';

  @override
  String get reportDetailImage => '地震報告圖';

  @override
  String get reportDetailIntensityMap => '等震度圖';

  @override
  String get reportDetailPgaMap => '最大地動加速度圖';

  @override
  String get reportDetailPgvMap => '最大地動速度圖';

  @override
  String get reportDetailIntensityMapUnavailable => '等震度圖尚未提供';

  @override
  String get reportDetailPgaMapUnavailable => '最大地動加速度圖尚未提供';

  @override
  String get reportDetailPgvMapUnavailable => '最大地動速度圖尚未提供';

  @override
  String get reportDetailImageLoadFailed => '圖片載入失敗，請重試';

  @override
  String get reportDetailImageRetry => '重試';

  @override
  String get meshtasticStateConfiguring => '設定中…';

  @override
  String get typhoonLabelGaleAvg => '七級風平均暴風半徑';

  @override
  String get onboardingPermNotify => '通知';

  @override
  String get meshtasticClearMessages => '清除訊息';

  @override
  String get meshtasticNotifyMessages => '新訊息通知';

  @override
  String get defaultMapLayerSettings => '地圖預設圖層';

  @override
  String get mapRecenterTaiwanTitle => '台灣置中';

  @override
  String get mapRecenterTaiwanSubtitle => '每次進入地圖都拉回整個台灣';

  @override
  String get eewSourceSettings => '地震速報來源';

  @override
  String get eewSourceSubtitle => '選擇要顯示哪些單位發布的地震速報。';

  @override
  String get eewSourceAll => '所有來源';

  @override
  String get eewSourceAllDescription => '顯示所有機構發布的地震速報。';

  @override
  String get eewSourceCwaOnly => '僅中央氣象署';

  @override
  String get eewSourceCwaOnlyDescription => '只顯示中央氣象署發布的地震速報。';

  @override
  String get moreSectionNotify => '通知';

  @override
  String get notifyUnavailable => '推播尚未就緒，請稍後再試。';

  @override
  String get mapLayerOrderReset => '回復預設順序';

  @override
  String get weatherRankingMergeCounty => '縣市';

  @override
  String get moreSectionApp => '取得 App';

  @override
  String get moreSectionBeta => '測試版';

  @override
  String get moreAndroidBeta => 'Android 測試版';

  @override
  String get moreTestFlight => 'iOS 測試版（TestFlight）';

  @override
  String get moreSectionPartners => '合作夥伴';

  @override
  String get morePartnersNote => '依合作時間先後排列。感謝這些個人與公司對防災的貢獻，他們讓 DPIP 成為可能。';

  @override
  String get morePartnerGeoscience => '巨科資訊有限公司';

  @override
  String get morePartnerTwds => '台灣數位串流有限公司';

  @override
  String get morePartnerThinktron => '興創知能股份有限公司';

  @override
  String get morePartnerJimsun => '阿良的嵌入式系統技術學習區';

  @override
  String get reportFilterIntensityInfoLegacyBody => '震度僅 0–7，沒有 5弱／5強／6弱／6強。';

  @override
  String get mapLayerSatelliteSst => 'ひまわり 海表溫度';

  @override
  String get qpesumsOverlayMenuTooltip => '定量降水預報圖層選項';

  @override
  String get mapTimelineFuture => '未來';

  @override
  String get typhoonLegendCircleAvg => '平均圓';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth 公里';
  }

  @override
  String get typhoonLabelSe => '東南側';

  @override
  String get radarTownOutlineHint => '較細的分區';

  @override
  String eewCountdown(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get typhoonLabelGust => '瞬間最大陣風';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => '使用條款';

  @override
  String get restroomTypeGenderNeutral => '性別友善廁所';

  @override
  String get notifyThunderstorm => '雷雨即時訊息';

  @override
  String get skyTimeGolden => '黃金時刻';

  @override
  String get moonAge => '月齡';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => '選擇鄉鎮後可查看預報';

  @override
  String get mapLayers => '圖層';

  @override
  String get mapImmersive => '沉浸式地圖';

  @override
  String get mapImmersiveExit => '結束沉浸式';

  @override
  String get meshtasticHardware => '硬體';

  @override
  String get languageSettings => '語言設定';

  @override
  String get language => '語言';

  @override
  String homeForecastFeelsLike(String temp) {
    return '體感 $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => '對齊報文時間';

  @override
  String get skyTimeDawn => '黎明';

  @override
  String get skyTimeAfternoon => '下午';

  @override
  String get meshtasticLastHeard => '最後聽到';

  @override
  String get typhoonWarningTitle => '颱風警報';

  @override
  String get moreSourceCode => '原始碼';

  @override
  String get mapLayerCategoryWeather => '氣象觀測';

  @override
  String get mapLayerSatelliteB09 => 'ひまわり 中層水氣(B09)';

  @override
  String get windForecastTownOutlineHint => '更細的網格';

  @override
  String get mapLayerSatelliteCloudmask => 'ひまわり 雲遮罩';

  @override
  String get mapAppCopyCoordinates => '複製座標';

  @override
  String get reportFilterIntensityInfoIntro =>
      '中央氣象署自 2020 年 1 月 1 日（臺北時間）起改用新制震度。';

  @override
  String get mapNavEarthquake => '地震';

  @override
  String get restroomGradeAverage => '普通級';

  @override
  String get mapLayerSatelliteBtdCo2 => 'ひまわり 卷雲/雲高';

  @override
  String get onboardingPermBackgroundDesc => '選擇「一律允許」,關閉 App 也能推送在地警報。';

  @override
  String get mapTimelineForecast => '預報';

  @override
  String get restroomTypeLabel => '廁所類型';

  @override
  String get navEarthquake => '地震';

  @override
  String get typhoonOverlayStormL10Tooltip => '十級暴風圈＋平均圓（黃色）';

  @override
  String get moonPhaseWaxingGibbous => '盈凸月';

  @override
  String get reportDetailTitle => '地震報告';

  @override
  String get moreTremReport => 'TREM 檢知報告';

  @override
  String weatherDataTime(String station, String time) {
    return '$station ∙ 資料時間 $time';
  }

  @override
  String get meshtasticNoNodes => '尚未聽到任何節點';

  @override
  String get meshtasticViaMqtt => '經 MQTT（網際網路）';

  @override
  String get radarCountyOutline => '縣市界線';

  @override
  String get commonClose => '關閉';

  @override
  String get restroomGradeLabel => '等級';

  @override
  String get rainIntervalNow => '今日';

  @override
  String get changelogCurrentVersion => '目前版本';

  @override
  String get typhoonLabelPressure => '中心氣壓';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '放大時顯示預測點詳細卡片';

  @override
  String get aedOpenRemark => '開放時間備註';

  @override
  String get onboardingPermsBody => '為了在災害發生的第一時間通知你,請授權以下權限。你隨時可以在系統設定中變更。';

  @override
  String get typhoonOverlaySectionWeather => '天氣底圖';

  @override
  String get notifyOptWeatherLocal => '接收所在地';

  @override
  String get mapNavRain => '雨量';

  @override
  String get moonDays => '天';

  @override
  String mapLegendUnit(String unit) {
    return '單位：$unit';
  }

  @override
  String get weatherModeClear => '晴天';

  @override
  String get meshtasticRadio => '電台';

  @override
  String get commonEmpty => '沒有資料';

  @override
  String get mapLayerSatelliteB01 => 'ひまわり 可見光-藍(B01)';

  @override
  String get meshtasticExternalPower => '外部供電';

  @override
  String get moonPhaseLastQuarter => '下弦月';

  @override
  String get reportFilterOrderAsc => '升序';

  @override
  String get reportFilterApply => '套用';

  @override
  String get reportDetailImageUnavailable => '報告圖尚未提供';

  @override
  String get reportDetailImageSave => '儲存圖片';

  @override
  String get reportDetailImageSaved => '已儲存到相簿';

  @override
  String get reportDetailImageSaveFailed => '儲存圖片失敗';

  @override
  String get reportDetailImageSavePermissionDenied => '需要相簿權限才能儲存圖片';

  @override
  String get reportDetailReplay => '重播';

  @override
  String get mapLayerRestroom => '公廁';

  @override
  String get restroomCategoryWelfare => '社福機構、集會場所';

  @override
  String get restroomGradeExcellent => '特優級';

  @override
  String get meshtasticLastSent => '最近送出';

  @override
  String get meshtasticName => '名稱';

  @override
  String get meshtasticScan => '掃描';

  @override
  String get mapLayerCategoryForecast => '數值預報';

  @override
  String get meshtasticChannelFailed => '無法設定 DPIP 頻道';

  @override
  String get themeSystem => '跟隨系統';

  @override
  String get mapLayerSatelliteNdvi => 'ひまわり 植生指數';

  @override
  String get typhoonLegendForecast => '預測路徑';

  @override
  String typhoonValueHpa(String n) {
    return '$n 百帕';
  }

  @override
  String get weatherPrecipitation => '降水量';

  @override
  String get moonNextFullMoon => '下次滿月';

  @override
  String get dpmSheetEmpty => '點選地圖上的標記查看詳情';

  @override
  String get onboardingSkipLeave => '仍要略過';

  @override
  String get aedPlaceDesc => '放置位置說明';

  @override
  String get onboardingSkipTitle => '尚未完成授權';

  @override
  String get restroomTypeFamily => '親子廁所';

  @override
  String typhoonValueKm(String n) {
    return '$n 公里';
  }

  @override
  String get onboardingPermBattery => '省電白名單';

  @override
  String get typhoonLabelNw => '西北側';

  @override
  String get moonPhaseWaxingCrescent => '眉月';

  @override
  String get restroomCategoryLeisure => '休閒娛樂場所';

  @override
  String get mapLayerTemperature => '溫度';

  @override
  String get aedCategory => '場所分類';

  @override
  String get meshtasticChannels => '頻道';

  @override
  String get monitorSpectrogramHint => '有地震？使用頻譜圖查看';

  @override
  String get monitorWaiting => '等待資料…';

  @override
  String get typhoonOverlayForecastCallouts => '預測點資訊';

  @override
  String get reportDetailEpicenter => '震央座標';

  @override
  String get meshtasticVoltage => '電壓';

  @override
  String get mapLayerMeshtasticSubtitle => '電台聽到過的 LoRa 網狀網路節點';

  @override
  String get mapLayerWind => '風向';

  @override
  String get reportDetailMagnitude => '地震規模';

  @override
  String get reportDetailAreaIntensity => '各地震度';

  @override
  String get rainInterval12h => '12 時';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => '強震監視器';

  @override
  String get onboardingStart => '開始使用';

  @override
  String sponsorPerMonth(String price) {
    return '$price / 月';
  }

  @override
  String get mapLayerPressure => '氣壓';

  @override
  String get mapLayerSatelliteB04 => 'ひまわり 近紅外(B04)';

  @override
  String get mapLayerSatelliteTransparentZero => '零差值 = 透明(無訊號)';

  @override
  String get shelterIndoorLabel => '室內收容';

  @override
  String get notifyOptOff => '關閉';

  @override
  String get reportFilterSortTime => '時間';

  @override
  String get mapLayerSatelliteCloudProbablyClear => '可能晴空';

  @override
  String get weatherModeThunderstorm => '雷雨';

  @override
  String get homeViewOnMap => '前往地圖察看';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '舊制（2020 以前）';

  @override
  String get typhoonLabelSpeed => '過去移動時速';

  @override
  String mapAppOpenFailed(String app) {
    return '無法開啟 $app';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB 合成(JMA 配方)';

  @override
  String get meshtasticReceived => '已接收';

  @override
  String get weatherRankingExtremeLow => '今日最低';

  @override
  String get mapLayerSatelliteB10 => 'ひまわり 低層水氣(B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => '可能有雲';

  @override
  String get mapLayerSatelliteTransparentNoWater => '≤ 0 = 透明(無水體)';

  @override
  String get shelterCategoryLabel => '適用災害';

  @override
  String get meshtasticStateConnecting => '連線中…';

  @override
  String get moonTitle => '月亮';

  @override
  String get weatherRankingGust => '陣風';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => '伺服器狀態';

  @override
  String get notifySectionWeather => '天氣';

  @override
  String get meshtasticPreset => '調變預設';

  @override
  String get dataSectionSeismic => '地震';

  @override
  String get changelogBodyEmpty => '此版本沒有說明。';

  @override
  String get changelogOpenOnGitHub => '在 GitHub 查看';

  @override
  String get radarGlobalOutline => '國界';

  @override
  String get notifyEew => '緊急地震速報';

  @override
  String get regionNationwide => '全國';

  @override
  String get regionCurrent => '所在地';

  @override
  String get meshtasticNotConnected => '尚未連線至裝置';

  @override
  String get weatherModeSnow => '下雪';

  @override
  String get mapLayerMeshtastic => 'Meshtastic 節點';

  @override
  String get moreDeveloper => '除錯資訊';

  @override
  String get mapLayerSatelliteB14 => 'ひまわり 長波紅外線(B14)';

  @override
  String get meshtasticChannelUse => '頻道使用率';

  @override
  String get mapNavLightning => '閃電';

  @override
  String get homeForecastEmpty => '目前沒有預報資料';

  @override
  String get sponsorOneTime => '單次支援';

  @override
  String get mapLayerSatelliteBtdSplit => 'ひまわり 分割視窗';

  @override
  String get onboardingPermBackground => '背景定位';

  @override
  String get aedEmergencyPhone => '緊急聯絡電話';

  @override
  String get dpmOpenInMaps => '開啟地圖';

  @override
  String get meshtasticNotifyNodes => '新節點通知';

  @override
  String get onboardingPermCriticalDesc => '讓危及生命的強震即時警報,即使在靜音或勿擾模式下也能發出聲響。';

  @override
  String get mapLayerSatelliteTransparentWarm => '晴空(暖端) = 透明,顯示底圖';

  @override
  String get meshtasticSent => '已送出';

  @override
  String get homeForecastTitle => '24小時預報';

  @override
  String get typhoonLegendWarningAreas => '警報區域';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '已隱藏 $count 個';
  }

  @override
  String get notifyOptLocalIntensity1 => '所在地震度1以上';

  @override
  String get mapTimelinePast => '歷史';

  @override
  String get restroomTypeFemale => '女廁所';

  @override
  String get reportListToday => '今天';

  @override
  String get meshtasticTapNode => '點選節點查看詳細資訊';

  @override
  String get commonLoading => '載入中…';

  @override
  String get typhoonIntensityModerate => '中度颱風';

  @override
  String get mapLayerSatelliteAsh => 'ひまわり 火山灰';

  @override
  String get rainInterval3h => '3 時';

  @override
  String get mapLayerCategorySatellite => '衛星';

  @override
  String get meshtasticChannelReady => 'DPIP 頻道已就緒';

  @override
  String get mapLayerSatelliteNightmicrophysics => 'ひまわり 夜間微物理';

  @override
  String get typhoonIntensityTd => '熱帶性低氣壓';

  @override
  String get reportFilterDate => '日期';

  @override
  String get sponsorRestoreUnavailable => '無法連線至商店，請稍後再試';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '尚未新增常用地區';

  @override
  String get onboardingPermBatteryDesc => '允許 DPIP 在背景持續運作,避免警報延遲或漏收。';

  @override
  String get mapNavDisaster => '防災';

  @override
  String get radarScanRangeSubtitle => '標示四座雷達實際觀測到的範圍。';

  @override
  String get aedHoursSunday => '週日開放時間';

  @override
  String get reportDetailOriginTime => '發震時間';

  @override
  String get trendNoData => '沒有趨勢資料';

  @override
  String get onboardingPermLocation => '定位';

  @override
  String get moreDiscord => 'Discord 社群';

  @override
  String get mapNavPressure => '氣壓';

  @override
  String get mapLayerSatelliteB13 => 'ひまわり 紅外線(B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => '目前沒有更新日誌';

  @override
  String get reportFilterDateStartNote => '開始日：當日 00:00（臺北時間）';

  @override
  String get eewTitle => '地震速報';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '已選 $count/$max';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'ひまわり 二氧化硫/雲相';

  @override
  String get meshtasticStateError => '錯誤';

  @override
  String get weatherModeOvercast => '陰天';

  @override
  String get reportDetailDepth => '震源深度';

  @override
  String get typhoonOverlayWarningTooltip => '標示警報區域縣市';

  @override
  String get reportFilterDatePick => '選擇日期';

  @override
  String get onboardingSkipStay => '返回授權';

  @override
  String get commonFetchFailed => '無法獲取資料,請稍後重試';

  @override
  String get shelterOutdoorLabel => '室外收容';

  @override
  String get meshtasticStateConnected => '已連線';

  @override
  String get mapNavRadar => '雷達';

  @override
  String get mapLayerSatelliteCloudClear => '晴空';

  @override
  String eewSummary(String magnitude, String depth) {
    return '規模 $magnitude・深度 $depth 公里';
  }

  @override
  String get locationBannerPermission => '尚未授權定位,無法針對你的所在地推送警報。';

  @override
  String get typhoonOverlayWeatherNoneTooltip => '不疊雷達或紅外線';

  @override
  String get radarCountyOutlineHint => '畫在回波之上';

  @override
  String get windForecastCountyOutlineHint => '繪製於風場之上';

  @override
  String get homeRainTrendTitle => '近 1 小時降水趨勢';

  @override
  String get moonPhaseFirstQuarter => '上弦月';

  @override
  String get mapLayerCategoryTyphoon => '颱風';

  @override
  String get meshtasticUtilization => '空中工時（24 小時）';

  @override
  String get restroomTypeMixed => '混合廁所';

  @override
  String get restroomGradeGood => '優等級';

  @override
  String get notifyTsunami => '海嘯資訊';

  @override
  String get navData => '資料';

  @override
  String get mapLayerSatelliteBtdWvirw => 'ひまわり 過衝雲頂';

  @override
  String get meshtasticReadingAge => '數值時間';

  @override
  String get mapAppCallFailed => '此裝置無法撥打電話';

  @override
  String get reportFilterAny => '不限';

  @override
  String get weatherRankingMergeTo => '合併至';

  @override
  String get notifyIntensity => '震度速報';

  @override
  String get rainIntervalMenu => '累積時段';

  @override
  String get reportDetailLocalFelt => '小區域有感地震';

  @override
  String get meshtasticDevice => '裝置';

  @override
  String get onboardingGrant => '授權';

  @override
  String get weatherModeRain => '雨天';

  @override
  String get shelterVulnerableOkLabel => '適合避難弱者安置';

  @override
  String get stationSheetEmpty => '點選任一測站查看觀測值';

  @override
  String get typhoonLegendProbability => '侵襲機率';

  @override
  String get reportFilterMagnitude => '規模';

  @override
  String get skyTimeMorning => '上午';

  @override
  String get experimentalFeatures => '實驗性功能';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '再點 $count 下，即可在「實驗性功能」顯示隱藏選項',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '已在「實驗性功能」顯示隱藏選項';

  @override
  String get experimentalUnlockAlready => '「實驗性功能」已顯示隱藏選項';

  @override
  String get onboardingTermsBody =>
      '使用 DPIP 前,請詳閱以下注意事項:\n\n• 任何資訊應以中央氣象署發布之內容為準。\n\n• 根據網路狀態、伺服器狀態、應用程式狀態、上游資料來源狀態等,有收不到資訊的可能性,我們會盡力避免此類情況,但不保證一定不會發生。\n\n• 強烈搖晃有機率比通知早抵達使用者所在地。\n\n• 地震速報為快速計算之結果,可能存在較大誤差,應理解並謹慎使用。\n\n• 任何不被官方所認可的行為均有可能承擔法律風險,請務必遵守相關規範。\n\n此外,為提供在地化警報,本服務會在前景及背景蒐集並上傳您的概略位置與裝置推播識別碼,僅用於決定應向您推送之警報。\n\n點選下方「同意並繼續」即表示您已閱讀、理解並同意上述事項。';

  @override
  String get reportFilterTitle => '篩選';

  @override
  String get onboardingPermCritical => '重大通知';

  @override
  String get onboardingPermUrgentAndroid => '勿擾模式下的重大通知';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '依需求選擇可在勿擾模式期間發出的重大通知。靜音、音量及目前模式仍會影響聲音。';

  @override
  String get permissionGuideUrgentAndroid => '請在頻道設定中選擇是否允許此通知打斷勿擾模式，再返回 DPIP。';

  @override
  String get urgentNotificationBypassesDnd => '勿擾模式期間仍允許通知';

  @override
  String get urgentNotificationFollowsDnd => '遵循勿擾模式';

  @override
  String trendCumulativeTotal(String total) {
    return '累計 $total mm';
  }

  @override
  String get languageName => '繁體中文(臺灣)';

  @override
  String get reportListEmptyFiltered => '沒有符合條件的地震報告';

  @override
  String get meshtasticExcludeMqtt => '隱藏 MQTT 節點';

  @override
  String get mapNavTyphoon => '颱風';

  @override
  String get weatherModeSand => '沙塵';

  @override
  String get notifyReport => '地震報告';

  @override
  String get mapAppCoordinatesCopied => '已複製座標';

  @override
  String get skyTimeNight => '夜晚';

  @override
  String get sponsorRecommended => '推薦';

  @override
  String get mapLayerSatelliteB15 => 'ひまわり 長波紅外線(B15)';

  @override
  String get weatherRankingWind => '風速';

  @override
  String get feedStale => '資料可能已過期';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · $level 級';
  }

  @override
  String get navHome => '首頁';

  @override
  String get meshtasticRegionLabel => '地區';

  @override
  String get mapLayerSatelliteCloudtop => 'ひまわり 雲頂溫度';

  @override
  String get moonTimelineCaption => '月相';

  @override
  String get openSourceLicenses => '引用套件';

  @override
  String get reportFilterSortDepth => '深度';

  @override
  String mapTimelineDataTime(String time) {
    return '資料時間 $time';
  }

  @override
  String get mapTimelineSemanticsLabel => '時間軸';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time，$date';
  }

  @override
  String get radarScanRange => '顯示掃描範圍';

  @override
  String get meshtasticHopLimit => '跳數上限';

  @override
  String get weatherRankingExtremeHigh => '今日最高';

  @override
  String get sponsorPrivacy => '隱私權政策';

  @override
  String get reportDetailLocalIntensity => '所在地的震度';

  @override
  String get mapLayerSatelliteNaturalcolor => 'ひまわり 自然色';

  @override
  String get meshtasticAirtime => '發射佔空比';

  @override
  String shelterCapacityValue(int n) {
    return '$n 人';
  }

  @override
  String lightningLegendCc(int minutes) {
    return '雲間 · $minutes 分內';
  }

  @override
  String get meshtasticSendHint => '要廣播的訊息';

  @override
  String monitorDelay(String value) {
    return '延遲 $value ms';
  }

  @override
  String get dpmNo => '否';

  @override
  String get mapLayerSatelliteB08 => 'ひまわり 上層水氣(B08)';

  @override
  String get meshtasticReconnecting => '重新連線中…';

  @override
  String get radarTownOutlineSubtitle => '讓鄉鎮界線在雷達回波下仍然清楚。';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip => '紅外線（對齊颱風報文時間）';

  @override
  String get radarScanRangeHint => '框外空白代表未觀測';

  @override
  String typhoonPickerTd(String no) {
    return '熱帶性低氣壓 TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'ひまわり 水氣';

  @override
  String get regionAddButton => '新增地區';

  @override
  String get regionSearchHint => '搜尋縣市或鄉鎮市區';

  @override
  String get regionSearchEmpty => '找不到符合的縣市或鄉鎮市區';

  @override
  String get regionSearchTownHint => '搜尋鄉鎮市區';

  @override
  String get regionSearchTownEmpty => '找不到符合的鄉鎮市區';

  @override
  String get regionSearchTownsHeader => '鄉鎮市區';

  @override
  String get displaySettings => '顯示設定';

  @override
  String get restroomGradePoor => '不合格';

  @override
  String get restroomCategoryTourist => '觀光地區及風景區';

  @override
  String get locationBannerServiceOff => '定位服務已關閉,無法針對你的所在地推送警報。';

  @override
  String get mapLayerStyleTooltip => '顯示樣式';

  @override
  String lightningLegendCg(int minutes) {
    return '對地 · $minutes 分內';
  }

  @override
  String get skyTimeAuto => '自動';

  @override
  String get appLogs => 'App 日誌';

  @override
  String get feedConnecting => '連線中…';

  @override
  String get notifyBannerDisabled => '通知已關閉,將收不到災害警報。';

  @override
  String get weatherHumidity => '濕度';

  @override
  String typhoonValueMs(String n) {
    return '每秒 $n 公尺';
  }

  @override
  String homeForecastHumidity(String value) {
    return '濕度 $value%';
  }

  @override
  String get meshtasticBusyBody =>
      '請先在另一個 Meshtastic App 中斷線。兩個 App 同時連同一台裝置會互相搶走訊息，導致部分訊息遺失。';

  @override
  String get meshtasticChannelNoSlot => '沒有可用的頻道空位 — 請先在裝置上空出一個';

  @override
  String get restroomCategoryTransport => '交通';

  @override
  String get meshtasticBattery => '電量';

  @override
  String get meshtasticDistance => '距離';

  @override
  String get meshtasticSnrTrend => '訊號趨勢 (SNR)';

  @override
  String get meshtasticBatteryTrend => '電量趨勢';

  @override
  String get typhoonOverlayMenuTooltip => '颱風圖層選項';

  @override
  String get mapLayerSatelliteBtdOzone => 'ひまわり 對流層頂';

  @override
  String meshtasticRegionMismatch(String region) {
    return '裝置地區為 $region — DPIP 需要 TW';
  }

  @override
  String get notifySectionEarthquake => '地震';

  @override
  String get mapLayerDisasterMap => '防災地圖';

  @override
  String get weatherModeFog => '大霧';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => '氣象廳灰階慣例：溫度越低越白';

  @override
  String get moreAnnouncements => '公告';

  @override
  String get moreTagline => '防災資訊整合平台';

  @override
  String get moreVersionStable => '正式版';

  @override
  String get moreVersionNotes => '本次更新';

  @override
  String get moreVersionNotesHighlightsSubtitle => '這個版本做了哪些改變';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train 重點整理';
  }

  @override
  String get releaseHighlightsTabNormal => '做了哪些改變';

  @override
  String get releaseHighlightsTabAdvanced => '深入技術';

  @override
  String get releaseHighlightsEmpty => '目前沒有內容。';

  @override
  String get releaseHighlightsPrev => '上一頁';

  @override
  String get releaseHighlightsNext => '下一頁';

  @override
  String get releaseHighlightsDone => '完成';

  @override
  String get releaseHighlightsSeeNotes => '查看完整更新日誌';

  @override
  String get moreVersionNotesEmpty => '找不到目前版本的更新日誌';

  @override
  String get reportNotFound => '找不到這份地震報告';

  @override
  String get moreVersionSnapshot => '測試版';

  @override
  String get mapLayerSatelliteTransparentNoData => '無資料(陸地) = 透明';

  @override
  String get restroomCategoryGovernment => '民眾洽公場所';

  @override
  String get typhoonLegendCurrent => '目前中心';

  @override
  String get aedAddress => '地址';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => '測試版';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '震度為 0–4、5弱、5強、6弱、6強、7。篩選滑桿依新制；列表中較早的地震會以舊制標示顯示。';

  @override
  String get typhoonOverlayWeatherNone => '無';

  @override
  String get mapLayerStyleGray => '灰階（JMA）';

  @override
  String get weatherModeAuto => '自動';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto（$mode）';
  }

  @override
  String get typhoonLabelProbCircle => '70%機率圓';

  @override
  String get notifyOptAll => '接收全部';

  @override
  String get displayTheme => '主題';

  @override
  String get mapLayerSatelliteB07 => 'ひまわり 短波紅外(B07)';

  @override
  String get typhoonLabelDirection => '過去移動方向';

  @override
  String get regionManageTitle => '常用地區';

  @override
  String get regionSaveNote =>
      '通知依 GPS 或手動設定的所在地發送，常用地區僅供查看資訊，不影響通知發送。手動所在地請與實際位置保持一致，以免錯過當地通知。';

  @override
  String get typhoonLegendCone => '預測圓錐';

  @override
  String get moreCwaEew => '中央氣象署強震即時警報';

  @override
  String get onboardingPermsTitle => '權限授權';

  @override
  String get mapLayerStyleJma => '雲頂強調（JMA）';

  @override
  String get rainInterval10m => '10 分';

  @override
  String get meshtasticConnectAnyway => '仍要連線';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'ひまわり 近紅外(B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance => '低反射率/夜間 = 透明,顯示底圖';

  @override
  String chartHourLabel(int hour) {
    return '$hour時';
  }

  @override
  String get mapLayerShelter => '避難收容場所';

  @override
  String get typhoonOverlayProbabilityTooltip => '顯示侵襲機率（會隱藏預測圓錐）';

  @override
  String get mapLayerSatelliteNdwi => 'ひまわり 水體指數';

  @override
  String get disasterMapOverlayShelterTooltip => '顯示避難收容場所';

  @override
  String get mapNavHumidity => '濕度';

  @override
  String get reportDetailSortByIntensity => '依震度排序';

  @override
  String get homeRainTrendNoData => '無資料';

  @override
  String get mapLayerCategoryRadar => '雷達';

  @override
  String get meshtasticShortName => '簡稱';

  @override
  String get mapLayerSatelliteAirmass => 'ひまわり 氣團';

  @override
  String get dataSectionWeather => '氣象';

  @override
  String get aedHoursWeekday => '平日開放時間';

  @override
  String get homeActiveEventsTitle => '生效中事件';

  @override
  String get faq => '常見問題';

  @override
  String eewSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get reportFilterSort => '排序方式';

  @override
  String get meshtasticRegionConfirm =>
      '要將這台裝置切換為 TW 地區嗎？裝置會重新啟動並短暫斷線，上面的其他頻道也會一起改變。';

  @override
  String get dataEarthquakeSubtitle => '地震報告';

  @override
  String get typhoonNoActive => '目前無颱風';

  @override
  String get mapLayerSatelliteB11 => 'ひまわり 二氧化硫/雲相(B11)';

  @override
  String get navEvents => '事件';

  @override
  String get onboardingTermsTitle => '服務條款';

  @override
  String get mapOsmOverlay => '詳細地圖';

  @override
  String get mapOsmOverlayHint => '顯示更完整的道路、建物與地名';

  @override
  String get mapOsmDetails => '詳細設定';

  @override
  String get moreDataSources => '資料來源';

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
    return '已啟用 $enabled / 共 $total 個圖層';
  }

  @override
  String get mapOsmSurface => '地表';

  @override
  String get mapOsmParks => '公園';

  @override
  String get mapOsmLandUse => '土地利用';

  @override
  String get mapOsmAirportAreas => '機場區域';

  @override
  String get mapOsmWater => '水域';

  @override
  String get mapOsmRivers => '河川';

  @override
  String get mapOsmBoundaries => '邊界';

  @override
  String get mapOsmBuildings => '建物';

  @override
  String get mapOsmRoads => '道路';

  @override
  String get mapOsmRoadNames => '道路名稱';

  @override
  String get mapOsmWaterNames => '水域名稱';

  @override
  String get mapOsmPeaks => '山峰';

  @override
  String get mapOsmAirportNames => '機場名稱';

  @override
  String get mapOsmPlaceNames => '地名';

  @override
  String get mapOsmPoi => '地標';

  @override
  String get mapOsmHouseNumbers => '門牌號碼';

  @override
  String get mapOsmRestoreAll => '全部恢復';

  @override
  String get mapOsmSectionNatural => '地表與自然';

  @override
  String get mapOsmSectionRoadsAndBuildings => '道路與建物';

  @override
  String get mapOsmSectionLabelsAndPlaces => '地名與標示';

  @override
  String get mapTownLabels => '鄉鎮名稱';

  @override
  String get mapSettingsPanel => '地圖設定面板';

  @override
  String get notifySetFailed => '設定失敗，請稍後再試。';

  @override
  String get meshtasticDisconnect => '斷線';

  @override
  String get meshtasticUndecoded => '無法解密';

  @override
  String get notifyAnnouncement => '公告';

  @override
  String get onboardingIntroTitle => '歡迎使用 DPIP';

  @override
  String get regionCurrentUnavailable => '目前所在地不在服務範圍內';

  @override
  String get languageSystem => '系統預設';

  @override
  String get skyTimeSunset => '日落';

  @override
  String get mapLayerSatelliteDust => 'ひまわり 沙塵';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => '修改';

  @override
  String get weatherDynamicState => '天氣動態狀態';

  @override
  String get moonNow => '現在';

  @override
  String get moonSectionAppearance => '外觀';

  @override
  String get moonSectionRiseSet => '月出月沒';

  @override
  String get moonSectionUpcoming => '接下來';

  @override
  String get moonSectionCalendar => '月曆';

  @override
  String get moonDistance => '距離';

  @override
  String get moonKilometres => '公里';

  @override
  String get moonApparentSize => '視直徑';

  @override
  String get moonRise => '月出';

  @override
  String get moonSet => '月沒';

  @override
  String get moonNextNewMoon => '下次新月';

  @override
  String get moonAlwaysUp => '整日在地平線上';

  @override
  String get moonNoEvent => '當日無';

  @override
  String get sunTitle => '太陽';

  @override
  String get sunSectionDaylight => '日照';

  @override
  String get sunSectionTwilight => '曙暮光';

  @override
  String get sunSectionLight => '光線';

  @override
  String get sunSectionSundial => '日晷';

  @override
  String get sunSectionTerms => '節氣';

  @override
  String get sunRise => '日出';

  @override
  String get sunSet => '日沒';

  @override
  String get sunNoon => '正午';

  @override
  String get sunDayLength => '白晝長度';

  @override
  String get sunTwilightCivil => '民用';

  @override
  String get sunTwilightNautical => '航海';

  @override
  String get sunTwilightAstronomical => '天文';

  @override
  String get sunGoldenHourMorning => '晨間黃金時刻';

  @override
  String get sunGoldenHourEvening => '昏間黃金時刻';

  @override
  String get sunBlueHour => '藍調時刻';

  @override
  String get sunEquationOfTime => '均時差';

  @override
  String get sunMinutes => '分';

  @override
  String get solarTermNext => '下一個節氣';

  @override
  String get planetsTitle => '行星';

  @override
  String get planetsSectionTonight => '此刻';

  @override
  String get planetUp => '地平線上';

  @override
  String get planetDown => '地平線下';

  @override
  String get planetInGlare => '太近太陽';

  @override
  String get planetMagnitude => '亮度';

  @override
  String get planetElongation => '距日距角';

  @override
  String get planetSky => '時段';

  @override
  String get planetEvening => '昏星';

  @override
  String get planetMorning => '晨星';

  @override
  String get planetDistance => '距離';

  @override
  String get planetAu => '天文單位';

  @override
  String get planetAltitude => '仰角';

  @override
  String get planetMercury => '水星';

  @override
  String get planetVenus => '金星';

  @override
  String get planetMars => '火星';

  @override
  String get planetJupiter => '木星';

  @override
  String get planetSaturn => '土星';

  @override
  String get planetUranus => '天王星';

  @override
  String get planetNeptune => '海王星';

  @override
  String get solarTermVernalEquinox => '春分';

  @override
  String get solarTermPureBrightness => '清明';

  @override
  String get solarTermGrainRain => '穀雨';

  @override
  String get solarTermStartOfSummer => '立夏';

  @override
  String get solarTermGrainFull => '小滿';

  @override
  String get solarTermGrainInEar => '芒種';

  @override
  String get solarTermSummerSolstice => '夏至';

  @override
  String get solarTermMinorHeat => '小暑';

  @override
  String get solarTermMajorHeat => '大暑';

  @override
  String get solarTermStartOfAutumn => '立秋';

  @override
  String get solarTermEndOfHeat => '處暑';

  @override
  String get solarTermWhiteDew => '白露';

  @override
  String get solarTermAutumnalEquinox => '秋分';

  @override
  String get solarTermColdDew => '寒露';

  @override
  String get solarTermFrostDescent => '霜降';

  @override
  String get solarTermStartOfWinter => '立冬';

  @override
  String get solarTermMinorSnow => '小雪';

  @override
  String get solarTermMajorSnow => '大雪';

  @override
  String get solarTermWinterSolstice => '冬至';

  @override
  String get solarTermMinorCold => '小寒';

  @override
  String get solarTermMajorCold => '大寒';

  @override
  String get solarTermStartOfSpring => '立春';

  @override
  String get solarTermRainWater => '雨水';

  @override
  String get solarTermAwakeningOfInsects => '驚蟄';

  @override
  String get tonightTitle => '今夜';

  @override
  String get tonightSectionDark => '觀測窗口';

  @override
  String get tonightAstronomicalNight => '天文夜';

  @override
  String get tonightNeverDark => '整夜不全暗';

  @override
  String get tonightDarkWindow => '暗窗';

  @override
  String get tonightMoonAllNight => '月亮整夜在天上';

  @override
  String get tonightDarkTotal => '總暗時';

  @override
  String get tonightMoonlight => '月光';

  @override
  String get tonightSectionShowers => '流星雨';

  @override
  String get tonightRadiantDown => '輻射點不升起';

  @override
  String get tonightPerHour => '顆/時';

  @override
  String get tonightSectionSatellites => '衛星過境';

  @override
  String get tonightSectionTargets => '此刻可觀測目標';

  @override
  String get showerQuadrantids => '象限儀座';

  @override
  String get showerLyrids => '天琴座';

  @override
  String get showerEtaAquariids => '寶瓶座η';

  @override
  String get showerDeltaAquariids => '寶瓶座δ';

  @override
  String get showerPerseids => '英仙座';

  @override
  String get showerOrionids => '獵戶座';

  @override
  String get showerSouthernTaurids => '金牛座南';

  @override
  String get showerLeonids => '獅子座';

  @override
  String get showerGeminids => '雙子座';

  @override
  String get showerUrsids => '小熊座';

  @override
  String get deepSkyOpenCluster => '疏散星團';

  @override
  String get deepSkyGlobularCluster => '球狀星團';

  @override
  String get deepSkySpiralGalaxy => '螺旋星系';

  @override
  String get deepSkyEllipticalGalaxy => '橢圓星系';

  @override
  String get deepSkyIrregularGalaxy => '不規則星系';

  @override
  String get deepSkyPlanetaryNebula => '行星狀星雲';

  @override
  String get deepSkySupernovaRemnant => '超新星遺跡';

  @override
  String get deepSkyEmissionNebula => '發射星雲';

  @override
  String get deepSkyReflectionNebula => '反射星雲';

  @override
  String get deepSkyAsterism => '星群';

  @override
  String get almanacTitle => '曆法';

  @override
  String get almanacSectionToday => '今日';

  @override
  String get almanacGregorian => '西曆';

  @override
  String get almanacLunar => '農曆';

  @override
  String get almanacYear => '歲次';

  @override
  String get almanacMonthLength => '月大小';

  @override
  String get almanacLongMonth => '三十日';

  @override
  String get almanacShortMonth => '二十九日';

  @override
  String get almanacLeapPrefix => '閏';

  @override
  String get almanacSectionLunarEclipses => '月食';

  @override
  String get almanacSectionSolarEclipses => '日食';

  @override
  String get almanacNoSolarEclipse => '範圍內無';

  @override
  String get eclipseTotal => '全食';

  @override
  String get eclipsePartial => '偏食';

  @override
  String get eclipseAnnular => '環食';

  @override
  String get eclipsePenumbral => '半影食';

  @override
  String get zodiacRat => '鼠';

  @override
  String get zodiacOx => '牛';

  @override
  String get zodiacTiger => '虎';

  @override
  String get zodiacRabbit => '兔';

  @override
  String get zodiacDragon => '龍';

  @override
  String get zodiacSnake => '蛇';

  @override
  String get zodiacHorse => '馬';

  @override
  String get zodiacGoat => '羊';

  @override
  String get zodiacMonkey => '猴';

  @override
  String get zodiacRooster => '雞';

  @override
  String get zodiacDog => '狗';

  @override
  String get zodiacPig => '豬';

  @override
  String get tideTitle => '潮汐';

  @override
  String get tideDisclaimer => '僅為天文引潮力，非港口潮汐表。水位請參考氣象署公布之潮汐預報。';

  @override
  String get tideSectionNow => '此刻';

  @override
  String get tidePhase => '週期';

  @override
  String get tideSpring => '大潮';

  @override
  String get tideNeap => '小潮';

  @override
  String get tideMiddling => '中潮';

  @override
  String get tideLunarDistanceFactor => '月球引力';

  @override
  String get tideEquilibrium => '平衡潮高';

  @override
  String get tideMetres => '公尺';

  @override
  String get tidePerigeanSpring => '下次近地點大潮';

  @override
  String get tideSectionTurningPoints => '轉折點';

  @override
  String get tideHigh => '高';

  @override
  String get tideLow => '低';

  @override
  String get skyChartTitle => '星圖';

  @override
  String get skyChartNorth => '北';

  @override
  String get skyChartEast => '東';

  @override
  String get skyChartSouth => '南';

  @override
  String get skyChartWest => '西';

  @override
  String tonightElementAge(int days) {
    return '軌道資料 $days 天前';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leap$month 月 $day 日';
  }

  @override
  String get tonightNoShowers => '目前無流星雨';

  @override
  String get tonightNoPasses => '48 小時內無可見過境';

  @override
  String get tonightSatellitesUnavailable => '無法讀取軌道資料';

  @override
  String get tonightNoTargets => '無足夠高度的目標';

  @override
  String get skyChartUnavailable => '無法讀取星表';

  @override
  String get permissionSettingsTitle => '請到系統設定開啟';

  @override
  String get permissionSettingsHint => '返回 App 後會自動重新檢查。';

  @override
  String get permissionOpenSettings => '前往設定';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」已被拒絕，系統不會再詢問。請到設定中開啟。';
  }

  @override
  String get permissionGuideNotification => '請到系統設定中開啟通知權限。';

  @override
  String get permissionGuideForegroundLocation => '請到系統設定中開啟精確位置權限。';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '請在「$option」中改為「允許所有時間」。';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      '請到系統設定中允許背景執行,避免收到通知時被系統暫停。';

  @override
  String get permissionGuideUnusedPause => '若應用程式被標記為「未使用」,請在系統設定中改為「允許」。';

  @override
  String get permissionGuideUnusedFreeSpace => '若應用程式因暫存空間不足被暫停,請清除暫存後重新開啟。';

  @override
  String get permissionGuideUnusedRevoke => '若應用程式權限被撤銷,請在系統設定中重新授予。';

  @override
  String get permissionGuideUnusedPlayProtect =>
      '若被 Play 保護機制暫停,請到 Google Play 中檢查應用程式狀態。';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '請到「$vendor」的省電設定中,將本應用程式設為「不限制」。';
  }

  @override
  String get permissionLiveActivities => '即時動態';

  @override
  String get permissionLiveActivitiesDesc =>
      '強震即時警報發布期間，在鎖定畫面與動態島持續顯示最新資訊。關閉時仍會照常收到通知。';

  @override
  String get permissionGuideLiveActivities =>
      'iOS 無法直接開到這個開關。接下來會開啟「設定」中的 DPIP 頁面，請在其中開啟「即時動態」。';

  @override
  String get permissionTurnOff => '關閉';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '強震即時警報發布期間，在狀態列與通知欄持續顯示倒數與最新資訊。關閉時仍會照常收到通知。';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS 無法直接開到這個開關。接下來會開啟「設定」中的 DPIP 頁面，請在其中關閉「即時動態」。';

  @override
  String get permissionGuideLiveUpdate =>
      '請在接下來開啟的系統設定頁面中，允許 DPIP 顯示 Live Update。';

  @override
  String get permissionGuideLiveUpdateOff =>
      '請在接下來開啟的系統設定頁面中，關閉 DPIP 的 Live Update。';

  @override
  String get permissionSwitchOnTitle => '請到系統設定開啟';

  @override
  String get permissionSwitchOffTitle => '請到系統設定關閉';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」只能在系統設定中開啟。';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」只能在系統設定中關閉，關閉後仍會照常收到通知。';
  }

  @override
  String get notifyLivePresentationOn => '已開啟，點一下前往系統設定關閉';

  @override
  String get notifyLivePresentationOff => '已關閉，點一下前往系統設定開啟';

  @override
  String get permissionStillRequired => '仍然需要此權限,請到設定中開啟。';

  @override
  String get permissionVerifyManually => '請手動確認此權限已在系統設定中開啟。';

  @override
  String get permissionBackgroundLocationOption => '「允許所有時間」';

  @override
  String get displayTextSize => '文字大小';

  @override
  String get displayTextSizeDesc => '只影響 App 介面，地圖上的文字大小不變。';

  @override
  String get displayTextWeight => '文字粗細';

  @override
  String get displayTextWeightDesc => '較粗的文字通常更容易閱讀。';

  @override
  String get displayContrast => '對比度';

  @override
  String get displayContrastDesc => '對比越高，文字與背景的差異越明顯。';

  @override
  String get displayColorVision => '色覺調整';

  @override
  String get displayColorVisionDesc => '整個 App 的顏色都會重新調整，地圖也一併改變。';

  @override
  String get displayColorVisionNone => '標準色彩';

  @override
  String get displayColorVisionProtan => '紅色弱';

  @override
  String get displayColorVisionDeutan => '綠色弱';

  @override
  String get displayColorVisionTritan => '藍黃色弱';

  @override
  String get displayPreviewSample => '地震報告範例';

  @override
  String get displayScaleSmall => '小';

  @override
  String get displayScaleDefault => '標準';

  @override
  String get displayScaleLarge => '大';

  @override
  String get displayScaleHuge => '特大';

  @override
  String get displayWeightNormal => '標準';

  @override
  String get displayWeightMedium => '中等';

  @override
  String get displayWeightBold => '粗體';

  @override
  String get displayContrastStandard => '標準';

  @override
  String get displayContrastMedium => '中等';

  @override
  String get displayContrastHigh => '高';

  @override
  String get meshtasticDirect => '直連';

  @override
  String meshtasticHopsAway(int n) {
    return '$n 跳';
  }

  @override
  String get meshtasticStatRelayShare => '為他人轉發';

  @override
  String get meshtasticStatRelayShareHint => '佔本機發送量的比例';

  @override
  String get meshtasticStatRelayValue => '轉發成功率';

  @override
  String get meshtasticStatRelaySolePath => '經常是唯一路徑 — 網路依賴此節點';

  @override
  String get meshtasticStatRelayRedundant => '其他節點也覆蓋同樣路徑';

  @override
  String get meshtasticStatRedundancy => '重複接收';

  @override
  String get meshtasticStatThinEdge => '備援路徑少 — 一個中繼失效就可能斷線';

  @override
  String get meshtasticStatWellCovered => '有多條路徑可達';

  @override
  String get meshtasticStatErrorRate => '接收錯誤率';

  @override
  String get meshtasticStatErrorRateHint => '空中時間不變卻升高 = 干擾';

  @override
  String get meshtasticTraceRoute => '追蹤路由';

  @override
  String get meshtasticTracing => '追蹤中…';

  @override
  String get meshtasticTraceUnreadable => '無法解讀的回覆';

  @override
  String get meshtasticTraceOffline => '未連線至電台';

  @override
  String get meshtasticTraceCooldown => '電台限制每 30 秒一次';

  @override
  String get meshtasticTraceNoReply => '沒有回應 — 超出範圍或金鑰不同';

  @override
  String get meshtasticTraceDirect => '直達 — 中間無中繼';

  @override
  String meshtasticTraceHops(int n) {
    return '$n 跳';
  }

  @override
  String get moreDumpDiagnostics => '傾印除錯資訊及日誌';

  @override
  String get moreDumpDiagnosticsHint => '上傳後複製連結';

  @override
  String get dumpIncludeSensitive => '包含精確位置';

  @override
  String get dumpIncludeSensitiveHint => '包含日誌與背景定位中的座標；未勾選時會以 null 取代';

  @override
  String get dumpUpload => '上傳';

  @override
  String get dumpUploaded => '已上傳';

  @override
  String get dumpLinkCopied => '連結已複製到剪貼簿';

  @override
  String get dumpCopyAgain => '再複製一次';

  @override
  String get dumpUploadFailed => '上傳失敗，請稍後再試';

  @override
  String get rainScaleSection => '色階間距';

  @override
  String get rainScaleFine => '小間距';

  @override
  String get rainScaleCoarse => '大間距';

  @override
  String get notifyTestTitle => '測試通知';

  @override
  String get notifyTestIntro => '點一下就會實際發送該則警報。重大警報會以最大音量播放，並穿透靜音與勿擾模式。';

  @override
  String get notifyTestCriticalDenied => '這台裝置未允許「重要警告」，重大警報在靜音時同樣不會發出聲音。';

  @override
  String get notifyTestPermissionOff => '通知已關閉，測試不會有任何反應。';

  @override
  String get notifyTestBehaviourOverrides => '會穿透靜音與勿擾模式';

  @override
  String get notifyTestBehaviourAlerts => '有聲音並跳出橫幅，但手機靜音時不會響';

  @override
  String get notifyTestBehaviourSounds => '有聲音、不跳出橫幅，手機靜音時不會響';

  @override
  String get notifyTestBehaviourSilent => '無聲，只出現在通知中心';

  @override
  String get notifyTestFailed => '無法發送測試通知。';

  @override
  String get notifyTestLiveActivityIos => '即時動態';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      '點一下播放約 30 秒的測試地震，等卡片出現後再到鎖定畫面或動態島查看；震央會標示「（測試）」。';

  @override
  String get notifyTestLiveActivityBackground =>
      'App 在背景時無法開始新的即時動態，請在 App 內等卡片都出現後再離開。';

  @override
  String get notifyTestLiveUpdateHint =>
      '點一下播放約 30 秒的測試地震，到狀態列或通知欄查看；震央會標示「（測試）」。';

  @override
  String get notifyTestScenarioCwaReports => '氣象署地震速報';

  @override
  String get notifyTestScenarioCwaUpgrade => '氣象署升級為緊急地震速報';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM 精度提升';

  @override
  String get notifyTestScenarioTremLocalOverride => 'TREM 所在地以即時資料估算';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM 無震源參數推定';

  @override
  String get notifyTestScenarioTremFinal => 'TREM 強震到最終報';

  @override
  String get notifyTestScenarioTremCancel => 'TREM 取消報';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM 同時兩個地震';

  @override
  String get moreBugReports => '已回报的错误';

  @override
  String get bugTrackerEmpty => '还没有已回报的错误';

  @override
  String get bugTrackerReplies => '回复';

  @override
  String get bugTrackerGoToDiscord => '找不到你的问题？快前往 Discord 回报！';

  @override
  String get bugTrackerNoMatch => '没有符合所选标签的错误回报';

  @override
  String get bugTrackerDeveloper => '开发人员';

  @override
  String get bugTrackerCannotDisplay => '无法显示此内容，请在 Discord 上查看';

  @override
  String get bugTrackerJoinDiscussion => '至 Discord 参与讨论';

  @override
  String get bugTrackerSortLast => '最后讨论';

  @override
  String get bugTrackerSortMostDiscussed => '最多讨论';

  @override
  String get bugTrackerStaff => '工作人员';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return '所在地預估震度，$intensity。';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return '預估最大震度，$intensity。';
  }

  @override
  String get eewSpokenAnnouncementTitle => '朗读预估烈度';

  @override
  String get eewSpokenAnnouncementDescription => '打开强震监视器时，先用语音朗读预估烈度，再播放警示音。';

  @override
  String get mapOverlaySectionData => '数据图层';

  @override
  String get radarLightningOverlay => '显示闪电';

  @override
  String get radarLightningOverlayHint => '显示与画面回波同一时间的落雷';

  @override
  String get radarLightningOverlaySubtitle => '在当前的雷达回波上叠加同一时间的闪电落雷。';

  @override
  String get radarWindOverlay => '显示风向';

  @override
  String get radarWindOverlayHint => '显示与画面回波同一时间的测站风向';

  @override
  String get radarWindOverlaySubtitle => '在当前的雷达回波上叠加同一时间的测站风向与风速。';

  @override
  String get moreSectionAccessibility => '无障碍';

  @override
  String get eewSpokenAnnouncementOn => '开启';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '先用语音朗读预估烈度，再播放警示音——警示音会因此延后一句话的长度。';

  @override
  String get eewSpokenAnnouncementOff => '关闭';

  @override
  String get mapLayerTsunami => '海嘯警報';

  @override
  String get tsunamiCurrent => '目前';

  @override
  String get tsunamiHistory => '歷史';

  @override
  String get tsunamiLegendEpicenter => '地震震央';

  @override
  String get tsunamiEarthquake => '地震資訊';

  @override
  String get tsunamiPredictions => '預估海嘯到達時間及波高';

  @override
  String get tsunamiObservations => '各地觀測到的海嘯';

  @override
  String get tsunamiBandOver3m => '超過 3 公尺';

  @override
  String get tsunamiBand1To3m => '1～3 公尺';

  @override
  String get tsunamiBand30cmTo1m => '0.3～1 公尺';

  @override
  String get tsunamiBandUnder30cm => '小於 0.3 公尺';

  @override
  String get tsunamiEmpty => '目前沒有海嘯警報';

  @override
  String get tsunamiEvent => '事件';

  @override
  String get tsunamiHistoryEmpty => '沒有歷史海嘯事件';

  @override
  String get tsunamiNoCurrent => '最近 7 天沒有海嘯警報事件';

  @override
  String tsunamiReportNumber(int n) {
    return '第 $n 報';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm 公分';
  }

  @override
  String get mapLayerLocationTrack => '軌跡';

  @override
  String get mapLayerLocationTrackSubtitle => '這支手機去過的地方，只存在本機';

  @override
  String get locationTrackRangeToday => '今天';

  @override
  String get locationTrackRangeDay => '單日';

  @override
  String get locationTrackRangeWeek => '7 天';

  @override
  String get locationTrackRangeMonth => '30 天';

  @override
  String get locationTrackRangeAll => '全部';

  @override
  String locationTrackRangePoints(String count) {
    return '$count 個點';
  }

  @override
  String get locationTrackRangeEmpty => '這段期間沒有紀錄';

  @override
  String get locationTrackLocalOnly =>
      '只存在這支手機上，不會上傳。解除安裝 App 或清除 App 資料後就會消失。';

  @override
  String get locationTrackEmpty => '還沒有軌跡';

  @override
  String get locationTrackEmptyBody => '允許背景位置後，這支手機會自動記錄移動軌跡。';

  @override
  String get locationTrackStorage => '儲存空間';

  @override
  String locationTrackStored(String count, String size) {
    return '已儲存 $count 個點 · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return '最早一點：$date';
  }

  @override
  String locationTrackLatest(String time) {
    return '最新一點：$time';
  }

  @override
  String get locationTrackCapacity =>
      '最多保留 50 MB，約可存 300 萬個點以上；以一般每天 100–300 個點估算，大約是數十年的紀錄。存滿後會先刪除最舊的點。';

  @override
  String locationTrackGapNote(int hours) {
    return '相隔超過 $hours 小時的點不會連線。';
  }

  @override
  String get locationTrackClear => '清除軌跡';

  @override
  String get locationTrackClearConfirm => '這支手機上記錄的所有軌跡都會刪除，而且無法復原。';

  @override
  String get locationTrackCleared => '已清除軌跡';

  @override
  String get locationTrackLegendNewer => '較新';

  @override
  String get locationTrackLegendOlder => '較舊';

  @override
  String get locationTrackLegendLatest => '最新位置';

  @override
  String get locationTrackLegendStay => '停留地點';

  @override
  String get locationTrackTimelineSection => '時間軸';

  @override
  String get locationTrackMetricDistance => '移動距離';

  @override
  String get locationTrackMetricPlaces => '停留地點';

  @override
  String get locationTrackMetricMoving => '移動時間';

  @override
  String get locationTrackStayLabel => '停留地點';

  @override
  String locationTrackStayDuration(String duration) {
    return '停留 $duration';
  }

  @override
  String get locationTrackTripWalking => '步行';

  @override
  String get locationTrackTripCycling => '騎乘';

  @override
  String get locationTrackTripDriving => '移動';

  @override
  String get locationTrackPrevDay => '前一天';

  @override
  String get locationTrackNextDay => '後一天';

  @override
  String get locationTrackPickDate => '選擇日期';

  @override
  String get locationTrackRecenter => '顯示全部軌跡';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours 小時';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get locationTrackDurationUnderMinute => '不到 1 分鐘';

  @override
  String get locationTrackDayEmptyAction => '查看最近 7 天';

  @override
  String get locationTrackMoreActions => '更多選項';

  @override
  String get locationTrackExportCsvGz => '匯出軌跡 (.csv.gz)';

  @override
  String get locationTrackImportMerge => '匯入並合併軌跡';

  @override
  String get locationTrackExportFailed => '匯出軌跡失敗';

  @override
  String locationTrackImportMerged(String added, String total) {
    return '已合併 $added 個新點（共 $total 個點）';
  }

  @override
  String get locationTrackImportEmpty => '檔案中沒有有效的軌跡資料';

  @override
  String get locationTrackImportFailed => '匯入軌跡失敗';

  @override
  String get eewCancelled => '已取消';

  @override
  String get eewCancelledNotice => '發布單位已取消此速報';

  @override
  String get eewFeedDown => '地震速報連線中斷，重新連線中…';

  @override
  String get notifyPresetSection => '快速設定';

  @override
  String get notifyPresetRecommended => '建議';

  @override
  String get notifyPresetRecommendedDescription =>
      '所在地的地震、天氣與防災警訊，以及海嘯消息與公告；略過與震度速報重複的地震報告';

  @override
  String get notifyPresetAll => '全部';

  @override
  String get notifyPresetAllDescription => '每個頻道都接收全部，包含全台各地的地震';

  @override
  String get notifyPresetEmergencyOnly => '僅緊急';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '只在攸關安全時通知：所在地震度 4 以上的地震速報、所在地的天氣與防災警訊，以及海嘯警報';

  @override
  String get notifyPresetCustom => '自訂';

  @override
  String get notifyPresetCustomDescription => '在下方逐項調整各頻道';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '套用「$preset」？';
  }

  @override
  String get notifyPresetConfirmBody => '下方每個頻道都會改成這個組合，取代你逐項調整的設定。';

  @override
  String get notifyPresetApply => '套用';

  @override
  String get notifyPresetApplying => '正在套用…';

  @override
  String get onboardingNotifyTitle => '通知偏好';

  @override
  String get onboardingNotifyBody => '先選一個起點，之後隨時可以在「通知設定」中逐項調整。每個選項都會保留地震速報。';

  @override
  String get onboardingNotifySkip => '略過，之後再設定';

  @override
  String get seismometerTitle => '地震儀';

  @override
  String get seismometerIntensity => '計測震度';

  @override
  String seismometerCalibrating(int seconds) {
    return '校正中，請保持手機靜止（$seconds 秒）';
  }

  @override
  String seismometerBuffering(int percent) {
    return '累積資料中 $percent%';
  }

  @override
  String get seismometerMeasuring => '量測中';

  @override
  String get seismometerUnavailable => '這台裝置沒有可用的加速度計';

  @override
  String get seismometerSessionMax => '最大震度';

  @override
  String get seismometerAcceleration => '加速度';

  @override
  String get seismometerPeakAcceleration => '最大加速度';

  @override
  String get seismometerSampleRate => '取樣率';

  @override
  String get seismometerReset => '重設';

  @override
  String get seismometerDisclaimer =>
      '請將手機平放在穩固的平面上。手機感測器精度有限，量測結果僅供參考，不代表中央氣象署發布的震度。';

  @override
  String get seismometerAlgorithm => '依 ES-Net 的 JMA 計測震度演算法計算';

  @override
  String get waveformLayerSubtitle => '測站最近 5 分鐘的即時波形與頻譜';

  @override
  String get waveformBand => '垂直向速度，1–10 Hz 濾波';

  @override
  String waveformBehind(int seconds) {
    return '延遲 $seconds 秒';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': '與那國島',
      'ISG': '石垣島',
      'JMJ2': '宮古島',
      'JOW': '沖繩',
      'HKPS': '香港',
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
  String get waveformMore => '用 QuakeNeko 查看更多';

  @override
  String get waveformTrace => '波形';

  @override
  String get waveformSpectrogram => '頻譜圖';

  @override
  String get waveformQuiet => '弱';

  @override
  String get waveformStrong => '強';

  @override
  String get waveformUsual => '平時';

  @override
  String get waveformDotEmpty => '無資料';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$station$plot，最近 5 分鐘';
  }

  @override
  String waveformNewest(String time) {
    return '最新資料 $time';
  }

  @override
  String get waveformNoData => '這個測站目前沒有傳送資料';

  @override
  String get waveformNoStations => '目前沒有測站在傳送資料';

  @override
  String get waveformDisclaimer => '這是儀器資料，僅供參考，不是官方的地震報告或警報。';

  @override
  String get trendRainPastHour => '過去 1 小時雨量';

  @override
  String get trendRainHourLastReading => '截至該小時最後一筆的 1 小時雨量';

  @override
  String get experimentalCategorySound => '音效';

  @override
  String get experimentalCategoryGraphics => '圖形';

  @override
  String get experimentalCategoryTools => '工具';

  @override
  String get experimentalSeismometer => '地震儀';

  @override
  String get experimentalSeismometerSubtitle => '在資料分頁顯示地震儀';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa 離線通訊（開發中）';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic 還在開發中';

  @override
  String get experimentalMeshtasticWarningBody =>
      '這是尚未完善的功能，可能出現問題或無法使用。開啟後會在「更多」出現 Mesh 入口，地圖也會多一個 Mesh 圖層。';

  @override
  String get experimentalMeshtasticWarningConfirm => '仍要開啟';

  @override
  String get aiChatTitle => 'AI 助理';

  @override
  String get aiChatNew => '新對話';

  @override
  String get aiChatAbout => '說明';

  @override
  String get aiChatInputHint => '問問地震、天氣或颱風…';

  @override
  String get aiChatSend => '傳送';

  @override
  String get aiChatStop => '停止';

  @override
  String get aiChatDisclaimer => 'AI 可能出錯，緊急時請以官方警報為準。';

  @override
  String get aiChatEmptyTitle => '想知道什麼？';

  @override
  String get aiChatSuggestionQuakes => '最近有地震嗎？';

  @override
  String get aiChatSuggestionRain => '我這裡今天會下雨嗎？';

  @override
  String get aiChatSuggestionTyphoon => '現在有颱風嗎？';

  @override
  String get aiChatSuggestionAlerts => '目前有哪些災害警報？';

  @override
  String get aiChatThinking => '思考中…';

  @override
  String get aiChatWaiting => '等待回應…';

  @override
  String get aiChatStopped => '已停止';

  @override
  String get aiChatOpenSettings => '開啟設定';

  @override
  String get aiChatCopied => '已複製';

  @override
  String get aiChatSetupTitle => '還沒設定 AI 服務';

  @override
  String get aiChatSetupBody => '填入你自己的 AI 服務網址、金鑰和模型就可以開始。';

  @override
  String get aiChatSetupAction => '前往設定';

  @override
  String get aiIntroTitle => 'AI 助理';

  @override
  String get aiIntroBody => '問問最近的地震、明天的天氣或颱風動態。AI 會先即時查詢 DPIP 的資料，再用你的語言回答。';

  @override
  String get aiIntroOwnKeyTitle => '使用你自己的 AI 服務';

  @override
  String get aiIntroOwnKeyBody =>
      '填入任何相容 OpenAI 格式、支援工具呼叫的 AI 服務網址和金鑰，例如 OpenAI、Google Gemini、Anthropic、OpenRouter。用量和費用由你的 AI 服務計算。';

  @override
  String get aiIntroLocalTitle => '金鑰只存在這支手機，對話不會儲存';

  @override
  String get aiIntroLocalBody =>
      'API 金鑰存在系統的金鑰庫（iOS 鑰匙圈、Android Keystore），不會上傳到 ExpTech，也不會隨備份還原到其他手機。對話不會被儲存，關掉 App 就會消失。';

  @override
  String get aiIntroDataTitle => '資料怎麼傳送';

  @override
  String get aiIntroDataBody =>
      '你的問題會從手機直接送到你設定的 AI 服務，不經過 ExpTech。AI 需要資料時，App 會向 DPIP 的公開資料伺服器查詢，只送出查詢條件（例如地區代碼或日期），不含金鑰和對話。為了知道「我這裡」是哪裡，你在 App 裡的所在地和收藏的鄉鎮（只有名稱和代碼）會一起告訴 AI。';

  @override
  String get aiIntroCautionTitle => 'AI 可能出錯';

  @override
  String get aiIntroCautionBody =>
      'AI 的回答僅供參考。可能有危險時，請先保護自己，並以中央氣象署和政府的官方警報與指示為準。';

  @override
  String get aiIntroMcpTitle => '自己動手做';

  @override
  String get aiIntroMcpBody =>
      'DPIP 的資料也開放成 MCP 伺服器，唯讀、不需要金鑰。可以接到 Claude、ChatGPT 或其他支援 MCP 的工具，做出你自己的應用。';

  @override
  String get aiIntroStart => '開始設定';

  @override
  String get aiMcpTitle => 'DPIP MCP 伺服器';

  @override
  String get aiMcpBody => '支援 Streamable HTTP 的 MCP 用戶端都可以直接使用這個網址。';

  @override
  String get aiMcpCopyUrl => '複製網址';

  @override
  String get aiMcpCopyConfig => '複製設定範例';

  @override
  String get aiMcpCopied => '已複製';

  @override
  String get aiSettingsTitle => 'AI 設定';

  @override
  String get aiSettingsService => 'AI 服務';

  @override
  String get aiSettingsServiceBody =>
      '任何相容 OpenAI 格式（/chat/completions）並支援工具呼叫的服務都可以。點選下方的服務會自動填入網址。';

  @override
  String get aiSettingsBaseUrl => 'API 網址';

  @override
  String get aiSettingsBaseUrlHelper => 'API 的根網址，通常以 /v1 結尾。';

  @override
  String get aiSettingsUrlEmpty => '請輸入網址';

  @override
  String get aiSettingsUrlInvalid => '這不是有效的網址';

  @override
  String get aiSettingsUrlInsecure =>
      '請使用 https://。只有連到這支手機本身（localhost）才可以用 http://。';

  @override
  String get aiSettingsApiKey => 'API 金鑰';

  @override
  String get aiSettingsApiKeyHelper => '只存在這支手機的系統金鑰庫。不需要金鑰的服務可以留空。';

  @override
  String get aiSettingsApiKeySaved => '已儲存金鑰。留空會保留原本的金鑰；更換服務網址後會刪除。';

  @override
  String get aiSettingsShowKey => '顯示金鑰';

  @override
  String get aiSettingsHideKey => '隱藏金鑰';

  @override
  String get aiSettingsRemoveKey => '刪除已儲存的金鑰';

  @override
  String get aiSettingsKeyRemoved => '已刪除金鑰';

  @override
  String get aiSettingsModel => '模型';

  @override
  String get aiSettingsModelHelper =>
      '需要支援工具呼叫（function calling）的模型。點右邊的按鈕可以取得服務的模型清單。';

  @override
  String get aiSettingsModelEmpty => '請輸入或選擇模型';

  @override
  String get aiSettingsFetchModels => '取得模型清單';

  @override
  String get aiSettingsFilterModels => '搜尋模型';

  @override
  String get aiSettingsNoModels => '這個服務沒有列出任何模型，請直接輸入名稱。';

  @override
  String get aiSettingsSave => '儲存';

  @override
  String get aiSettingsSaved => '已儲存';

  @override
  String get aiSettingsSaveFailed => '無法儲存設定，請再試一次。';

  @override
  String get aiSettingsPrivacy => '隱私';

  @override
  String get aiSettingsPrivacyBody =>
      '金鑰只存在這支手機的系統金鑰庫，不會上傳到 ExpTech。對話只在手機和你的 AI 服務之間傳送，不會被儲存。AI 查資料時，只有查詢條件會送到 DPIP 的資料伺服器。';

  @override
  String get aiSettingsForget => '清除所有 AI 設定';

  @override
  String get aiSettingsForgetTitle => '清除 AI 設定？';

  @override
  String get aiSettingsForgetBody => '會從這支手機刪除網址、模型和金鑰。';

  @override
  String get aiSettingsForgetConfirm => '清除';

  @override
  String get aiSettingsForgotten => '已清除 AI 設定';

  @override
  String get aiToolEarthquake => '地震資料';

  @override
  String get aiToolWeather => '天氣資料';

  @override
  String get aiToolTyphoon => '颱風資料';

  @override
  String get aiToolTsunami => '海嘯資料';

  @override
  String get aiToolNotices => '災害通知';

  @override
  String get aiToolPlaces => '地點';

  @override
  String get aiToolTimeline => '資料時間';

  @override
  String get aiToolOther => '資料';

  @override
  String aiToolRunning(String subject) {
    return '正在查詢$subject…';
  }

  @override
  String aiToolDone(String subject) {
    return '已查詢$subject';
  }

  @override
  String aiToolFailed(String subject) {
    return '$subject查詢失敗';
  }

  @override
  String get aiErrorUnauthorized => 'API 金鑰無效、過期，或沒有使用這個模型的權限。';

  @override
  String get aiErrorNotFound => '找不到 API 或模型，請檢查網址和模型名稱。';

  @override
  String get aiErrorRateLimited => '已達到 AI 服務的速率限制或額度上限，請稍後再試或檢查方案。';

  @override
  String get aiErrorRejected => 'AI 服務拒絕了這個請求，選擇的模型可能不支援工具呼叫。';

  @override
  String get aiErrorServer => 'AI 服務暫時出錯，請稍後再試。';

  @override
  String get aiErrorNetwork => '無法連上 AI 服務，請檢查網路。';

  @override
  String get aiErrorTimeout => 'AI 服務太久沒有回應。';

  @override
  String get aiErrorBadResponse => '無法辨識 AI 服務的回應，這個網址可能不是相容 OpenAI 格式的 API。';

  @override
  String get aiErrorToolsUnavailable => '暫時無法連上 DPIP 資料伺服器，請稍後再試。';

  @override
  String get aiErrorTooManySteps => 'AI 查了太多次資料還沒有結論，請把問題問得更具體。';

  @override
  String aiErrorServiceSaid(String detail) {
    return '服務的訊息：$detail';
  }

  @override
  String get locationModeTitle => '所在地與通知區域';

  @override
  String get locationModeAuto => '自動（GPS 定位）';

  @override
  String get locationModeAutoSubtitle => '依手機的位置決定所在地與通知區域，移動時自動更新。建議使用。';

  @override
  String get locationModeManual => '手動指定鄉鎮';

  @override
  String get locationModeManualSubtitle => '固定使用你選的鄉鎮，並停用 GPS。';

  @override
  String locationModeManualSummary(String place) {
    return '手動：$place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '目前為手動設定。所在地與所有通知都固定在$place，GPS 已停用；你不在這裡時，可能收不到所在地的緊急警報。';
  }

  @override
  String get locationModeSwitchToAuto => '切回自動（GPS）';

  @override
  String get locationModeChangeTown => '變更鄉鎮';

  @override
  String get locationModeWarningTitle => '除非必要，請勿手動設定';

  @override
  String get locationModeWarningGpsOff => 'GPS 會停用，所在地不再隨你移動';

  @override
  String get locationModeWarningFixedTown => '地震速報、海嘯、警特報等所有通知，都只依你選的鄉鎮發送';

  @override
  String get locationModeWarningMayMiss => '不在這個鄉鎮時，可能收不到所在地的緊急警報';

  @override
  String get locationModeWarningHint => '除非手機無法定位，否則請保持自動。';

  @override
  String get locationModeWarningAcknowledge => '我了解手動設定可能讓我收不到所在地的緊急警報';

  @override
  String get locationModeWarningContinue => '仍要手動設定';

  @override
  String get locationModeKeepAuto => '保持自動';

  @override
  String get locationModePickTownTitle => '選擇鄉鎮';

  @override
  String get locationModeSwitchedToAuto => '已切回自動，改用 GPS 定位';

  @override
  String get homeManualLocationHint => '所在地為手動設定，點此可切回自動';

  @override
  String locationModeWarningDismiss(int days) {
    return '關閉，$days 天後再提醒';
  }

  @override
  String get locationModeManualBadge => '所在地為手動設定';

  @override
  String get eventHazardEarthquake => '地震';

  @override
  String get eventHazardTsunami => '海嘯';

  @override
  String get eventHazardWind => '強風';

  @override
  String get eventHazardHeavyRain => '豪大雨';

  @override
  String get eventHazardFlood => '淹水';

  @override
  String get eventHazardRiverRise => '河川水位';

  @override
  String get eventHazardDamRelease => '水庫放流';

  @override
  String get eventHazardSwell => '大浪';

  @override
  String get eventHazardDebrisFlow => '土石流';

  @override
  String get eventHazardLandslideDam => '堰塞湖';

  @override
  String get eventHazardThunderstorm => '雷雨';

  @override
  String get eventHazardFog => '濃霧';

  @override
  String get eventHazardRoadClosure => '道路封閉';

  @override
  String get eventHazardAnnouncement => '公告';

  @override
  String get eventHazardClosure => '停班停課';

  @override
  String get eventHazardOther => '其他';

  @override
  String get eventStatusCancelled => '已撤銷';

  @override
  String get eventStatusOpenEnded => '結束時間未定';

  @override
  String get eventStatusActive => '進行中';

  @override
  String get eventStatusEnded => '已結束';

  @override
  String eventReportSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get eventReportKindIssue => '發布';

  @override
  String get eventReportKindUpdate => '更新';

  @override
  String get eventReportKindCorrect => '已更正';

  @override
  String get eventReportKindCancel => '撤銷';

  @override
  String get eventReportKindUnknown => '未知';

  @override
  String get eventDetailTitle => '事件詳情';

  @override
  String get eventDetailReports => '歷次報告';

  @override
  String eventDetailEnds(String time) {
    return '結束時間：$time';
  }

  @override
  String get eventDetailEndsUndetermined => '未定';

  @override
  String get eventDetailShowOriginal => '顯示原文';

  @override
  String get eventDetailShowTranslation => '顯示翻譯';

  @override
  String eventDetailShowAll(int count) {
    return '顯示全部（$count）';
  }

  @override
  String get eventDetailShowLess => '收合';

  @override
  String get eventDetailEewLatest => '最新推估';

  @override
  String get eventDetailIntensityByArea => '各地震度';

  @override
  String get eventDetailMissingStations => '未回傳的測站';

  @override
  String get eventDetailTsunamiByArea => '各地區預估';

  @override
  String get eventDetailTsunamiObserved => '實際觀測';

  @override
  String get eventDetailAffectedAreas => '影響地區';

  @override
  String get eventDetailStations => '測站';

  @override
  String get eventFactMagnitude => '規模';

  @override
  String get eventFactDepth => '深度';

  @override
  String get eventFactMaxIntensity => '最大震度';

  @override
  String get eventFactEpicenter => '震央';

  @override
  String get eventFactOriginTime => '發震時間';

  @override
  String get eventFactSerial => '報數';

  @override
  String get eventFactWaveHeight => '浪高';

  @override
  String get eventFactArrivalTime => '到達時間';

  @override
  String get eventFactRainfall => '時雨量';

  @override
  String get eventFactWindSpeed => '風速';

  @override
  String get eventFactGust => '陣風';

  @override
  String get eventFactVisibility => '能見度';

  @override
  String get eventFactWaterLevel => '水位';

  @override
  String get eventFactWarningLevel => '警戒水位';

  @override
  String get eventFactLightningStrikes => '雷擊次數';

  @override
  String get eventFactRoad => '道路';

  @override
  String get eventFactLocation => '地點';

  @override
  String get eventFactStation => '測站';

  @override
  String get eventUntranslatedTag => '尚未翻譯';

  @override
  String get eventUntranslatedNotice => '這則還沒有翻譯成你使用的語言，先顯示中文原文。';

  @override
  String get liveUpdateChannelName => '地震速報即時動態';

  @override
  String get liveUpdateChannelDescription => '在狀態列持續顯示最新一報與震波抵達倒數，不會發出聲音。';

  @override
  String get liveUpdateKindWarning => '緊急地震速報';

  @override
  String get liveUpdateKindForecast => '地震速報';

  @override
  String get liveUpdateKindCancelled => '取消報';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial(最終)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial(取消)';
  }

  @override
  String get liveUpdateSourceCwa => '氣象署';

  @override
  String get liveUpdatePrecisionUsable => '精度可用';

  @override
  String get liveUpdatePrecisionLow => '精度低';

  @override
  String get liveUpdatePrecisionAssumed => '假定震源';

  @override
  String get liveUpdateNoSourceParameters => '無震源參數推定';

  @override
  String get liveUpdateLocalRealtime => '所在地・即時';

  @override
  String get liveUpdateMaxEstimate => '最大預估';

  @override
  String get liveUpdateArrived => '抵達';

  @override
  String get liveUpdateCancelledChip => '取消';

  @override
  String get liveUpdateNotProvided => '未提供';

  @override
  String get liveUpdateNoteCancelled => '剛剛的緊急地震速報已被取消';

  @override
  String get liveUpdateNoteFinal => '請注意今後的資訊。';

  @override
  String get liveUpdateNoteSevere => '緊急地震速報的特別警報，請注意自身安全。';

  @override
  String get liveUpdateNoteFirstAlert => '緊急地震速報已發布，請警惕強烈震動。';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '因檢測到較大的加速度，故預估震度 $intensity。';
  }

  @override
  String get liveUpdateNoteDirect => '根據即時數據，直接估算的預估震度。';

  @override
  String get liveUpdateNoteLowPrecision => '僅使用了有限數量的觀測點，地震震央的精度可能較低。';

  @override
  String get liveUpdateDisclaimer => '最終結果應以氣象署發布之內容為準';

  @override
  String get liveUpdateIntensityLevelSuffix => '級';

  @override
  String get liveUpdateIntensityLowerSuffix => '弱';

  @override
  String get liveUpdateIntensityUpperSuffix => '強';

  @override
  String get liveUpdateArrivalLabel => '抵達';

  @override
  String get notifyVolumeSection => '音量';

  @override
  String get notifyVolumeExplain =>
      '鬧鐘音量在手機靜音或震動時通常仍會響；通知音量跟著手機的通知音量，靜音或震動時不會響。';

  @override
  String get notifyVolumeChoiceAlarm => '鬧鐘音量';

  @override
  String get notifyVolumeChoiceNotification => '通知音量';

  @override
  String get notifyVolumeChoiceByLevel => '依警報等級';

  @override
  String get notifyVolumeChoiceByLevelDetail => '重大警報用鬧鐘音量，其他用通知音量';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume（預設）';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => '露點';

  @override
  String get homeDetailRainChance => '降雨機率';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '最高 $pop% · 平均濕度 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '降雨高峰 $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return '最強風 $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return '體感 $min°–$max°';
  }

  @override
  String get homeDetailElevation => '海拔';

  @override
  String homeDetailBeaufort(String level) {
    return '$level 級';
  }

  @override
  String get moreSectionAccount => '帳號';

  @override
  String get accountTitle => 'ExpTech 帳號';

  @override
  String get accountSignedOut => '未登入';

  @override
  String get accountOptional => '登入是選用的。地震速報、天氣和通知不需要帳號也能使用。';

  @override
  String get accountSignIn => '登入或註冊';

  @override
  String get accountSigningIn => '登入中…';

  @override
  String get accountSignInHint => '會開啟瀏覽器。輸入信箱和收到的驗證碼即可，不需要密碼。第一次登入會建立帳號。';

  @override
  String accountUserId(String id) {
    return '使用者 ID $id';
  }

  @override
  String get accountManage => '管理帳號';

  @override
  String get accountDelete => '刪除帳號';

  @override
  String get accountDeleteHint => '會開啟網頁，在那裡完成刪除。';

  @override
  String get accountSignOut => '登出';

  @override
  String get accountSignOutTitle => '要登出 ExpTech 帳號嗎？';

  @override
  String get accountSignOutBody => '會從這支手機移除登入資訊，並撤銷這支手機的存取權。';

  @override
  String get accountSignOutNotRevoked =>
      '已從這支手機登出，但連不上伺服器，無法撤銷存取權。你可以到帳號管理頁刪除名為「DPIP」的 Token。';

  @override
  String get accountErrorNetwork => '連不上登入伺服器，請檢查網路後再試一次。';

  @override
  String get accountErrorServer => '登入伺服器發生問題，請稍後再試。';

  @override
  String get accountErrorRejected => '登入沒有完成，請再試一次。';

  @override
  String get accountErrorTooManyTokens =>
      '這個帳號的 API Token 數量已達上限。請到帳號管理頁刪除不用的 Token，再登入一次。';

  @override
  String get accountErrorNoBrowser => '無法開啟瀏覽器。';

  @override
  String get accountErrorStorage => '這支手機無法安全儲存登入資訊，所以沒有登入。';

  @override
  String get accountErrorExpired => '登入已失效，請重新登入。';

  @override
  String get mapEventNoArea => '這則事件沒有可標示的範圍';

  @override
  String get mapEventAreaFailed => '無法載入事件範圍';

  @override
  String yearReviewTitle(int year) {
    return '你的 $year 年度回顧';
  }

  @override
  String get yearReviewBannerSubtitle => '看看這一年你在 DPIP 留下的足跡';

  @override
  String get yearReviewClose => '關閉';

  @override
  String yearReviewIntroHeadline(int year) {
    return '你的 $year 年度回顧';
  }

  @override
  String get yearReviewIntroBody => '這一年，DPIP 陪你掌握每一次地震與天氣變化。';

  @override
  String get yearReviewTapHint => '輕觸畫面繼續';

  @override
  String get yearReviewPrivacyNote => '本地資料不會上傳到伺服器。';

  @override
  String get yearReviewUsageTitle => '使用回顧';

  @override
  String get yearReviewUsageEmpty => '還沒有使用紀錄，明年見。';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return '從 $date 開始記錄，明年見。';
  }

  @override
  String get yearReviewUsageOpens => '開啟次數';

  @override
  String get yearReviewUsageActiveDays => '使用天數';

  @override
  String get yearReviewUsageMinutes => '使用時間';

  @override
  String get yearReviewUsageBusiestHour => '最常開啟的時段';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => '最常瀏覽';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分鐘',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => '走過的地方';

  @override
  String get yearReviewTrackEmpty => '開啟背景定位後才會記錄足跡';

  @override
  String get yearReviewTrackKmLabel => '移動距離（公里）';

  @override
  String yearReviewTrackLoop(String laps) {
    return '相當於環島 $laps 圈';
  }

  @override
  String get yearReviewTrackPlaces => '造訪地點';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => '定位點';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => '最常出門的月份';

  @override
  String yearReviewTrackMonth(int month) {
    return '$month 月';
  }

  @override
  String get yearReviewTrackNorth => '最北';

  @override
  String get yearReviewTrackSouth => '最南';

  @override
  String get yearReviewTrackEast => '最東';

  @override
  String get yearReviewTrackWest => '最西';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => '有感地震';

  @override
  String get yearReviewQuakesEmpty => '設定所在地後即可查看';

  @override
  String get yearReviewQuakesFelt => '震度 1 以上的次數';

  @override
  String get yearReviewQuakesNone => '這一年沒有感地震紀錄';

  @override
  String get yearReviewQuakesMaxIntensity => '最大震度';

  @override
  String get yearReviewQuakesStrongest => '最強的一次';

  @override
  String get yearReviewQuakesMagnitudeLabel => '規模';

  @override
  String yearReviewQuakesCity(String city) {
    return '以 $city 計算';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return '你的 $year 與 DPIP';
  }

  @override
  String get yearReviewSummaryOpens => '開啟次數';

  @override
  String get yearReviewSummaryDistance => '移動距離';

  @override
  String get yearReviewSummaryQuakes => '有感地震';

  @override
  String get yearReviewSummaryNoData => '尚無資料';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km 公里';
  }

  @override
  String get yearReviewShare => '分享';

  @override
  String get yearReviewShareFailed => '分享失敗，請再試一次';

  @override
  String yearReviewShareSubject(int year) {
    return '我的 $year 年度回顧';
  }

  @override
  String get yearReviewPlacesTitle => '待過的地方';

  @override
  String get yearReviewPlacesTowns => '去過的鄉鎮市區';

  @override
  String get yearReviewPlacesTopTitle => '待最久的地方';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours 小時';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town（$city）';
  }

  @override
  String get yearReviewPlacesOvernight => '最常過夜';

  @override
  String get yearReviewPlacesEmpty => '開啟背景定位後才會記錄去過的地方';

  @override
  String get yearReviewWeatherTitle => '所在地的天氣';

  @override
  String get yearReviewWeatherHottest => '最熱';

  @override
  String get yearReviewWeatherColdest => '最冷';

  @override
  String get yearReviewWeatherWettest => '最大時雨量（mm）';

  @override
  String get yearReviewWeatherDays => '記錄天數';

  @override
  String get yearReviewWeatherEmpty => '還沒有天氣紀錄';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return '從 $date 開始記錄，明年見';
  }

  @override
  String get yearReviewQuakeMonthsTitle => '每月有感地震';

  @override
  String get yearReviewQuakeMonthsByMonth => '各月次數';

  @override
  String get yearReviewQuakeDistribution => '震度分布';

  @override
  String get yearReviewQuakeLatest => '最近一次';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => '選擇分享圖';

  @override
  String get yearReviewPictureSummary => '總覽';

  @override
  String get yearReviewPictureUsage => '使用時間';

  @override
  String get yearReviewPicturePlaces => '去過的地方';

  @override
  String get yearReviewPictureTrack => '移動軌跡';

  @override
  String yearReviewPictureTrackNote(int month) {
    return '這張圖會畫出你 $month 月走過的大致路線（精度約 1 公里），看到的人可能猜得出你常去的地方。';
  }

  @override
  String get yearReviewPictureFailed => '無法產生分享圖，請重試。';

  @override
  String get yearReviewPictureSummaryCaption => '一張圖看完這一年';

  @override
  String get yearReviewPictureUsageCaption => '你都在幾點打開 DPIP';

  @override
  String get yearReviewPicturePlacesCaption => '在地圖上點亮去過的鄉鎮市區';

  @override
  String get yearReviewTaiwanQuakesTitle => '台灣這一年的地震';

  @override
  String get yearReviewTaiwanQuakesCount => '規模 4.0 以上的地震';

  @override
  String get yearReviewTaiwanQuakesLegend => '縣市顏色是最大震度，✕ 是震央，越大震度越強';

  @override
  String get yearReviewTaiwanQuakesByMonth => '各月規模 4.0 以上的地震';

  @override
  String get yearReviewTaiwanQuakesEmpty => '無法取得全國地震資料';

  @override
  String get yearReviewTaiwanQuakesNone => '這一年沒有規模 4.0 以上的地震';
}

/// The translations for Chinese, using the Han script (`zh_Hans`).
class AppLocalizationsZhHans extends AppLocalizationsZh {
  AppLocalizationsZhHans() : super('zh_Hans');

  @override
  String typhoonValueLat(String lat) {
    return '北纬 $lat 度';
  }

  @override
  String get onboardingSkipBody =>
      '未授权定位与通知,DPIP 将无法实时通知你所在地的地震与灾害。你仍可稍后在设置中开启。';

  @override
  String get rainInterval24h => '24 时';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return '预计 $minutes 分钟后停止下大雨';
  }

  @override
  String get mapTimelineObserved => '观测';

  @override
  String get mapTimelineScrubPaused => '拖动过快，帧更新已暂停；放慢速度即可恢复。';

  @override
  String get regionSelectTitle => '选择地区';

  @override
  String get skyTimeNoon => '正午';

  @override
  String get radarCountyOutlineSubtitle => '让县市界线在雷达回波下仍然清楚。';

  @override
  String get mapLayerSatelliteB03 => 'ひまわり 可见光-红(B03)';

  @override
  String get reportFilterIntensity => '震度';

  @override
  String get mapLayerLightning => '闪电';

  @override
  String get restroomTypeMale => '男厕所';

  @override
  String get meshtasticLastReceived => '最近接收';

  @override
  String get reportDetailSortByCounty => '依县市排序';

  @override
  String get onboardingPermUnusedApp => '保持 App 启用';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android 会暂停你长期未开启的 App 并撤销其权限，这会让灾害警报无法送达你所在地。';

  @override
  String get onboardingPermBackgroundExec => '后台执行';

  @override
  String get onboardingPermBackgroundExecDesc => '关闭时，App 不会被唤醒回报你的位置。';

  @override
  String get onboardingPermVendorPower => '手机厂商省电设置';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand 会停止你最近没开过的 App 的后台作业。App 无法检测或更改，请手动允许。';
  }

  @override
  String get homeRainTrendScattered => '可能会有零星降雨';

  @override
  String get meshtasticUptime => '运行时间';

  @override
  String get weatherRankingTempExtremes => '温度极值';

  @override
  String get themeLight => '浅色';

  @override
  String get mapTerrainReliefHint => '在底图上显示立体地形阴影';

  @override
  String get meshtasticEmptyMessage => '（空白讯息）';

  @override
  String get moreSectionRegion => '地区';

  @override
  String get mapLayerSatellite => 'ひまわり 红外线(B13)';

  @override
  String get aedHoursSaturday => '周六开放时间';

  @override
  String get moonPhaseNew => '新月';

  @override
  String get notifySectionEew => '地震预警';

  @override
  String get mapResetNorth => '回到正北';

  @override
  String get rainInterval2d => '2 日';

  @override
  String get mapTownLabelsHint => '放大时显示乡镇名称';

  @override
  String get commonCancel => '取消';

  @override
  String get notifyOptTsunamiWarning => '仅接收海啸警报';

  @override
  String get mapLayerSatelliteBtdFog => 'ひまわり 夜间雾';

  @override
  String get moreSectionAdvanced => '高级';

  @override
  String get moreSectionMesh => 'Mesh 网络';

  @override
  String get weatherRankingExtremeRange => '日温差';

  @override
  String get permissionsTitle => '权限检查';

  @override
  String get permissionsAttention => '权限需要处理';

  @override
  String get permissionsBody => 'DPIP 需要这些权限才能即时通知你。收不到警报时，通常就是其中一项尚未开启。';

  @override
  String get notifySettingsMenu => '通知设置';

  @override
  String mapAppDefault(String app) {
    return '$app（默认）';
  }

  @override
  String get trendRange24h => '24 小时';

  @override
  String get mapLayerStyleJmaTooltip => '灰阶为底，−40 °C 以下上色，凸显云顶高度';

  @override
  String get mapLayerRain => '雨量';

  @override
  String get mapLayerQpesums => '未来 1 小时降水预报';

  @override
  String get mapOverlaySectionMap => '地图';

  @override
  String get mapTerrainRelief => '地形立体感';

  @override
  String get mapLegendCollapse => '收起图例';

  @override
  String get updateAvailableTitle => '有新版本';

  @override
  String updateAvailableBody(String version) {
    return '新版本 $version 已发布。';
  }

  @override
  String get updateAvailableStoreBody => '商店已有新的更新可供下载。';

  @override
  String get updateSkip => '略过此次';

  @override
  String get updateViewChangelog => '查看更新内容';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play 商店';

  @override
  String get updateDownload => '下载更新';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '从 $from 更新至 $to';
  }

  @override
  String get changelogShowSnapshots => '显示测试版';

  @override
  String get changelogTitle => '更新日志';

  @override
  String get reportFilterOrderDesc => '降序';

  @override
  String get meshtasticExcludeMqttSubtitle => '经互联网桥接、并非无线电听到的节点';

  @override
  String get reportFilterIntensityInfoTitle => '震度新制与旧制';

  @override
  String get mapLayerTyphoon => '台风';

  @override
  String get radarOverlayMenuTooltip => '雷达图层选项';

  @override
  String get meshtasticNodes => '節點';

  @override
  String get meshtasticSend => '傳送';

  @override
  String get typhoonOverlayStormL7Tooltip => '七级风风场 + 平均圆（紫）';

  @override
  String get aedType => '场所类型';

  @override
  String get termsOfService => '服务条款';

  @override
  String get typhoonLegendCircle25 => '十级风暴风圈';

  @override
  String get sponsorTitle => '支持 DPIP';

  @override
  String get mapNavSatellite => '卫星';

  @override
  String homeRainTrendUpdated(String time) {
    return '更新 $time';
  }

  @override
  String get onboardingNext => '下一步';

  @override
  String get weatherRankingMergeTown => '乡镇';

  @override
  String get mapLayerMonitor => '强震监视器';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP 官方 Threads';

  @override
  String get moreInstagram => 'DPIP 官方 Instagram';

  @override
  String get moreFacebook => 'DPIP Facebook 粉丝专页';

  @override
  String get sponsorSubscriptions => '订阅制';

  @override
  String typhoonValueLon(String lon) {
    return '东经 $lon 度';
  }

  @override
  String get skyTime => '天空时间';

  @override
  String get weatherModeCloudy => '多云';

  @override
  String get skyTimeDusk => '暮色';

  @override
  String get meshtasticFirmware => '固件';

  @override
  String get reportFilterDateEndNote => '结束日：当日 24:00（台北时间）';

  @override
  String get reportFilterSortMagnitude => '规模';

  @override
  String get meshtasticSilent => '已静默';

  @override
  String get mapLayerCategoryEarthquake => '地震与海啸';

  @override
  String get mapLayerSatelliteB12 => 'ひまわり 臭氧(B12)';

  @override
  String get restroomCategoryOther => '其他';

  @override
  String homeForecastHighLow(String high, String low) {
    return '最高 $high°C · 最低 $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => '打开设置';

  @override
  String get mapLegendExpand => '图例';

  @override
  String get monitorIntensityRanking => '各地震度排行';

  @override
  String get eewNone => '当前没有地震预警';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => '海啸消息、海啸警报';

  @override
  String get meshtasticLayerOptions => '节点选项';

  @override
  String get onboardingAgreeContinue => '同意并继续';

  @override
  String get commonRetry => '重试';

  @override
  String get meshtasticNodeId => '节点 ID';

  @override
  String reportDetailNumbered(String number) {
    return '编号 $number 显著有感地震';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => '含平均圆';

  @override
  String get disasterMapOverlayRestroomTooltip => '显示公厕';

  @override
  String get weatherRankingTitle => '观测排行';

  @override
  String get homeRainTrendHeavySustained => '未来 1 小时会有持续大雨';

  @override
  String get notifySectionTsunami => '海啸';

  @override
  String get restroomCategoryPark => '公园';

  @override
  String get moreLinkOpenFailed => '无法打开链接';

  @override
  String get themeDark => '深色';

  @override
  String get sponsorRestore => '恢复购买';

  @override
  String get meshtasticChannelWorking => '正在设定 DPIP 频道…';

  @override
  String get meshtasticRegionSwitch => '切换为 TW';

  @override
  String get meshtasticTraffic => '流量';

  @override
  String get mapLayerStyleBdTooltip => 'Dvorak BD 曲线——热带气旋强度分析的阶梯灰度';

  @override
  String get disasterMapOverlayAedTooltip => '显示 AED 位置';

  @override
  String get mapLayerHumidity => '湿度';

  @override
  String get mapLayerSatelliteTransparentNight => '夜间 = 透明,显示底图';

  @override
  String get meshtasticScanning => '掃描中…';

  @override
  String regionSelectFull(int max) {
    return '最多只能选择 $max 个地区';
  }

  @override
  String get meshtasticNewMessages => '新消息';

  @override
  String get meshtasticBatteryHistory => '电量历史';

  @override
  String get meshtasticStatAvg => '平均';

  @override
  String get meshtasticStatPeak => '峰值';

  @override
  String get meshtasticStatDrain => '掉电';

  @override
  String get meshtasticStatEta => '预估可用';

  @override
  String get meshtasticStatFull => '充满';

  @override
  String get meshtasticStatTrend => '趋势';

  @override
  String get meshtasticStatCharging => '充电中';

  @override
  String get meshtasticStatStable => '稳定';

  @override
  String get meshtasticNodesTotal => '已知';

  @override
  String get meshtasticNodesOnline => '在线';

  @override
  String get meshtasticRx => '接收';

  @override
  String get meshtasticTx => '发送';

  @override
  String get meshtasticNodesHistory => '节点数历史';

  @override
  String get meshtasticTrafficHistory => '流量历史';

  @override
  String meshtasticEtaHours(int n) {
    return '约 $n 小时';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '约 $n 天';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'ExpTech 官方网站';

  @override
  String get navMore => '更多';

  @override
  String get meshtasticDpipChannel => 'DPIP 频道';

  @override
  String get disasterMapOverlaySectionLayers => '图层';

  @override
  String get mapLayerSatelliteB05 => 'ひまわり 近红外(B05)';

  @override
  String get typhoonLabelNe => '东北侧';

  @override
  String get meshtasticCopied => '已复制讯息';

  @override
  String get reportListEmpty => '当前没有地震报告';

  @override
  String get reportListEnd => '已到最后一页';

  @override
  String get mapLayerSatelliteTruecolor => 'ひまわり 真彩色';

  @override
  String get typhoonOverlaySectionExtra => '叠加层';

  @override
  String get eewSWave => '震波';

  @override
  String get meshtasticBusyTitle => '另一个 App 正在使用这台设备';

  @override
  String get restroomCategoryCultural => '文化育乐活动场所';

  @override
  String get typhoonLabelWind => '近中心最大风速';

  @override
  String get radarGlobalOutlineHint => '各国国界外框';

  @override
  String get notifyEvacuation => '防灾信息';

  @override
  String get typhoonLegendCircle15 => '七级风暴风圈';

  @override
  String get dataSectionAstronomy => '天文';

  @override
  String get homeRainTrendLightSustained => '未来 1 小时会有持续小雨';

  @override
  String get commonError => '出错了';

  @override
  String get moonPhaseWaningCrescent => '殘月';

  @override
  String get meshtasticPower => '电力';

  @override
  String get mapTimelineNow => '现在';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => '报告页面';

  @override
  String get trendRange7d => '7 天';

  @override
  String typhoonWarningAreas(String areas) {
    return '警戒区域：$areas';
  }

  @override
  String get rainIntervalSection => '统计时间';

  @override
  String get notifyTitle => '通知';

  @override
  String get meshtasticTxPower => '发射功率';

  @override
  String get restroomCategoryLabel => '类别';

  @override
  String get sponsorRestoring => '正在恢复购买…';

  @override
  String get sponsorIntro =>
      'DPIP 致力于提供实时防灾信息，没有广告或其他盈利模式。您的支持能帮助我们维持服务器运行并持续开发。';

  @override
  String get typhoonLabelStormAvg => '十级风平均暴风半径';

  @override
  String get restroomCategoryCommercial => '商业营业场所';

  @override
  String get aedRegion => '县市区域';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return '预计 $minutes 分钟后停止下小雨';
  }

  @override
  String get reportDetailInfo => '详细信息';

  @override
  String get mapNavWind => '风向';

  @override
  String get windForecastOverlayMenuTooltip => '风场预报图层选项';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute分';
  }

  @override
  String get rainInterval6h => '6 时';

  @override
  String get restroomTypeUnspecified => '未设定';

  @override
  String get typhoonOverlayProbabilityHint => '会隐藏预测圆锥';

  @override
  String get mapLayerSatelliteGlobalOutline => '国界';

  @override
  String get mapNavTemperature => '温度';

  @override
  String get typhoonLegendForecastPoint => '预测点';

  @override
  String get reportListYesterday => '昨天';

  @override
  String get moreSectionLinks => '相关链接';

  @override
  String get feedOffline => '连接中断';

  @override
  String freshnessSavedCopy(String age) {
    return '无法连接・显示 $age前的数据';
  }

  @override
  String get freshnessSavedCopyUnknownAge => '无法连接・显示先前保存的数据';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => '重播中';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '显示';

  @override
  String get rainInterval3d => '3 日';

  @override
  String get defaultMapLayerSubtitle => '打开地图标签页时显示此图层，底部导航栏图标与文字会一并更新。';

  @override
  String get aedDescription => '备注';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '最接近台风报文时间的雷达回波';

  @override
  String get onboardingPermLocationDesc => '根据你所在的位置推送本地预警。';

  @override
  String get mapLayerSatelliteB16 => 'ひまわり 二氧化碳(B16)';

  @override
  String get homeActiveEventsEmpty => '目前没有生效中的事件';

  @override
  String get typhoonLabelPosition => '中心位置';

  @override
  String get weatherRankingBy => '依';

  @override
  String get typhoonIntensityMild => '轻度台风';

  @override
  String get windForecastGlobalOutlineHint => '各国国界外框';

  @override
  String get rainInterval1h => '1 时';

  @override
  String get eewLocalIntensity => '所在地预估';

  @override
  String get mapLayerRadar => '雷达合成回波图';

  @override
  String get restroomCategoryReligious => '宗教礼仪场所';

  @override
  String get meshtasticRole => '角色';

  @override
  String get mapLayerSatelliteCloudCloudy => '有云';

  @override
  String get skyTimeSunrise => '日出';

  @override
  String get meshtasticJumpToLatest => '跳到最新';

  @override
  String get meshtasticNoMessages => '尚无讯息';

  @override
  String get onboardingPermNotifyDesc => '在地震、天气与灾害发生时，即时推送预警通知。';

  @override
  String get radarTownOutline => '乡镇界线';

  @override
  String get mapLayerStyleSection => '显示样式';

  @override
  String get disasterMapOverlayMenuTooltip => '防灾地图图层';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => '近期听到';

  @override
  String get typhoonLabelSw => '西南侧';

  @override
  String typhoonForecastLead(String hours) {
    return '预测 +$hours 小时';
  }

  @override
  String get changelogTypeStable => '正式版';

  @override
  String get mapLayerSatelliteTransparentClear => '晴空 = 透明,显示底图';

  @override
  String get mapOverlaySectionReference => '参考图层';

  @override
  String get mapLayerSatelliteB02 => 'ひまわり 可见光-绿(B02)';

  @override
  String get weatherRankingEmpty => '目前没有可排序的观测';

  @override
  String get notifySectionOther => '其他';

  @override
  String get weatherRankingCurrent => '当前';

  @override
  String get weatherRankingLatest => '最新';

  @override
  String get weatherRankingPickTime => '选择资料时间';

  @override
  String get weatherRankingRainMissingAt => '此时间没有雨量资料';

  @override
  String weatherRankingMeta(String time, int count) {
    return '资料时间：$time\n共 $count 观测点';
  }

  @override
  String get onboardingTermsAgree => '我已阅读并同意服务条款';

  @override
  String get mapLayerSatelliteTransparentNoVegetation => '< 0.1 = 透明(无植被)';

  @override
  String get notifyOptLocalIntensity4 => '本地震度4以上';

  @override
  String get eewArrived => '已抵达';

  @override
  String get meshtasticNoDevices => '找不到 Meshtastic 裝置';

  @override
  String get mapLayerCategoryLife => '生活';

  @override
  String get reportFilterSortIntensity => '震度';

  @override
  String get meshtasticStateDisconnected => '未連線';

  @override
  String get typhoonIntensityIntense => '强烈台风';

  @override
  String get mapLayerOrderTitle => '调整图层顺序';

  @override
  String get mapLayerShow => '显示图层';

  @override
  String get mapLayerHide => '隐藏图层';

  @override
  String get mapLayerShowAll => '全部显示';

  @override
  String get mapLayerHideAll => '全部隐藏';

  @override
  String get dpmYes => '是';

  @override
  String get meshtasticNoHistory => '历史纪录还不够';

  @override
  String get reportDetailLocalIntensityUnavailable => '没有震度信息';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => '深度';

  @override
  String get onboardingScrollHint => '向下滚动以继续';

  @override
  String get mapNavQpesums => '预报';

  @override
  String get notifyAdvisory => '气象预警';

  @override
  String get reportFilterReset => '重置';

  @override
  String get mapLayerSatelliteMndwi => 'ひまわり 改良水体指数';

  @override
  String get typhoonOverlaySectionStorm => '暴风圈';

  @override
  String get moonPhaseFull => '滿月';

  @override
  String meshtasticBinaryPayload(String size) {
    return '二进制内容 · $size';
  }

  @override
  String get moonPhaseWaningGibbous => '虧凸月';

  @override
  String get replayEewWaiting => '当前重播时间暂无速报资料';

  @override
  String get replayEewRetrying => '速报资料载入失败，正在重试';

  @override
  String get replayEewUnavailable => '速报资料暂时无法取得';

  @override
  String get replayEewNone => '此次重播未检测到速报资料';

  @override
  String get replayEewNoneDetail => '已取样事件开始、中段与结束';

  @override
  String get reportFilterIntensityInfoModernTitle => '新制（2020 起）';

  @override
  String typhoonDataTime(String time) {
    return '资料时间\n$time';
  }

  @override
  String get restroomTypeAccessible => '无障碍厕所';

  @override
  String get moreSectionAbout => '关于';

  @override
  String get meshtasticSelectDevice => '选择装置';

  @override
  String get onboardingIntroBody =>
      'DPIP 是与你并肩的防灾伙伴，整合地震预警、地震报告、天气与各类灾害信息，在关键时刻即时通知你。\n\n• 地震：地震预警、震度速报与详细报告\n• 天气：实时雷雨消息与气象预警\n• 海啸与防灾信息\n\n接下来，我们会请你阅读服务条款，并授权几项权限，让 DPIP 能实时守护你。';

  @override
  String get shelterCapacityLabel => '收容人数';

  @override
  String get reportShareTitle => '地震分享图片';

  @override
  String get reportSharePreview => '地震分享图预览';

  @override
  String get reportSharePreviewUpdating => '地震分享图预览更新中';

  @override
  String get reportShareFormat => '格式';

  @override
  String get reportShareStoryFormat => '限时动态';

  @override
  String get reportSharePostFormat => '社交帖子';

  @override
  String get reportShareLandscapeFormat => '横向图片';

  @override
  String get reportShareMapMode => '地图';

  @override
  String get reportShareTheme => '外观';

  @override
  String get reportShareFollowApp => '跟随应用';

  @override
  String get reportShareNoMap => '无地图';

  @override
  String get reportShareCluster => '聚合';

  @override
  String get reportShareStations => '测站';

  @override
  String get reportShareTowns => '乡镇';

  @override
  String get reportDetailImageSaveSettingsRequired => '请在设置中允许访问照片，然后重新保存。';

  @override
  String get reportDetailImageSaveRestricted => '设备限制了照片访问权限。';

  @override
  String get reportDetailImageSaveUnavailable => '此设备不支持保存到相册。';

  @override
  String get reportShareInstagram => 'Instagram 快拍';

  @override
  String get reportShareInstagramAccessibility => '分享到 Instagram 快拍';

  @override
  String get reportShareInstagramUnavailable => '这台设备目前无法使用 Instagram 快拍。';

  @override
  String get reportShareInstagramOpened => '已打开 Instagram。请在快拍编辑器中确认图片。';

  @override
  String get reportShareInstagramLaunchFailed => '无法打开 Instagram 快拍，请重试。';

  @override
  String get reportShareOtherMethods => '其他分享方式';

  @override
  String get reportShareExporting => '正在导出图片';

  @override
  String get reportShareSend => '分享';

  @override
  String get reportShareCopy => '复制';

  @override
  String get reportShareSave => '保存';

  @override
  String get reportShareCopied => '已复制图片';

  @override
  String get reportShareCopyFailed => '无法复制图片';

  @override
  String get reportShareUnsupportedLanguage => '地震分享图片目前仅支持繁体中文（台湾）。';

  @override
  String get reportShareUnsupportedReport => '这份地震报告缺少可验证的数据，无法生成分享图片。';

  @override
  String get reportShareRendererUnavailable => '此版本无法加载地震分享图片所需的原生库。';

  @override
  String get reportShareRendererIncompatible => '原生函数库不支持此格式。';

  @override
  String get reportShareCoverageTitle => '超出地图支持范围';

  @override
  String get reportShareCoverageMessage => '此地震报告的地图范围超出目前支持区域，你仍可使用信息卡分享地震信息。';

  @override
  String get reportShareSwitchToInformationCard => '切换至 4:5 信息卡';

  @override
  String get reportShareTimeout => '生成分享图片超时，请重试。';

  @override
  String get reportShareRenderFailed => '无法生成地震分享图片，请重试。';

  @override
  String get reportShareExportFailed => '无法打开系统分享，请重试。';

  @override
  String get reportDetailImage => '地震报告图';

  @override
  String get reportDetailIntensityMap => '等震线图';

  @override
  String get reportDetailPgaMap => '峰值地面加速度图';

  @override
  String get reportDetailPgvMap => '峰值地面速度图';

  @override
  String get reportDetailIntensityMapUnavailable => '等震线图尚未提供';

  @override
  String get reportDetailPgaMapUnavailable => '峰值地面加速度图尚未提供';

  @override
  String get reportDetailPgvMapUnavailable => '峰值地面速度图尚未提供';

  @override
  String get reportDetailImageLoadFailed => '图片加载失败，请重试';

  @override
  String get reportDetailImageRetry => '重试';

  @override
  String get meshtasticStateConfiguring => '設定中…';

  @override
  String get typhoonLabelGaleAvg => '七级风平均暴风半径';

  @override
  String get onboardingPermNotify => '通知';

  @override
  String get meshtasticClearMessages => '清除讯息';

  @override
  String get meshtasticNotifyMessages => '新讯息通知';

  @override
  String get defaultMapLayerSettings => '地图默认图层';

  @override
  String get mapRecenterTaiwanTitle => '台湾居中';

  @override
  String get mapRecenterTaiwanSubtitle => '每次进入地图都拉回整个台湾';

  @override
  String get eewSourceSettings => '地震速报来源';

  @override
  String get eewSourceSubtitle => '选择要显示哪些单位发布的地震速报。';

  @override
  String get eewSourceAll => '所有来源';

  @override
  String get eewSourceAllDescription => '显示所有机构发布的地震速报。';

  @override
  String get eewSourceCwaOnly => '仅中央气象署';

  @override
  String get eewSourceCwaOnlyDescription => '只显示中央气象署发布的地震速报。';

  @override
  String get moreSectionNotify => '通知';

  @override
  String get notifyUnavailable => '推送通知尚未就绪，请稍后再试。';

  @override
  String get mapLayerOrderReset => '恢复默认顺序';

  @override
  String get weatherRankingMergeCounty => '县市';

  @override
  String get moreSectionApp => '获取 App';

  @override
  String get moreSectionBeta => '测试版';

  @override
  String get moreAndroidBeta => 'Android 测试版';

  @override
  String get moreTestFlight => 'iOS 测试版（TestFlight）';

  @override
  String get moreSectionPartners => '合作伙伴';

  @override
  String get morePartnersNote => '按合作時間先後排列。感謝這些個人與公司對防災的貢獻，他們讓 DPIP 成為可能。';

  @override
  String get morePartnerGeoscience => '巨科资讯有限公司';

  @override
  String get morePartnerTwds => '台湾数位串流有限公司';

  @override
  String get morePartnerThinktron => '兴创知能股份有限公司';

  @override
  String get morePartnerJimsun => '阿良的嵌入式系统技术学习区';

  @override
  String get reportFilterIntensityInfoLegacyBody => '震度仅 0–7，没有 5弱／5强／6弱／6强。';

  @override
  String get mapLayerSatelliteSst => 'ひまわり 海表温度';

  @override
  String get qpesumsOverlayMenuTooltip => '定量降水预报图层选项';

  @override
  String get mapTimelineFuture => '未来';

  @override
  String get typhoonLegendCircleAvg => '平均圆';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth 公里';
  }

  @override
  String get typhoonLabelSe => '东南侧';

  @override
  String get radarTownOutlineHint => '较细的分区';

  @override
  String eewCountdown(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get typhoonLabelGust => '瞬间最大阵风';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => '使用条款';

  @override
  String get restroomTypeGenderNeutral => '性别友善厕所';

  @override
  String get notifyThunderstorm => '雷雨预警';

  @override
  String get skyTimeGolden => '黄金时刻';

  @override
  String get moonAge => '月齡';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => '选择乡镇后可查看预报';

  @override
  String get mapLayers => '图层';

  @override
  String get mapImmersive => '沉浸式地图';

  @override
  String get mapImmersiveExit => '退出沉浸模式';

  @override
  String get meshtasticHardware => '硬件';

  @override
  String get languageSettings => '语言设置';

  @override
  String get language => '语言';

  @override
  String homeForecastFeelsLike(String temp) {
    return '体感 $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => '对齐报文时间';

  @override
  String get skyTimeDawn => '黎明';

  @override
  String get skyTimeAfternoon => '下午';

  @override
  String get meshtasticLastHeard => '最后听到';

  @override
  String get typhoonWarningTitle => '台风警报';

  @override
  String get moreSourceCode => '源代码';

  @override
  String get mapLayerCategoryWeather => '气象观测';

  @override
  String get mapLayerSatelliteB09 => 'ひまわり 中层水气(B09)';

  @override
  String get windForecastTownOutlineHint => '更细的网格';

  @override
  String get mapLayerSatelliteCloudmask => 'ひまわり 云遮罩';

  @override
  String get mapAppCopyCoordinates => '复制坐标';

  @override
  String get reportFilterIntensityInfoIntro =>
      '中央气象署自 2020 年 1 月 1 日（台北时间）起改用新制震度。';

  @override
  String get mapNavEarthquake => '地震';

  @override
  String get restroomGradeAverage => '普通级';

  @override
  String get mapLayerSatelliteBtdCo2 => 'ひまわり 卷云/云高';

  @override
  String get onboardingPermBackgroundDesc => '选择“始终允许”，关闭应用后也能向你推送本地预警。';

  @override
  String get mapTimelineForecast => '预报';

  @override
  String get restroomTypeLabel => '厕所类型';

  @override
  String get navEarthquake => '地震';

  @override
  String get typhoonOverlayStormL10Tooltip => '十级风风场 + 平均圆（黄）';

  @override
  String get moonPhaseWaxingGibbous => '盈凸月';

  @override
  String get reportDetailTitle => '地震报告';

  @override
  String get moreTremReport => 'TREM 检测报告';

  @override
  String weatherDataTime(String station, String time) {
    return '$station ∙ 资料时间 $time';
  }

  @override
  String get meshtasticNoNodes => '尚未听到任何节点';

  @override
  String get meshtasticViaMqtt => '经 MQTT（互联网）';

  @override
  String get radarCountyOutline => '县市界线';

  @override
  String get commonClose => '关闭';

  @override
  String get restroomGradeLabel => '等级';

  @override
  String get rainIntervalNow => '今日';

  @override
  String get changelogCurrentVersion => '当前版本';

  @override
  String get typhoonLabelPressure => '中心气压';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '放大时显示预测点详细卡片';

  @override
  String get aedOpenRemark => '开放时间备注';

  @override
  String get onboardingPermsBody => '为了在灾害发生的第一时间通知你，请授权以下权限。你可以随时在系统设置中更改。';

  @override
  String get typhoonOverlaySectionWeather => '天气底图';

  @override
  String get notifyOptWeatherLocal => '仅接收当前位置';

  @override
  String get mapNavRain => '雨量';

  @override
  String get moonDays => '天';

  @override
  String mapLegendUnit(String unit) {
    return '单位：$unit';
  }

  @override
  String get weatherModeClear => '晴天';

  @override
  String get meshtasticRadio => '电台';

  @override
  String get commonEmpty => '暂无内容';

  @override
  String get mapLayerSatelliteB01 => 'ひまわり 可见光-蓝(B01)';

  @override
  String get meshtasticExternalPower => '外部供电';

  @override
  String get moonPhaseLastQuarter => '下弦月';

  @override
  String get reportFilterOrderAsc => '升序';

  @override
  String get reportFilterApply => '应用';

  @override
  String get reportDetailImageUnavailable => '报告图尚未提供';

  @override
  String get reportDetailImageSave => '保存图片';

  @override
  String get reportDetailImageSaved => '已保存到相册';

  @override
  String get reportDetailImageSaveFailed => '保存图片失败';

  @override
  String get reportDetailImageSavePermissionDenied => '需要相册权限才能保存图片';

  @override
  String get reportDetailReplay => '重播';

  @override
  String get mapLayerRestroom => '公厕';

  @override
  String get restroomCategoryWelfare => '社福机构、集会场所';

  @override
  String get restroomGradeExcellent => '特优级';

  @override
  String get meshtasticLastSent => '最近送出';

  @override
  String get meshtasticName => '名称';

  @override
  String get meshtasticScan => '掃描';

  @override
  String get mapLayerCategoryForecast => '数值预报';

  @override
  String get meshtasticChannelFailed => '无法设定 DPIP 频道';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get mapLayerSatelliteNdvi => 'ひまわり 植被指数';

  @override
  String get typhoonLegendForecast => '预测路径';

  @override
  String typhoonValueHpa(String n) {
    return '$n 百帕';
  }

  @override
  String get weatherPrecipitation => '降水量';

  @override
  String get moonNextFullMoon => '下次滿月';

  @override
  String get dpmSheetEmpty => '点击地图上的标记查看详情';

  @override
  String get onboardingSkipLeave => '仍要跳过';

  @override
  String get aedPlaceDesc => '放置位置说明';

  @override
  String get onboardingSkipTitle => '尚未完成授权';

  @override
  String get restroomTypeFamily => '亲子厕所';

  @override
  String typhoonValueKm(String n) {
    return '$n 公里';
  }

  @override
  String get onboardingPermBattery => '电池优化白名单';

  @override
  String get typhoonLabelNw => '西北侧';

  @override
  String get moonPhaseWaxingCrescent => '眉月';

  @override
  String get restroomCategoryLeisure => '休闲娱乐场所';

  @override
  String get mapLayerTemperature => '温度';

  @override
  String get aedCategory => '场所分类';

  @override
  String get meshtasticChannels => '频道';

  @override
  String get monitorSpectrogramHint => '有地震？使用频谱图查看';

  @override
  String get monitorWaiting => '等待数据…';

  @override
  String get typhoonOverlayForecastCallouts => '预测点信息';

  @override
  String get reportDetailEpicenter => '震中坐标';

  @override
  String get meshtasticVoltage => '电压';

  @override
  String get mapLayerMeshtasticSubtitle => '电台听到过的 LoRa 网状网路节点';

  @override
  String get mapLayerWind => '风向';

  @override
  String get reportDetailMagnitude => '地震规模';

  @override
  String get reportDetailAreaIntensity => '各地震度';

  @override
  String get rainInterval12h => '12 时';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => '强震监视器';

  @override
  String get onboardingStart => '开始使用';

  @override
  String sponsorPerMonth(String price) {
    return '$price / 月';
  }

  @override
  String get mapLayerPressure => '气压';

  @override
  String get mapLayerSatelliteB04 => 'ひまわり 近红外(B04)';

  @override
  String get mapLayerSatelliteTransparentZero => '零差值 = 透明(无信号)';

  @override
  String get shelterIndoorLabel => '室内收容';

  @override
  String get notifyOptOff => '关闭';

  @override
  String get reportFilterSortTime => '时间';

  @override
  String get mapLayerSatelliteCloudProbablyClear => '可能晴空';

  @override
  String get weatherModeThunderstorm => '雷雨';

  @override
  String get homeViewOnMap => '前往地图察看';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '旧制（2020 以前）';

  @override
  String get typhoonLabelSpeed => '过去移动时速';

  @override
  String mapAppOpenFailed(String app) {
    return '无法打开 $app';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB 合成(JMA 配方)';

  @override
  String get meshtasticReceived => '已接收';

  @override
  String get weatherRankingExtremeLow => '今日最低';

  @override
  String get mapLayerSatelliteB10 => 'ひまわり 低层水气(B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => '可能有云';

  @override
  String get mapLayerSatelliteTransparentNoWater => '≤ 0 = 透明(无水体)';

  @override
  String get shelterCategoryLabel => '适用灾害';

  @override
  String get meshtasticStateConnecting => '連線中…';

  @override
  String get moonTitle => '月亮';

  @override
  String get weatherRankingGust => '阵风';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => '服务器状态';

  @override
  String get notifySectionWeather => '天气';

  @override
  String get meshtasticPreset => '调变预设';

  @override
  String get dataSectionSeismic => '地震';

  @override
  String get changelogBodyEmpty => '此版本没有说明。';

  @override
  String get changelogOpenOnGitHub => '在 GitHub 查看';

  @override
  String get radarGlobalOutline => '国界';

  @override
  String get notifyEew => '紧急地震预警';

  @override
  String get regionNationwide => '全国';

  @override
  String get regionCurrent => '当前位置';

  @override
  String get meshtasticNotConnected => '尚未连线至装置';

  @override
  String get weatherModeSnow => '下雪';

  @override
  String get mapLayerMeshtastic => 'Meshtastic 节点';

  @override
  String get moreDeveloper => '调试信息';

  @override
  String get mapLayerSatelliteB14 => 'ひまわり 长波红外线(B14)';

  @override
  String get meshtasticChannelUse => '频道使用率';

  @override
  String get mapNavLightning => '闪电';

  @override
  String get homeForecastEmpty => '目前没有预报数据';

  @override
  String get sponsorOneTime => '单次支持';

  @override
  String get mapLayerSatelliteBtdSplit => 'ひまわり 分割视窗';

  @override
  String get onboardingPermBackground => '后台定位';

  @override
  String get aedEmergencyPhone => '紧急联络电话';

  @override
  String get dpmOpenInMaps => '打开地图';

  @override
  String get meshtasticNotifyNodes => '新节点通知';

  @override
  String get onboardingPermCriticalDesc => '让危及生命的地震预警，即使在静音或勿扰模式下也能发出声响。';

  @override
  String get mapLayerSatelliteTransparentWarm => '晴空(暖端) = 透明,显示底图';

  @override
  String get meshtasticSent => '已送出';

  @override
  String get homeForecastTitle => '24小时预报';

  @override
  String get typhoonLegendWarningAreas => '警报区域';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '已隐藏 $count 个';
  }

  @override
  String get notifyOptLocalIntensity1 => '本地震度1以上';

  @override
  String get mapTimelinePast => '历史';

  @override
  String get restroomTypeFemale => '女厕所';

  @override
  String get reportListToday => '今天';

  @override
  String get meshtasticTapNode => '点选节点查看详细信息';

  @override
  String get commonLoading => '加载中…';

  @override
  String get typhoonIntensityModerate => '中度台风';

  @override
  String get mapLayerSatelliteAsh => 'ひまわり 火山灰';

  @override
  String get rainInterval3h => '3 时';

  @override
  String get mapLayerCategorySatellite => '卫星';

  @override
  String get meshtasticChannelReady => 'DPIP 频道已就绪';

  @override
  String get mapLayerSatelliteNightmicrophysics => 'ひまわり 夜间微物理';

  @override
  String get typhoonIntensityTd => '热带性低气压';

  @override
  String get reportFilterDate => '日期';

  @override
  String get sponsorRestoreUnavailable => '无法连接到商店，请稍后再试';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '尚未添加常用地区';

  @override
  String get onboardingPermBatteryDesc => '允许 DPIP 在后台持续运行，避免预警延迟或漏收。';

  @override
  String get mapNavDisaster => '防灾';

  @override
  String get radarScanRangeSubtitle => '标示四座雷达实际观测到的范围。';

  @override
  String get aedHoursSunday => '周日开放时间';

  @override
  String get reportDetailOriginTime => '发震时间';

  @override
  String get trendNoData => '没有趋势数据';

  @override
  String get onboardingPermLocation => '定位';

  @override
  String get moreDiscord => 'Discord 社区';

  @override
  String get mapNavPressure => '气压';

  @override
  String get mapLayerSatelliteB13 => 'ひまわり 红外线(B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => '目前没有更新日志';

  @override
  String get reportFilterDateStartNote => '开始日：当日 00:00（台北时间）';

  @override
  String get eewTitle => '地震预警';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '已选 $count/$max';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'ひまわり 二氧化硫/云相';

  @override
  String get meshtasticStateError => '錯誤';

  @override
  String get weatherModeOvercast => '阴天';

  @override
  String get reportDetailDepth => '震源深度';

  @override
  String get typhoonOverlayWarningTooltip => '标示发布台风警报的县市';

  @override
  String get reportFilterDatePick => '选择日期';

  @override
  String get onboardingSkipStay => '返回授权';

  @override
  String get commonFetchFailed => '无法获取数据,请稍后重试';

  @override
  String get shelterOutdoorLabel => '室外收容';

  @override
  String get meshtasticStateConnected => '已連線';

  @override
  String get mapNavRadar => '雷达';

  @override
  String get mapLayerSatelliteCloudClear => '晴空';

  @override
  String eewSummary(String magnitude, String depth) {
    return '震级 $magnitude·深度 $depth 公里';
  }

  @override
  String get locationBannerPermission => '尚未授予定位权限，无法向你所在的区域推送本地预警。';

  @override
  String get typhoonOverlayWeatherNoneTooltip => '不显示雷达或红外线底图';

  @override
  String get radarCountyOutlineHint => '画在回波之上';

  @override
  String get windForecastCountyOutlineHint => '绘制于风场之上';

  @override
  String get homeRainTrendTitle => '近 1 小时降水趋势';

  @override
  String get moonPhaseFirstQuarter => '上弦月';

  @override
  String get mapLayerCategoryTyphoon => '台风';

  @override
  String get meshtasticUtilization => '空中工时（24 小时）';

  @override
  String get restroomTypeMixed => '混合厕所';

  @override
  String get restroomGradeGood => '优等级';

  @override
  String get notifyTsunami => '海啸信息';

  @override
  String get navData => '资料';

  @override
  String get mapLayerSatelliteBtdWvirw => 'ひまわり 过冲云顶';

  @override
  String get meshtasticReadingAge => '数值时间';

  @override
  String get mapAppCallFailed => '此设备无法拨打电话';

  @override
  String get reportFilterAny => '不限';

  @override
  String get weatherRankingMergeTo => '合并至';

  @override
  String get notifyIntensity => '震度速报';

  @override
  String get rainIntervalMenu => '累积时段';

  @override
  String get reportDetailLocalFelt => '小区域有感地震';

  @override
  String get meshtasticDevice => '设备';

  @override
  String get onboardingGrant => '授权';

  @override
  String get weatherModeRain => '雨天';

  @override
  String get shelterVulnerableOkLabel => '适合避难弱者安置';

  @override
  String get stationSheetEmpty => '点选任一测站查看观测值';

  @override
  String get typhoonLegendProbability => '侵袭概率';

  @override
  String get reportFilterMagnitude => '规模';

  @override
  String get skyTimeMorning => '上午';

  @override
  String get experimentalFeatures => '实验性功能';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '再点 $count 下，即可在“实验性功能”显示隐藏选项',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '已在“实验性功能”显示隐藏选项';

  @override
  String get experimentalUnlockAlready => '“实验性功能”已显示隐藏选项';

  @override
  String get onboardingTermsBody =>
      '使用 DPIP 前，请详细阅读以下注意事项：\n\n• 任何信息均应以中央气象署（CWA）发布的内容为准。\n\n• 受网络状态、服务器状态、应用程序状态、上游数据来源状态等因素影响，存在收不到信息的可能，我们会尽力避免此类情况，但不保证一定不会发生。\n\n• 强烈震动有可能比通知更早抵达您所在的位置。\n\n• 地震预警为快速计算的结果，可能存在较大误差，请理解并谨慎使用。\n\n• 任何未获官方认可的行为均可能承担法律风险，请务必遵守相关规定。\n\n此外，为提供本地化预警，本服务会在前台及后台收集并上传您的大致位置与设备推送标识符，仅用于决定应向您推送哪些预警。\n\n点击下方“同意并继续”即表示您已阅读、理解并同意上述事项。';

  @override
  String get reportFilterTitle => '筛选';

  @override
  String get onboardingPermCritical => '重要警告';

  @override
  String get onboardingPermUrgentAndroid => '勿扰模式下的重要通知';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '按需选择可在勿扰模式期间发出的重要通知。静音、音量及当前模式仍会影响声音。';

  @override
  String get permissionGuideUrgentAndroid => '请在频道设置中选择是否允许此通知打断勿扰模式，再返回 DPIP。';

  @override
  String get urgentNotificationBypassesDnd => '勿扰模式期间仍允许通知';

  @override
  String get urgentNotificationFollowsDnd => '遵循勿扰模式';

  @override
  String trendCumulativeTotal(String total) {
    return '累计 $total mm';
  }

  @override
  String get languageName => '简体中文';

  @override
  String get reportListEmptyFiltered => '没有符合条件的地震报告';

  @override
  String get meshtasticExcludeMqtt => '隐藏 MQTT 节点';

  @override
  String get mapNavTyphoon => '台风';

  @override
  String get weatherModeSand => '沙尘';

  @override
  String get notifyReport => '地震报告';

  @override
  String get mapAppCoordinatesCopied => '已复制坐标';

  @override
  String get skyTimeNight => '夜晚';

  @override
  String get sponsorRecommended => '推荐';

  @override
  String get mapLayerSatelliteB15 => 'ひまわり 长波红外线(B15)';

  @override
  String get weatherRankingWind => '风速';

  @override
  String get feedStale => '数据可能已过期';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · $level 级';
  }

  @override
  String get navHome => '主页';

  @override
  String get meshtasticRegionLabel => '地区';

  @override
  String get mapLayerSatelliteCloudtop => 'ひまわり 云顶温度';

  @override
  String get moonTimelineCaption => '月相';

  @override
  String get openSourceLicenses => '开源许可';

  @override
  String get reportFilterSortDepth => '深度';

  @override
  String mapTimelineDataTime(String time) {
    return '资料时间 $time';
  }

  @override
  String get mapTimelineSemanticsLabel => '时间轴';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time，$date';
  }

  @override
  String get radarScanRange => '显示扫描范围';

  @override
  String get meshtasticHopLimit => '跳数上限';

  @override
  String get weatherRankingExtremeHigh => '今日最高';

  @override
  String get sponsorPrivacy => '隐私政策';

  @override
  String get reportDetailLocalIntensity => '所在地的震度';

  @override
  String get mapLayerSatelliteNaturalcolor => 'ひまわり 自然色';

  @override
  String get meshtasticAirtime => '发射占空比';

  @override
  String shelterCapacityValue(int n) {
    return '$n 人';
  }

  @override
  String lightningLegendCc(int minutes) {
    return '云间 · $minutes 分钟内';
  }

  @override
  String get meshtasticSendHint => '要廣播的訊息';

  @override
  String monitorDelay(String value) {
    return '延迟 $value ms';
  }

  @override
  String get dpmNo => '否';

  @override
  String get mapLayerSatelliteB08 => 'ひまわり 上层水气(B08)';

  @override
  String get meshtasticReconnecting => '重新连线中…';

  @override
  String get radarTownOutlineSubtitle => '让乡镇界线在雷达回波下仍然清楚。';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip => '最接近台风报文时间的红外线';

  @override
  String get radarScanRangeHint => '框外空白代表未观测';

  @override
  String typhoonPickerTd(String no) {
    return '热带性低气压 TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'ひまわり 水气';

  @override
  String get regionAddButton => '添加地区';

  @override
  String get regionSearchHint => '搜索县市或乡镇市区';

  @override
  String get regionSearchEmpty => '找不到符合的县市或乡镇市区';

  @override
  String get regionSearchTownHint => '搜索乡镇市区';

  @override
  String get regionSearchTownEmpty => '找不到符合的乡镇市区';

  @override
  String get regionSearchTownsHeader => '乡镇市区';

  @override
  String get displaySettings => '显示设置';

  @override
  String get restroomGradePoor => '不合格';

  @override
  String get restroomCategoryTourist => '观光地区及风景区';

  @override
  String get locationBannerServiceOff => '定位服务已关闭，无法向你所在的区域推送本地预警。';

  @override
  String get mapLayerStyleTooltip => '显示样式';

  @override
  String lightningLegendCg(int minutes) {
    return '对地 · $minutes 分钟内';
  }

  @override
  String get skyTimeAuto => '自动';

  @override
  String get appLogs => '应用日志';

  @override
  String get feedConnecting => '连接中…';

  @override
  String get notifyBannerDisabled => '通知已关闭,将收不到灾害警报。';

  @override
  String get weatherHumidity => '湿度';

  @override
  String typhoonValueMs(String n) {
    return '每秒 $n 公尺';
  }

  @override
  String homeForecastHumidity(String value) {
    return '湿度 $value%';
  }

  @override
  String get meshtasticBusyBody =>
      '请先在另一个 Meshtastic App 中断线。两个 App 同时连同一台设备会互相抢走讯息，导致部分讯息遗失。';

  @override
  String get meshtasticChannelNoSlot => '没有可用的频道空位 — 请先在设备上空出一个';

  @override
  String get restroomCategoryTransport => '交通';

  @override
  String get meshtasticBattery => '电量';

  @override
  String get meshtasticDistance => '距离';

  @override
  String get meshtasticSnrTrend => '信号趋势 (SNR)';

  @override
  String get meshtasticBatteryTrend => '电量趋势';

  @override
  String get typhoonOverlayMenuTooltip => '台风图层选项';

  @override
  String get mapLayerSatelliteBtdOzone => 'ひまわり 对流层顶';

  @override
  String meshtasticRegionMismatch(String region) {
    return '设备地区为 $region — DPIP 需要 TW';
  }

  @override
  String get notifySectionEarthquake => '地震';

  @override
  String get mapLayerDisasterMap => '防灾地图';

  @override
  String get weatherModeFog => '大雾';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => '气象厅灰度惯例：温度越低越白';

  @override
  String get moreAnnouncements => '公告';

  @override
  String get moreTagline => '防灾信息整合平台';

  @override
  String get moreVersionStable => '正式版';

  @override
  String get moreVersionNotes => '本次更新';

  @override
  String get moreVersionNotesHighlightsSubtitle => '这个版本做了哪些改变';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train 重点整理';
  }

  @override
  String get releaseHighlightsTabNormal => '做了哪些改变';

  @override
  String get releaseHighlightsTabAdvanced => '深入技术';

  @override
  String get releaseHighlightsEmpty => '目前没有内容。';

  @override
  String get releaseHighlightsPrev => '上一页';

  @override
  String get releaseHighlightsNext => '下一页';

  @override
  String get releaseHighlightsDone => '完成';

  @override
  String get releaseHighlightsSeeNotes => '查看完整更新日志';

  @override
  String get moreVersionNotesEmpty => '找不到当前版本的更新日志';

  @override
  String get reportNotFound => '找不到这份地震报告';

  @override
  String get moreVersionSnapshot => '測試版';

  @override
  String get mapLayerSatelliteTransparentNoData => '无资料(陆地) = 透明';

  @override
  String get restroomCategoryGovernment => '民众洽公场所';

  @override
  String get typhoonLegendCurrent => '目前中心';

  @override
  String get aedAddress => '地址';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => '测试版';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '震度为 0–4、5弱、5强、6弱、6强、7。筛选滑杆依新制；列表中较早的地震会以旧制标示显示。';

  @override
  String get typhoonOverlayWeatherNone => '无';

  @override
  String get mapLayerStyleGray => '灰度（JMA）';

  @override
  String get weatherModeAuto => '自动';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto（$mode）';
  }

  @override
  String get typhoonLabelProbCircle => '70%概率圆';

  @override
  String get notifyOptAll => '接收全部';

  @override
  String get displayTheme => '主题';

  @override
  String get mapLayerSatelliteB07 => 'ひまわり 短波红外(B07)';

  @override
  String get typhoonLabelDirection => '过去移动方向';

  @override
  String get regionManageTitle => '常用地区';

  @override
  String get regionSaveNote =>
      '通知根据 GPS 或手动设置的所在地发送，常用地区仅供查看信息，不影响通知发送。手动设置的所在地请与实际位置保持一致，以免错过当地通知。';

  @override
  String get typhoonLegendCone => '预测圆锥';

  @override
  String get moreCwaEew => '中央气象署地震预警';

  @override
  String get onboardingPermsTitle => '权限授权';

  @override
  String get mapLayerStyleJma => '云顶强调（JMA）';

  @override
  String get rainInterval10m => '10 分';

  @override
  String get meshtasticConnectAnyway => '仍要连线';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'ひまわり 近红外(B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance => '低反射率/夜间 = 透明,显示底图';

  @override
  String chartHourLabel(int hour) {
    return '$hour时';
  }

  @override
  String get mapLayerShelter => '避难收容场所';

  @override
  String get typhoonOverlayProbabilityTooltip => '显示侵袭概率（隐藏预测圆锥）';

  @override
  String get mapLayerSatelliteNdwi => 'ひまわり 水体指数';

  @override
  String get disasterMapOverlayShelterTooltip => '显示避难收容场所';

  @override
  String get mapNavHumidity => '湿度';

  @override
  String get reportDetailSortByIntensity => '依震度排序';

  @override
  String get homeRainTrendNoData => '无资料';

  @override
  String get mapLayerCategoryRadar => '雷达';

  @override
  String get meshtasticShortName => '简称';

  @override
  String get mapLayerSatelliteAirmass => 'ひまわり 气团';

  @override
  String get dataSectionWeather => '气象';

  @override
  String get aedHoursWeekday => '平日开放时间';

  @override
  String get homeActiveEventsTitle => '生效中事件';

  @override
  String get faq => '常见问题';

  @override
  String eewSerial(int serial) {
    return '第 $serial 报';
  }

  @override
  String get reportFilterSort => '排序方式';

  @override
  String get meshtasticRegionConfirm =>
      '要将这台设备切换为 TW 地区吗？设备会重新启动并短暂断线，上面的其他频道也会一起改变。';

  @override
  String get dataEarthquakeSubtitle => '地震报告';

  @override
  String get typhoonNoActive => '目前无台风';

  @override
  String get mapLayerSatelliteB11 => 'ひまわり 二氧化硫/云相(B11)';

  @override
  String get navEvents => '事件';

  @override
  String get onboardingTermsTitle => '服务条款';

  @override
  String get mapOsmOverlay => '详细地图';

  @override
  String get mapOsmOverlayHint => '显示更完整的道路、建筑和地名';

  @override
  String get mapOsmDetails => '详细设置';

  @override
  String get moreDataSources => '数据来源';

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
    return '已启用 $enabled / 共 $total 个图层';
  }

  @override
  String get mapOsmSurface => '地表';

  @override
  String get mapOsmParks => '公园';

  @override
  String get mapOsmLandUse => '土地利用';

  @override
  String get mapOsmAirportAreas => '机场区域';

  @override
  String get mapOsmWater => '水域';

  @override
  String get mapOsmRivers => '河川';

  @override
  String get mapOsmBoundaries => '边界';

  @override
  String get mapOsmBuildings => '建筑物';

  @override
  String get mapOsmRoads => '道路';

  @override
  String get mapOsmRoadNames => '道路名称';

  @override
  String get mapOsmWaterNames => '水域名称';

  @override
  String get mapOsmPeaks => '山峰';

  @override
  String get mapOsmAirportNames => '机场名称';

  @override
  String get mapOsmPlaceNames => '地名';

  @override
  String get mapOsmPoi => '地标';

  @override
  String get mapOsmHouseNumbers => '门牌号码';

  @override
  String get mapOsmRestoreAll => '全部恢复';

  @override
  String get mapOsmSectionNatural => '地表与自然';

  @override
  String get mapOsmSectionRoadsAndBuildings => '道路与建筑';

  @override
  String get mapOsmSectionLabelsAndPlaces => '地名与标注';

  @override
  String get mapTownLabels => '乡镇名称';

  @override
  String get mapSettingsPanel => '地图设置面板';

  @override
  String get notifySetFailed => '设置失败，请稍后再试。';

  @override
  String get meshtasticDisconnect => '斷線';

  @override
  String get meshtasticUndecoded => '无法解密';

  @override
  String get notifyAnnouncement => '公告';

  @override
  String get onboardingIntroTitle => '欢迎使用 DPIP';

  @override
  String get regionCurrentUnavailable => '目前所在地不在服务范围内';

  @override
  String get languageSystem => '系统默认';

  @override
  String get skyTimeSunset => '日落';

  @override
  String get mapLayerSatelliteDust => 'ひまわり 沙尘';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => '修改';

  @override
  String get weatherDynamicState => '天气动画';

  @override
  String get moonNow => '现在';

  @override
  String get moonSectionAppearance => '外观';

  @override
  String get moonSectionRiseSet => '月出月落';

  @override
  String get moonSectionUpcoming => '接下来';

  @override
  String get moonSectionCalendar => '月历';

  @override
  String get moonDistance => '距离';

  @override
  String get moonKilometres => '公里';

  @override
  String get moonApparentSize => '视直径';

  @override
  String get moonRise => '月出';

  @override
  String get moonSet => '月落';

  @override
  String get moonNextNewMoon => '下次新月';

  @override
  String get moonAlwaysUp => '整日在地平线上';

  @override
  String get moonNoEvent => '当日无';

  @override
  String get sunTitle => '太阳';

  @override
  String get sunSectionDaylight => '日照';

  @override
  String get sunSectionTwilight => '曙暮光';

  @override
  String get sunSectionLight => '光线';

  @override
  String get sunSectionSundial => '日晷';

  @override
  String get sunSectionTerms => '节气';

  @override
  String get sunRise => '日出';

  @override
  String get sunSet => '日落';

  @override
  String get sunNoon => '正午';

  @override
  String get sunDayLength => '白昼长度';

  @override
  String get sunTwilightCivil => '民用';

  @override
  String get sunTwilightNautical => '航海';

  @override
  String get sunTwilightAstronomical => '天文';

  @override
  String get sunGoldenHourMorning => '晨间黄金时刻';

  @override
  String get sunGoldenHourEvening => '昏间黄金时刻';

  @override
  String get sunBlueHour => '蓝调时刻';

  @override
  String get sunEquationOfTime => '均时差';

  @override
  String get sunMinutes => '分';

  @override
  String get solarTermNext => '下一个节气';

  @override
  String get planetsTitle => '行星';

  @override
  String get planetsSectionTonight => '此刻';

  @override
  String get planetUp => '地平线上';

  @override
  String get planetDown => '地平线下';

  @override
  String get planetInGlare => '太近太阳';

  @override
  String get planetMagnitude => '亮度';

  @override
  String get planetElongation => '距日距角';

  @override
  String get planetSky => '时段';

  @override
  String get planetEvening => '昏星';

  @override
  String get planetMorning => '晨星';

  @override
  String get planetDistance => '距离';

  @override
  String get planetAu => '天文单位';

  @override
  String get planetAltitude => '仰角';

  @override
  String get planetMercury => '水星';

  @override
  String get planetVenus => '金星';

  @override
  String get planetMars => '火星';

  @override
  String get planetJupiter => '木星';

  @override
  String get planetSaturn => '土星';

  @override
  String get planetUranus => '天王星';

  @override
  String get planetNeptune => '海王星';

  @override
  String get solarTermVernalEquinox => '春分';

  @override
  String get solarTermPureBrightness => '清明';

  @override
  String get solarTermGrainRain => '谷雨';

  @override
  String get solarTermStartOfSummer => '立夏';

  @override
  String get solarTermGrainFull => '小满';

  @override
  String get solarTermGrainInEar => '芒种';

  @override
  String get solarTermSummerSolstice => '夏至';

  @override
  String get solarTermMinorHeat => '小暑';

  @override
  String get solarTermMajorHeat => '大暑';

  @override
  String get solarTermStartOfAutumn => '立秋';

  @override
  String get solarTermEndOfHeat => '处暑';

  @override
  String get solarTermWhiteDew => '白露';

  @override
  String get solarTermAutumnalEquinox => '秋分';

  @override
  String get solarTermColdDew => '寒露';

  @override
  String get solarTermFrostDescent => '霜降';

  @override
  String get solarTermStartOfWinter => '立冬';

  @override
  String get solarTermMinorSnow => '小雪';

  @override
  String get solarTermMajorSnow => '大雪';

  @override
  String get solarTermWinterSolstice => '冬至';

  @override
  String get solarTermMinorCold => '小寒';

  @override
  String get solarTermMajorCold => '大寒';

  @override
  String get solarTermStartOfSpring => '立春';

  @override
  String get solarTermRainWater => '雨水';

  @override
  String get solarTermAwakeningOfInsects => '惊蛰';

  @override
  String get tonightTitle => '今夜';

  @override
  String get tonightSectionDark => '观测窗口';

  @override
  String get tonightAstronomicalNight => '天文夜';

  @override
  String get tonightNeverDark => '整夜不全暗';

  @override
  String get tonightDarkWindow => '暗窗';

  @override
  String get tonightMoonAllNight => '月亮整夜在天上';

  @override
  String get tonightDarkTotal => '總暗时';

  @override
  String get tonightMoonlight => '月光';

  @override
  String get tonightSectionShowers => '流星雨';

  @override
  String get tonightRadiantDown => '輻射点不升起';

  @override
  String get tonightPerHour => '颗/时';

  @override
  String get tonightSectionSatellites => '卫星过境';

  @override
  String get tonightSectionTargets => '此刻可观测目標';

  @override
  String get showerQuadrantids => '象限儀座';

  @override
  String get showerLyrids => '天琴座';

  @override
  String get showerEtaAquariids => '寶瓶座η';

  @override
  String get showerDeltaAquariids => '寶瓶座δ';

  @override
  String get showerPerseids => '英仙座';

  @override
  String get showerOrionids => '獵戶座';

  @override
  String get showerSouthernTaurids => '金牛座南';

  @override
  String get showerLeonids => '獅子座';

  @override
  String get showerGeminids => '雙子座';

  @override
  String get showerUrsids => '小熊座';

  @override
  String get deepSkyOpenCluster => '疏散星团';

  @override
  String get deepSkyGlobularCluster => '球狀星团';

  @override
  String get deepSkySpiralGalaxy => '螺旋星系';

  @override
  String get deepSkyEllipticalGalaxy => '椭圆星系';

  @override
  String get deepSkyIrregularGalaxy => '不規则星系';

  @override
  String get deepSkyPlanetaryNebula => '行星狀星云';

  @override
  String get deepSkySupernovaRemnant => '超新星遗迹';

  @override
  String get deepSkyEmissionNebula => '发射星云';

  @override
  String get deepSkyReflectionNebula => '反射星云';

  @override
  String get deepSkyAsterism => '星群';

  @override
  String get almanacTitle => '历法';

  @override
  String get almanacSectionToday => '今日';

  @override
  String get almanacGregorian => '西历';

  @override
  String get almanacLunar => '农历';

  @override
  String get almanacYear => '岁次';

  @override
  String get almanacMonthLength => '月大小';

  @override
  String get almanacLongMonth => '三十日';

  @override
  String get almanacShortMonth => '二十九日';

  @override
  String get almanacLeapPrefix => '闰';

  @override
  String get almanacSectionLunarEclipses => '月食';

  @override
  String get almanacSectionSolarEclipses => '日食';

  @override
  String get almanacNoSolarEclipse => '范围內無';

  @override
  String get eclipseTotal => '全食';

  @override
  String get eclipsePartial => '偏食';

  @override
  String get eclipseAnnular => '环食';

  @override
  String get eclipsePenumbral => '半影食';

  @override
  String get zodiacRat => '鼠';

  @override
  String get zodiacOx => '牛';

  @override
  String get zodiacTiger => '虎';

  @override
  String get zodiacRabbit => '兔';

  @override
  String get zodiacDragon => '龙';

  @override
  String get zodiacSnake => '蛇';

  @override
  String get zodiacHorse => '马';

  @override
  String get zodiacGoat => '羊';

  @override
  String get zodiacMonkey => '猴';

  @override
  String get zodiacRooster => '鸡';

  @override
  String get zodiacDog => '狗';

  @override
  String get zodiacPig => '猪';

  @override
  String get tideTitle => '潮汐';

  @override
  String get tideDisclaimer => '仅为天文引潮力，非港口潮汐表。水位請参考气象署公布之潮汐预报。';

  @override
  String get tideSectionNow => '此刻';

  @override
  String get tidePhase => '周期';

  @override
  String get tideSpring => '大潮';

  @override
  String get tideNeap => '小潮';

  @override
  String get tideMiddling => '中潮';

  @override
  String get tideLunarDistanceFactor => '月球引力';

  @override
  String get tideEquilibrium => '平衡潮高';

  @override
  String get tideMetres => '公尺';

  @override
  String get tidePerigeanSpring => '下次近地点大潮';

  @override
  String get tideSectionTurningPoints => '转折点';

  @override
  String get tideHigh => '高';

  @override
  String get tideLow => '低';

  @override
  String get skyChartTitle => '星图';

  @override
  String get skyChartNorth => '北';

  @override
  String get skyChartEast => '东';

  @override
  String get skyChartSouth => '南';

  @override
  String get skyChartWest => '西';

  @override
  String tonightElementAge(int days) {
    return '轨道数据 $days 天前';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leap$month 月 $day 日';
  }

  @override
  String get tonightNoShowers => '目前无流星雨';

  @override
  String get tonightNoPasses => '48 小时内无可见过境';

  @override
  String get tonightSatellitesUnavailable => '无法读取轨道数据';

  @override
  String get tonightNoTargets => '无足够高度的目标';

  @override
  String get skyChartUnavailable => '无法读取星表';

  @override
  String get permissionSettingsTitle => '请到系统设置开启';

  @override
  String get permissionSettingsHint => '返回 App 后会自动重新检查。';

  @override
  String get permissionOpenSettings => '前往设置';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」已被拒绝，系统不会再询问。请到设置中开启。';
  }

  @override
  String get permissionGuideNotification => '请到系统设置中开启通知权限。';

  @override
  String get permissionGuideForegroundLocation => '请到系统设置中开启精确位置权限。';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '请在「$option」中改为「允许所有时间」。';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      '请到系统设置中允许后台执行,避免收到通知时被系统暂停。';

  @override
  String get permissionGuideUnusedPause => '若应用被标记为「未使用」,请在系统设置中改为「允许」。';

  @override
  String get permissionGuideUnusedFreeSpace => '若应用因缓存空间不足被暂停,请清除缓存后重新打开。';

  @override
  String get permissionGuideUnusedRevoke => '若应用权限被撤销,请在系统设置中重新授予。';

  @override
  String get permissionGuideUnusedPlayProtect =>
      '若被 Play 保护机制暂停,请到 Google Play 中检查应用状态。';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '请到「$vendor」的省电设置中,将本应用设为「不限制」。';
  }

  @override
  String get permissionLiveActivities => '实时活动';

  @override
  String get permissionLiveActivitiesDesc =>
      '地震预警发布期间，在锁定屏幕和灵动岛上持续显示最新信息。关闭后仍会照常收到通知。';

  @override
  String get permissionGuideLiveActivities =>
      'iOS 无法直接打开这个开关。接下来会打开「设置」中的 DPIP 页面，请在其中开启「实时活动」。';

  @override
  String get permissionTurnOff => '关闭';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '地震预警发布期间，在状态栏和通知栏持续显示倒计时与最新信息。关闭后仍会照常收到通知。';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS 无法直接打开这个开关。接下来会打开「设置」中的 DPIP 页面，请在其中关闭「实时活动」。';

  @override
  String get permissionGuideLiveUpdate =>
      '请在接下来打开的系统设置页面中，允许 DPIP 显示 Live Update。';

  @override
  String get permissionGuideLiveUpdateOff =>
      '请在接下来打开的系统设置页面中，关闭 DPIP 的 Live Update。';

  @override
  String get permissionSwitchOnTitle => '请到系统设置开启';

  @override
  String get permissionSwitchOffTitle => '请到系统设置关闭';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」只能在系统设置中开启。';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」只能在系统设置中关闭，关闭后仍会照常收到通知。';
  }

  @override
  String get notifyLivePresentationOn => '已开启，点一下前往系统设置关闭';

  @override
  String get notifyLivePresentationOff => '已关闭，点一下前往系统设置开启';

  @override
  String get permissionStillRequired => '仍然需要此权限,请到设置中打开。';

  @override
  String get permissionVerifyManually => '请手动确认此权限已在系统设置中打开。';

  @override
  String get permissionBackgroundLocationOption => '「允许所有时间」';

  @override
  String get displayTextSize => '文字大小';

  @override
  String get displayTextSizeDesc => '只调整应用界面的文字，地图上的文字大小不变。';

  @override
  String get displayTextWeight => '文字粗细';

  @override
  String get displayTextWeightDesc => '文字加粗后通常更容易阅读。';

  @override
  String get displayContrast => '对比度';

  @override
  String get displayContrastDesc => '提高对比度可以让文字与背景分得更清楚。';

  @override
  String get displayColorVision => '色觉调整';

  @override
  String get displayColorVisionDesc => '应用与地图的颜色都会一起调整。';

  @override
  String get displayColorVisionNone => '不调整';

  @override
  String get displayColorVisionProtan => '红色弱';

  @override
  String get displayColorVisionDeutan => '绿色弱';

  @override
  String get displayColorVisionTritan => '蓝黄色弱';

  @override
  String get displayPreviewSample => '地震报告范例';

  @override
  String get displayScaleSmall => '小';

  @override
  String get displayScaleDefault => '默认';

  @override
  String get displayScaleLarge => '大';

  @override
  String get displayScaleHuge => '特大';

  @override
  String get displayWeightNormal => '标准';

  @override
  String get displayWeightMedium => '中等';

  @override
  String get displayWeightBold => '粗体';

  @override
  String get displayContrastStandard => '标准';

  @override
  String get displayContrastMedium => '中等';

  @override
  String get displayContrastHigh => '高';

  @override
  String get meshtasticDirect => '直连';

  @override
  String meshtasticHopsAway(int n) {
    return '$n 跳';
  }

  @override
  String get meshtasticStatRelayShare => '为他人转发';

  @override
  String get meshtasticStatRelayShareHint => '占本机发送量的比例';

  @override
  String get meshtasticStatRelayValue => '转发成功率';

  @override
  String get meshtasticStatRelaySolePath => '经常是唯一路径 — 网络依赖此节点';

  @override
  String get meshtasticStatRelayRedundant => '其他节点也覆盖同样路径';

  @override
  String get meshtasticStatRedundancy => '重复接收';

  @override
  String get meshtasticStatThinEdge => '备援路径少 — 一个中继失效就可能断线';

  @override
  String get meshtasticStatWellCovered => '有多条路径可达';

  @override
  String get meshtasticStatErrorRate => '接收错误率';

  @override
  String get meshtasticStatErrorRateHint => '空中时间不变却升高 = 干扰';

  @override
  String get meshtasticTraceRoute => '追蹤路由';

  @override
  String get meshtasticTracing => '追蹤中…';

  @override
  String get meshtasticTraceUnreadable => '无法解读的回复';

  @override
  String get meshtasticTraceOffline => '未连接至电台';

  @override
  String get meshtasticTraceCooldown => '电台限制每 30 秒一次';

  @override
  String get meshtasticTraceNoReply => '沒有回應 — 超出範圍或金鑰不同';

  @override
  String get meshtasticTraceDirect => '直達 — 中間無中繼';

  @override
  String meshtasticTraceHops(int n) {
    return '$n 跳';
  }

  @override
  String get moreDumpDiagnostics => '转储调试信息及日志';

  @override
  String get moreDumpDiagnosticsHint => '上传后复制链接，附在反馈里就不用贴一整页';

  @override
  String get dumpIncludeSensitive => '包含精确位置';

  @override
  String get dumpIncludeSensitiveHint => '包含日志和后台定位中的坐标；未勾选时将以 null 替代';

  @override
  String get dumpUpload => '上传';

  @override
  String get dumpUploaded => '已上传';

  @override
  String get dumpLinkCopied => '链接已复制到剪贴板';

  @override
  String get dumpCopyAgain => '再复制一次';

  @override
  String get dumpUploadFailed => '上传失败，请稍后再试';

  @override
  String get rainScaleSection => '色阶间距';

  @override
  String get rainScaleFine => '小间距';

  @override
  String get rainScaleCoarse => '大间距';

  @override
  String get notifyTestTitle => '测试通知';

  @override
  String get notifyTestIntro => '点一下就会实际发送该则警报。重大警报会以最大音量播放，并穿透静音与勿扰模式。';

  @override
  String get notifyTestCriticalDenied => '这台设备未允许「重要警告」，重大警报在静音时同样不会发出声音。';

  @override
  String get notifyTestPermissionOff => '通知已关闭，测试不会有任何反应。';

  @override
  String get notifyTestBehaviourOverrides => '会穿透静音与勿扰模式';

  @override
  String get notifyTestBehaviourAlerts => '有声音并弹出横幅，但手机静音时不会响';

  @override
  String get notifyTestBehaviourSounds => '有声音、不弹出横幅，手机静音时不会响';

  @override
  String get notifyTestBehaviourSilent => '无声，只出现在通知中心';

  @override
  String get notifyTestFailed => '无法发送测试通知。';

  @override
  String get notifyTestLiveActivityIos => '实时活动';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      '点一下播放约 30 秒的测试地震，等卡片出现后再到锁定画面或灵动岛查看；震央会标示「（測試）」。';

  @override
  String get notifyTestLiveActivityBackground =>
      'App 在后台时无法开始新的实时活动，请在 App 内等卡片都出现后再离开。';

  @override
  String get notifyTestLiveUpdateHint =>
      '点一下播放约 30 秒的测试地震，到状态栏或通知栏查看；震央会标示「（測試）」。';

  @override
  String get notifyTestScenarioCwaReports => '气象署地震速报';

  @override
  String get notifyTestScenarioCwaUpgrade => '气象署升级为紧急地震速报';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM 精度提升';

  @override
  String get notifyTestScenarioTremLocalOverride => 'TREM 所在地以实时数据估算';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM 无震源参数推定';

  @override
  String get notifyTestScenarioTremFinal => 'TREM 强震到最终报';

  @override
  String get notifyTestScenarioTremCancel => 'TREM 取消报';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM 同时两个地震';

  @override
  String get moreBugReports => '已回报的错误';

  @override
  String get bugTrackerEmpty => '还没有已回报的错误';

  @override
  String get bugTrackerReplies => '回复';

  @override
  String get bugTrackerGoToDiscord => '找不到你的问题？快前往 Discord 回报！';

  @override
  String get bugTrackerNoMatch => '没有符合所选标签的错误回报';

  @override
  String get bugTrackerDeveloper => '开发人员';

  @override
  String get bugTrackerCannotDisplay => '无法显示此内容，请在 Discord 上查看';

  @override
  String get bugTrackerJoinDiscussion => '至 Discord 参与讨论';

  @override
  String get bugTrackerSortLast => '最后讨论';

  @override
  String get bugTrackerSortMostDiscussed => '最多讨论';

  @override
  String get bugTrackerStaff => '工作人员';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return '所在地预估烈度，$intensity。';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return '预估最大烈度，$intensity。';
  }

  @override
  String get eewSpokenAnnouncementTitle => '朗读预估烈度';

  @override
  String get eewSpokenAnnouncementDescription => '打开强震监视器时，先用语音朗读预估烈度，再播放警示音。';

  @override
  String get mapOverlaySectionData => '数据图层';

  @override
  String get radarLightningOverlay => '显示闪电';

  @override
  String get radarLightningOverlayHint => '显示与画面回波同一时间的落雷';

  @override
  String get radarLightningOverlaySubtitle => '在当前的雷达回波上叠加同一时间的闪电落雷。';

  @override
  String get radarWindOverlay => '显示风向';

  @override
  String get radarWindOverlayHint => '显示与画面回波同一时间的测站风向';

  @override
  String get radarWindOverlaySubtitle => '在当前的雷达回波上叠加同一时间的测站风向与风速。';

  @override
  String get moreSectionAccessibility => '无障碍';

  @override
  String get eewSpokenAnnouncementOn => '开启';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '先用语音朗读预估烈度，再播放警示音——警示音会因此延后一句话的长度。';

  @override
  String get eewSpokenAnnouncementOff => '关闭';

  @override
  String get mapLayerTsunami => 'Tsunami';

  @override
  String get tsunamiCurrent => '目前';

  @override
  String get tsunamiHistory => '历史';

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
  String get tsunamiEvent => '事件';

  @override
  String get tsunamiHistoryEmpty => '没有历史海啸事件';

  @override
  String get tsunamiNoCurrent => '最近 7 天没有海啸警报事件';

  @override
  String tsunamiReportNumber(int n) {
    return 'Report $n';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String get mapLayerLocationTrack => '轨迹';

  @override
  String get mapLayerLocationTrackSubtitle => '这部手机去过的地方，只存在本机';

  @override
  String get locationTrackRangeToday => '今天';

  @override
  String get locationTrackRangeDay => '单日';

  @override
  String get locationTrackRangeWeek => '7 天';

  @override
  String get locationTrackRangeMonth => '30 天';

  @override
  String get locationTrackRangeAll => '全部';

  @override
  String locationTrackRangePoints(String count) {
    return '$count 个点';
  }

  @override
  String get locationTrackRangeEmpty => '这段期间没有记录';

  @override
  String get locationTrackLocalOnly => '只存在这部手机上，不会上传。卸载 App 或清除 App 数据后就会消失。';

  @override
  String get locationTrackEmpty => '还没有轨迹';

  @override
  String get locationTrackEmptyBody => '允许后台定位后，这部手机会自动记录移动轨迹。';

  @override
  String get locationTrackStorage => '存储空间';

  @override
  String locationTrackStored(String count, String size) {
    return '已存储 $count 个点 · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return '最早一点：$date';
  }

  @override
  String locationTrackLatest(String time) {
    return '最新一点：$time';
  }

  @override
  String get locationTrackCapacity =>
      '最多保留 50 MB，约可存 300 万个点以上；按一般每天 100–300 个点估算，大约是数十年的记录。存满后会先删除最旧的点。';

  @override
  String locationTrackGapNote(int hours) {
    return '相隔超过 $hours 小时的点不会连线。';
  }

  @override
  String get locationTrackClear => '清除轨迹';

  @override
  String get locationTrackClearConfirm => '这部手机上记录的所有轨迹都会被删除，且无法恢复。';

  @override
  String get locationTrackCleared => '已清除轨迹';

  @override
  String get locationTrackLegendNewer => '较新';

  @override
  String get locationTrackLegendOlder => '较旧';

  @override
  String get locationTrackLegendLatest => '最新位置';

  @override
  String get locationTrackLegendStay => '停留地点';

  @override
  String get locationTrackTimelineSection => '时间轴';

  @override
  String get locationTrackMetricDistance => '移动距离';

  @override
  String get locationTrackMetricPlaces => '停留地点';

  @override
  String get locationTrackMetricMoving => '移动时间';

  @override
  String get locationTrackStayLabel => '停留地点';

  @override
  String locationTrackStayDuration(String duration) {
    return '停留 $duration';
  }

  @override
  String get locationTrackTripWalking => '步行';

  @override
  String get locationTrackTripCycling => '骑行';

  @override
  String get locationTrackTripDriving => '移动';

  @override
  String get locationTrackPrevDay => '前一天';

  @override
  String get locationTrackNextDay => '后一天';

  @override
  String get locationTrackPickDate => '选择日期';

  @override
  String get locationTrackRecenter => '显示全部轨迹';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours 小时 $minutes 分';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours 小时';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get locationTrackDurationUnderMinute => '不到 1 分钟';

  @override
  String get locationTrackDayEmptyAction => '查看最近 7 天';

  @override
  String get locationTrackMoreActions => '更多选项';

  @override
  String get locationTrackExportCsvGz => '导出轨迹 (.csv.gz)';

  @override
  String get locationTrackImportMerge => '导入并合并轨迹';

  @override
  String get locationTrackExportFailed => '导出轨迹失败';

  @override
  String locationTrackImportMerged(String added, String total) {
    return '已合并 $added 个新点（共 $total 个点）';
  }

  @override
  String get locationTrackImportEmpty => '文件中没有有效的轨迹数据';

  @override
  String get locationTrackImportFailed => '导入轨迹失败';

  @override
  String get eewCancelled => '已取消';

  @override
  String get eewCancelledNotice => '发布单位已取消此速报';

  @override
  String get eewFeedDown => '地震速报连接中断，正在重新连接…';

  @override
  String get notifyPresetSection => '快速设置';

  @override
  String get notifyPresetRecommended => '推荐';

  @override
  String get notifyPresetRecommendedDescription =>
      '本地的地震、天气与防灾警讯，以及海啸消息与公告；略过与震度速报重复的地震报告';

  @override
  String get notifyPresetAll => '全部';

  @override
  String get notifyPresetAllDescription => '每个频道都接收全部，包括全台各地的地震';

  @override
  String get notifyPresetEmergencyOnly => '仅紧急';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '只在关乎安全时通知：本地震度 4 以上的地震预警、本地的天气与防灾警讯，以及海啸警报';

  @override
  String get notifyPresetCustom => '自定义';

  @override
  String get notifyPresetCustomDescription => '在下方逐项调整各频道';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '应用“$preset”？';
  }

  @override
  String get notifyPresetConfirmBody => '下方每个频道都会改成这个组合，取代你逐项调整的设置。';

  @override
  String get notifyPresetApply => '应用';

  @override
  String get notifyPresetApplying => '正在应用…';

  @override
  String get onboardingNotifyTitle => '通知偏好';

  @override
  String get onboardingNotifyBody => '先选一个起点，之后随时可以在“通知设置”中逐项调整。每个选项都会保留地震预警。';

  @override
  String get onboardingNotifySkip => '跳过，稍后再设置';

  @override
  String get seismometerTitle => '地震仪';

  @override
  String get seismometerIntensity => '计测震度';

  @override
  String seismometerCalibrating(int seconds) {
    return '校正中，请保持手机静止（$seconds 秒）';
  }

  @override
  String seismometerBuffering(int percent) {
    return '累积数据中 $percent%';
  }

  @override
  String get seismometerMeasuring => '测量中';

  @override
  String get seismometerUnavailable => '这台设备没有可用的加速度计';

  @override
  String get seismometerSessionMax => '最大震度';

  @override
  String get seismometerAcceleration => '加速度';

  @override
  String get seismometerPeakAcceleration => '最大加速度';

  @override
  String get seismometerSampleRate => '采样率';

  @override
  String get seismometerReset => '重置';

  @override
  String get seismometerDisclaimer =>
      '请将手机平放在稳固的平面上。手机传感器精度有限，测量结果仅供参考，不代表中央气象署发布的震度。';

  @override
  String get seismometerAlgorithm => '依 ES-Net 的 JMA 计测震度算法计算';

  @override
  String get waveformLayerSubtitle => '测站最近 5 分钟的实时波形与频谱';

  @override
  String get waveformBand => '垂直向速度，1–10 Hz 滤波';

  @override
  String waveformBehind(int seconds) {
    return '延迟 $seconds 秒';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': '与那国岛',
      'ISG': '石垣岛',
      'JMJ2': '宫古岛',
      'JOW': '冲绳',
      'HKPS': '香港',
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
  String get waveformMore => '用 QuakeNeko 查看更多';

  @override
  String get waveformTrace => '波形';

  @override
  String get waveformSpectrogram => '频谱图';

  @override
  String get waveformQuiet => '弱';

  @override
  String get waveformStrong => '强';

  @override
  String get waveformUsual => '平时';

  @override
  String get waveformDotEmpty => '无数据';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$station$plot，最近 5 分钟';
  }

  @override
  String waveformNewest(String time) {
    return '最新数据 $time';
  }

  @override
  String get waveformNoData => '这个测站目前没有发送数据';

  @override
  String get waveformNoStations => '目前没有测站在发送数据';

  @override
  String get waveformDisclaimer => '这是仪器数据，仅供参考，不是官方的地震报告或警报。';

  @override
  String get trendRainPastHour => '过去 1 小时雨量';

  @override
  String get trendRainHourLastReading => '截至该小时最后一笔的 1 小时雨量';

  @override
  String get experimentalCategorySound => '音效';

  @override
  String get experimentalCategoryGraphics => '图形';

  @override
  String get experimentalCategoryTools => '工具';

  @override
  String get experimentalSeismometer => '地震仪';

  @override
  String get experimentalSeismometerSubtitle => '在资料标签页显示地震仪';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa 离线通讯（开发中）';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic 仍在开发中';

  @override
  String get experimentalMeshtasticWarningBody =>
      '这是尚未完善的功能，可能出现问题或无法使用。开启后“更多”中会出现 Mesh 入口，地图也会多一个 Mesh 图层。';

  @override
  String get experimentalMeshtasticWarningConfirm => '仍要开启';

  @override
  String get aiChatTitle => 'AI 助手';

  @override
  String get aiChatNew => '新对话';

  @override
  String get aiChatAbout => '说明';

  @override
  String get aiChatInputHint => '问问地震、天气或台风…';

  @override
  String get aiChatSend => '发送';

  @override
  String get aiChatStop => '停止';

  @override
  String get aiChatDisclaimer => 'AI 可能出错，紧急时请以官方警报为准。';

  @override
  String get aiChatEmptyTitle => '想了解什么？';

  @override
  String get aiChatSuggestionQuakes => '最近有地震吗？';

  @override
  String get aiChatSuggestionRain => '我这里今天会下雨吗？';

  @override
  String get aiChatSuggestionTyphoon => '现在有台风吗？';

  @override
  String get aiChatSuggestionAlerts => '目前有哪些灾害警报？';

  @override
  String get aiChatThinking => '思考中…';

  @override
  String get aiChatWaiting => '等待回复…';

  @override
  String get aiChatStopped => '已停止';

  @override
  String get aiChatOpenSettings => '打开设置';

  @override
  String get aiChatCopied => '已复制';

  @override
  String get aiChatSetupTitle => '尚未设置 AI 服务';

  @override
  String get aiChatSetupBody => '填入你自己的 AI 服务网址、密钥和模型即可开始。';

  @override
  String get aiChatSetupAction => '前往设置';

  @override
  String get aiIntroTitle => 'AI 助手';

  @override
  String get aiIntroBody => '问问最近的地震、明天的天气或台风动态。AI 会先实时查询 DPIP 的数据，再用你的语言回答。';

  @override
  String get aiIntroOwnKeyTitle => '使用你自己的 AI 服务';

  @override
  String get aiIntroOwnKeyBody =>
      '填入任何兼容 OpenAI 格式、支持工具调用的 AI 服务网址和密钥，例如 OpenAI、Google Gemini、Anthropic、OpenRouter。用量和费用由你的 AI 服务计算。';

  @override
  String get aiIntroLocalTitle => '密钥只保存在这部手机上，对话不会保存';

  @override
  String get aiIntroLocalBody =>
      'API 密钥保存在系统的密钥库（iOS 钥匙串、Android Keystore），不会上传到 ExpTech，也不会随备份恢复到其他手机。对话不会被保存，关闭 App 后就会消失。';

  @override
  String get aiIntroDataTitle => '数据如何传送';

  @override
  String get aiIntroDataBody =>
      '你的问题会从手机直接发送到你设置的 AI 服务，不经过 ExpTech。AI 需要数据时，App 会向 DPIP 的公开数据服务器查询，只发送查询条件（例如地区代码或日期），不包含密钥和对话。为了知道“我这里”是哪里，你在 App 里的所在地和收藏的乡镇（只有名称和代码）会一并告诉 AI。';

  @override
  String get aiIntroCautionTitle => 'AI 可能出错';

  @override
  String get aiIntroCautionBody =>
      'AI 的回答仅供参考。可能有危险时，请先保护自己，并以中央气象署和政府发布的官方警报与指示为准。';

  @override
  String get aiIntroMcpTitle => '自己动手做';

  @override
  String get aiIntroMcpBody =>
      'DPIP 的数据也以 MCP 服务器形式开放，只读、无需密钥。可以接入 Claude、ChatGPT 或其他支持 MCP 的工具，做出你自己的应用。';

  @override
  String get aiIntroStart => '开始设置';

  @override
  String get aiMcpTitle => 'DPIP MCP 服务器';

  @override
  String get aiMcpBody => '支持 Streamable HTTP 的 MCP 客户端都可以直接使用这个网址。';

  @override
  String get aiMcpCopyUrl => '复制网址';

  @override
  String get aiMcpCopyConfig => '复制配置示例';

  @override
  String get aiMcpCopied => '已复制';

  @override
  String get aiSettingsTitle => 'AI 设置';

  @override
  String get aiSettingsService => 'AI 服务';

  @override
  String get aiSettingsServiceBody =>
      '任何兼容 OpenAI 格式（/chat/completions）并支持工具调用的服务都可以。点按下方的服务会自动填入网址。';

  @override
  String get aiSettingsBaseUrl => 'API 网址';

  @override
  String get aiSettingsBaseUrlHelper => 'API 的根网址，通常以 /v1 结尾。';

  @override
  String get aiSettingsUrlEmpty => '请输入网址';

  @override
  String get aiSettingsUrlInvalid => '这不是有效的网址';

  @override
  String get aiSettingsUrlInsecure =>
      '请使用 https://。只有连接这部手机本身（localhost）时才能用 http://。';

  @override
  String get aiSettingsApiKey => 'API 密钥';

  @override
  String get aiSettingsApiKeyHelper => '只保存在这部手机的系统密钥库。不需要密钥的服务可以留空。';

  @override
  String get aiSettingsApiKeySaved => '已保存密钥。留空则保留原来的密钥；更换服务网址后会删除。';

  @override
  String get aiSettingsShowKey => '显示密钥';

  @override
  String get aiSettingsHideKey => '隐藏密钥';

  @override
  String get aiSettingsRemoveKey => '删除已保存的密钥';

  @override
  String get aiSettingsKeyRemoved => '已删除密钥';

  @override
  String get aiSettingsModel => '模型';

  @override
  String get aiSettingsModelHelper =>
      '需要支持工具调用（function calling）的模型。点按右侧按钮可获取服务的模型列表。';

  @override
  String get aiSettingsModelEmpty => '请输入或选择模型';

  @override
  String get aiSettingsFetchModels => '获取模型列表';

  @override
  String get aiSettingsFilterModels => '搜索模型';

  @override
  String get aiSettingsNoModels => '这个服务没有列出任何模型，请直接输入名称。';

  @override
  String get aiSettingsSave => '保存';

  @override
  String get aiSettingsSaved => '已保存';

  @override
  String get aiSettingsSaveFailed => '无法保存设置，请再试一次。';

  @override
  String get aiSettingsPrivacy => '隐私';

  @override
  String get aiSettingsPrivacyBody =>
      '密钥只保存在这部手机的系统密钥库，不会上传到 ExpTech。对话只在手机和你的 AI 服务之间传送，不会被保存。AI 查询数据时，只有查询条件会发送到 DPIP 的数据服务器。';

  @override
  String get aiSettingsForget => '清除所有 AI 设置';

  @override
  String get aiSettingsForgetTitle => '清除 AI 设置？';

  @override
  String get aiSettingsForgetBody => '将从这部手机删除网址、模型和密钥。';

  @override
  String get aiSettingsForgetConfirm => '清除';

  @override
  String get aiSettingsForgotten => '已清除 AI 设置';

  @override
  String get aiToolEarthquake => '地震数据';

  @override
  String get aiToolWeather => '天气数据';

  @override
  String get aiToolTyphoon => '台风数据';

  @override
  String get aiToolTsunami => '海啸数据';

  @override
  String get aiToolNotices => '灾害通知';

  @override
  String get aiToolPlaces => '地点';

  @override
  String get aiToolTimeline => '数据时间';

  @override
  String get aiToolOther => '数据';

  @override
  String aiToolRunning(String subject) {
    return '正在查询$subject…';
  }

  @override
  String aiToolDone(String subject) {
    return '已查询$subject';
  }

  @override
  String aiToolFailed(String subject) {
    return '$subject查询失败';
  }

  @override
  String get aiErrorUnauthorized => 'API 密钥无效、已过期，或没有使用此模型的权限。';

  @override
  String get aiErrorNotFound => '找不到 API 或模型，请检查网址和模型名称。';

  @override
  String get aiErrorRateLimited => '已达到 AI 服务的速率限制或额度上限，请稍后再试或检查套餐。';

  @override
  String get aiErrorRejected => 'AI 服务拒绝了这个请求，所选模型可能不支持工具调用。';

  @override
  String get aiErrorServer => 'AI 服务暂时出错，请稍后再试。';

  @override
  String get aiErrorNetwork => '无法连接 AI 服务，请检查网络。';

  @override
  String get aiErrorTimeout => 'AI 服务太久没有响应。';

  @override
  String get aiErrorBadResponse => '无法识别 AI 服务的响应，这个网址可能不是兼容 OpenAI 格式的 API。';

  @override
  String get aiErrorToolsUnavailable => '暂时无法连接 DPIP 数据服务器，请稍后再试。';

  @override
  String get aiErrorTooManySteps => 'AI 查询了太多次数据仍没有结论，请把问题问得更具体。';

  @override
  String aiErrorServiceSaid(String detail) {
    return '服务返回：$detail';
  }

  @override
  String get locationModeTitle => '所在地与通知区域';

  @override
  String get locationModeAuto => '自动（GPS 定位）';

  @override
  String get locationModeAutoSubtitle => '根据手机的位置决定所在地与通知区域，移动时自动更新。建议使用。';

  @override
  String get locationModeManual => '手动指定乡镇';

  @override
  String get locationModeManualSubtitle => '固定使用你选择的乡镇，并停用 GPS。';

  @override
  String locationModeManualSummary(String place) {
    return '手动：$place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '当前为手动设置。所在地与所有通知都固定在$place，GPS 已停用；你不在这里时，可能收不到所在地的紧急警报。';
  }

  @override
  String get locationModeSwitchToAuto => '切回自动（GPS）';

  @override
  String get locationModeChangeTown => '更改乡镇';

  @override
  String get locationModeWarningTitle => '除非必要，请勿手动设置';

  @override
  String get locationModeWarningGpsOff => 'GPS 会停用，所在地不再随你移动';

  @override
  String get locationModeWarningFixedTown => '地震速报、海啸、警特报等所有通知，都只按你选择的乡镇发送';

  @override
  String get locationModeWarningMayMiss => '不在这个乡镇时，可能收不到所在地的紧急警报';

  @override
  String get locationModeWarningHint => '除非手机无法定位，否则请保持自动。';

  @override
  String get locationModeWarningAcknowledge => '我了解手动设置可能让我收不到所在地的紧急警报';

  @override
  String get locationModeWarningContinue => '仍要手动设置';

  @override
  String get locationModeKeepAuto => '保持自动';

  @override
  String get locationModePickTownTitle => '选择乡镇';

  @override
  String get locationModeSwitchedToAuto => '已切回自动，改用 GPS 定位';

  @override
  String get homeManualLocationHint => '所在地为手动设置，点此可切回自动';

  @override
  String locationModeWarningDismiss(int days) {
    return '关闭，$days 天后再提醒';
  }

  @override
  String get locationModeManualBadge => '所在地为手动设置';

  @override
  String get eventHazardEarthquake => '地震';

  @override
  String get eventHazardTsunami => '海啸';

  @override
  String get eventHazardWind => '强风';

  @override
  String get eventHazardHeavyRain => '暴雨';

  @override
  String get eventHazardFlood => '内涝';

  @override
  String get eventHazardRiverRise => '河流水位';

  @override
  String get eventHazardDamRelease => '水库泄洪';

  @override
  String get eventHazardSwell => '大浪';

  @override
  String get eventHazardDebrisFlow => '泥石流';

  @override
  String get eventHazardLandslideDam => '堰塞湖';

  @override
  String get eventHazardThunderstorm => '雷雨';

  @override
  String get eventHazardFog => '大雾';

  @override
  String get eventHazardRoadClosure => '道路封闭';

  @override
  String get eventHazardAnnouncement => '公告';

  @override
  String get eventHazardClosure => '停工停课';

  @override
  String get eventHazardOther => '其他';

  @override
  String get eventStatusCancelled => '已撤销';

  @override
  String get eventStatusOpenEnded => '结束时间未定';

  @override
  String get eventStatusActive => '进行中';

  @override
  String get eventStatusEnded => '已结束';

  @override
  String eventReportSerial(int serial) {
    return '第 $serial 报';
  }

  @override
  String get eventReportKindIssue => '发布';

  @override
  String get eventReportKindUpdate => '更新';

  @override
  String get eventReportKindCorrect => '已更正';

  @override
  String get eventReportKindCancel => '撤销';

  @override
  String get eventReportKindUnknown => '未知';

  @override
  String get eventDetailTitle => '事件详情';

  @override
  String get eventDetailReports => '历次报告';

  @override
  String eventDetailEnds(String time) {
    return '结束时间：$time';
  }

  @override
  String get eventDetailEndsUndetermined => '未定';

  @override
  String get eventDetailShowOriginal => '显示原文';

  @override
  String get eventDetailShowTranslation => '显示译文';

  @override
  String eventDetailShowAll(int count) {
    return '显示全部（$count）';
  }

  @override
  String get eventDetailShowLess => '收起';

  @override
  String get eventDetailEewLatest => '最新推估';

  @override
  String get eventDetailIntensityByArea => '各地震度';

  @override
  String get eventDetailMissingStations => '未回传的测站';

  @override
  String get eventDetailTsunamiByArea => '各地区预估';

  @override
  String get eventDetailTsunamiObserved => '实际观测';

  @override
  String get eventDetailAffectedAreas => '影响地区';

  @override
  String get eventDetailStations => '测站';

  @override
  String get eventFactMagnitude => '规模';

  @override
  String get eventFactDepth => '深度';

  @override
  String get eventFactMaxIntensity => '最大震度';

  @override
  String get eventFactEpicenter => '震中';

  @override
  String get eventFactOriginTime => '发震时间';

  @override
  String get eventFactSerial => '报数';

  @override
  String get eventFactWaveHeight => '浪高';

  @override
  String get eventFactArrivalTime => '到达时间';

  @override
  String get eventFactRainfall => '小时雨量';

  @override
  String get eventFactWindSpeed => '风速';

  @override
  String get eventFactGust => '阵风';

  @override
  String get eventFactVisibility => '能见度';

  @override
  String get eventFactWaterLevel => '水位';

  @override
  String get eventFactWarningLevel => '警戒水位';

  @override
  String get eventFactLightningStrikes => '雷击次数';

  @override
  String get eventFactRoad => '道路';

  @override
  String get eventFactLocation => '地点';

  @override
  String get eventFactStation => '测站';

  @override
  String get eventUntranslatedTag => '尚未翻译';

  @override
  String get eventUntranslatedNotice => '这则还没有翻译成你使用的语言，先显示中文原文。';

  @override
  String get liveUpdateChannelName => '地震预警实时动态';

  @override
  String get liveUpdateChannelDescription => '在状态栏持续显示最新一报与震波抵达倒计时，不会发出声音。';

  @override
  String get liveUpdateKindWarning => '紧急地震预警';

  @override
  String get liveUpdateKindForecast => '地震预警';

  @override
  String get liveUpdateKindCancelled => '取消报';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial(最终)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial(取消)';
  }

  @override
  String get liveUpdateSourceCwa => '气象署';

  @override
  String get liveUpdatePrecisionUsable => '精度可用';

  @override
  String get liveUpdatePrecisionLow => '精度低';

  @override
  String get liveUpdatePrecisionAssumed => '假定震源';

  @override
  String get liveUpdateNoSourceParameters => '无震源参数推定';

  @override
  String get liveUpdateLocalRealtime => '所在地・实时';

  @override
  String get liveUpdateMaxEstimate => '最大预估';

  @override
  String get liveUpdateArrived => '抵达';

  @override
  String get liveUpdateCancelledChip => '取消';

  @override
  String get liveUpdateNotProvided => '未提供';

  @override
  String get liveUpdateNoteCancelled => '刚刚的紧急地震预警已被取消';

  @override
  String get liveUpdateNoteFinal => '请注意今后的信息。';

  @override
  String get liveUpdateNoteSevere => '紧急地震预警的特别警报，请注意自身安全。';

  @override
  String get liveUpdateNoteFirstAlert => '紧急地震预警已发布，请警惕强烈震动。';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '因检测到较大的加速度，故预估震度 $intensity。';
  }

  @override
  String get liveUpdateNoteDirect => '根据实时数据，直接估算的预估震度。';

  @override
  String get liveUpdateNoteLowPrecision => '仅使用了有限数量的观测点，地震震中的精度可能较低。';

  @override
  String get liveUpdateDisclaimer => '最终结果应以气象署发布的内容为准';

  @override
  String get liveUpdateIntensityLevelSuffix => '级';

  @override
  String get liveUpdateIntensityLowerSuffix => '弱';

  @override
  String get liveUpdateIntensityUpperSuffix => '强';

  @override
  String get liveUpdateArrivalLabel => '抵达';

  @override
  String get notifyVolumeSection => '音量';

  @override
  String get notifyVolumeExplain =>
      '闹钟音量在手机静音或振动时通常仍会响；通知音量跟随手机的通知音量，静音或振动时不会响。';

  @override
  String get notifyVolumeChoiceAlarm => '闹钟音量';

  @override
  String get notifyVolumeChoiceNotification => '通知音量';

  @override
  String get notifyVolumeChoiceByLevel => '按警报等级';

  @override
  String get notifyVolumeChoiceByLevelDetail => '重大警报用闹钟音量，其他用通知音量';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume（默认）';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => '露点';

  @override
  String get homeDetailRainChance => '降雨概率';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '最高 $pop% · 平均湿度 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '降雨高峰 $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return '最强风 $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return '体感 $min°–$max°';
  }

  @override
  String get homeDetailElevation => '海拔';

  @override
  String homeDetailBeaufort(String level) {
    return '$level 级';
  }

  @override
  String get moreSectionAccount => '账号';

  @override
  String get accountTitle => 'ExpTech 账号';

  @override
  String get accountSignedOut => '未登录';

  @override
  String get accountOptional => '登录是可选的。地震速报、天气和通知不需要账号也能使用。';

  @override
  String get accountSignIn => '登录或注册';

  @override
  String get accountSigningIn => '登录中…';

  @override
  String get accountSignInHint => '会打开浏览器。输入邮箱和收到的验证码即可，不需要密码。第一次登录会创建账号。';

  @override
  String accountUserId(String id) {
    return '用户 ID $id';
  }

  @override
  String get accountManage => '管理账号';

  @override
  String get accountDelete => '删除账号';

  @override
  String get accountDeleteHint => '会打开网页，在那里完成删除。';

  @override
  String get accountSignOut => '退出登录';

  @override
  String get accountSignOutTitle => '要退出 ExpTech 账号吗？';

  @override
  String get accountSignOutBody => '会从这部手机移除登录信息，并撤销这部手机的访问权限。';

  @override
  String get accountSignOutNotRevoked =>
      '已在这部手机退出登录，但连不上服务器，无法撤销访问权限。你可以到账号管理页删除名为“DPIP”的 Token。';

  @override
  String get accountErrorNetwork => '连不上登录服务器，请检查网络后再试一次。';

  @override
  String get accountErrorServer => '登录服务器出现问题，请稍后再试。';

  @override
  String get accountErrorRejected => '登录没有完成，请再试一次。';

  @override
  String get accountErrorTooManyTokens =>
      '这个账号的 API Token 数量已达上限。请到账号管理页删除不用的 Token，再登录一次。';

  @override
  String get accountErrorNoBrowser => '无法打开浏览器。';

  @override
  String get accountErrorStorage => '这部手机无法安全保存登录信息，所以没有登录。';

  @override
  String get accountErrorExpired => '登录已失效，请重新登录。';

  @override
  String get mapEventNoArea => '这则事件没有可标示的范围';

  @override
  String get mapEventAreaFailed => '无法加载事件范围';

  @override
  String yearReviewTitle(int year) {
    return '你的 $year 年度回顾';
  }

  @override
  String get yearReviewBannerSubtitle => '看看这一年你在 DPIP 留下的足迹';

  @override
  String get yearReviewClose => '关闭';

  @override
  String yearReviewIntroHeadline(int year) {
    return '你的 $year 年度回顾';
  }

  @override
  String get yearReviewIntroBody => '这一年，DPIP 陪你掌握每一次地震与天气变化。';

  @override
  String get yearReviewTapHint => '轻触继续';

  @override
  String get yearReviewPrivacyNote => '本地数据不会上传到服务器。';

  @override
  String get yearReviewUsageTitle => '使用回顾';

  @override
  String get yearReviewUsageEmpty => '还没有使用记录，明年见。';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return '从 $date 开始记录，明年见。';
  }

  @override
  String get yearReviewUsageOpens => '开启次数';

  @override
  String get yearReviewUsageActiveDays => '使用天数';

  @override
  String get yearReviewUsageMinutes => '使用时间';

  @override
  String get yearReviewUsageBusiestHour => '最常开启的时段';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => '最常浏览';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => '走过的地方';

  @override
  String get yearReviewTrackEmpty => '开启后台定位后才会记录足迹';

  @override
  String get yearReviewTrackKmLabel => '移动距离（公里）';

  @override
  String yearReviewTrackLoop(String laps) {
    return '相当于环岛 $laps 圈';
  }

  @override
  String get yearReviewTrackPlaces => '造访地点';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => '定位点';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => '最常出门的月份';

  @override
  String yearReviewTrackMonth(int month) {
    return '$month 月';
  }

  @override
  String get yearReviewTrackNorth => '最北';

  @override
  String get yearReviewTrackSouth => '最南';

  @override
  String get yearReviewTrackEast => '最东';

  @override
  String get yearReviewTrackWest => '最西';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => '有感地震';

  @override
  String get yearReviewQuakesEmpty => '设定所在地后即可查看';

  @override
  String get yearReviewQuakesFelt => '震度 1 以上的次数';

  @override
  String get yearReviewQuakesNone => '这一年没有感地震记录';

  @override
  String get yearReviewQuakesMaxIntensity => '最大震度';

  @override
  String get yearReviewQuakesStrongest => '最强的一次';

  @override
  String get yearReviewQuakesMagnitudeLabel => '规模';

  @override
  String yearReviewQuakesCity(String city) {
    return '以 $city 计算';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return '你的 $year 与 DPIP';
  }

  @override
  String get yearReviewSummaryOpens => '开启次数';

  @override
  String get yearReviewSummaryDistance => '移动距离';

  @override
  String get yearReviewSummaryQuakes => '有感地震';

  @override
  String get yearReviewSummaryNoData => '尚无资料';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km 公里';
  }

  @override
  String get yearReviewShare => '分享';

  @override
  String get yearReviewShareFailed => '分享失败，请再试一次';

  @override
  String yearReviewShareSubject(int year) {
    return '我的 $year 年度回顾';
  }

  @override
  String get yearReviewPlacesTitle => '待过的地方';

  @override
  String get yearReviewPlacesTowns => '去过的乡镇市区';

  @override
  String get yearReviewPlacesTopTitle => '待最久的地方';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours 小时';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town（$city）';
  }

  @override
  String get yearReviewPlacesOvernight => '最常过夜';

  @override
  String get yearReviewPlacesEmpty => '开启后台定位后才会记录去过的地方';

  @override
  String get yearReviewWeatherTitle => '所在地的天气';

  @override
  String get yearReviewWeatherHottest => '最热';

  @override
  String get yearReviewWeatherColdest => '最冷';

  @override
  String get yearReviewWeatherWettest => '最大时雨量（mm）';

  @override
  String get yearReviewWeatherDays => '记录天数';

  @override
  String get yearReviewWeatherEmpty => '还没有天气记录';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return '从 $date 开始记录，明年见';
  }

  @override
  String get yearReviewQuakeMonthsTitle => '每月有感地震';

  @override
  String get yearReviewQuakeMonthsByMonth => '各月次数';

  @override
  String get yearReviewQuakeDistribution => '震度分布';

  @override
  String get yearReviewQuakeLatest => '最近一次';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => '选择分享图';

  @override
  String get yearReviewPictureSummary => '总览';

  @override
  String get yearReviewPictureUsage => '使用时间';

  @override
  String get yearReviewPicturePlaces => '去过的地方';

  @override
  String get yearReviewPictureTrack => '移动轨迹';

  @override
  String yearReviewPictureTrackNote(int month) {
    return '这张图会画出你 $month 月走过的大致路线（精度约 1 公里），看到的人可能猜得出你常去的地方。';
  }

  @override
  String get yearReviewPictureFailed => '无法生成分享图，请重试。';

  @override
  String get yearReviewPictureSummaryCaption => '一张图看完这一年';

  @override
  String get yearReviewPictureUsageCaption => '你都在几点打开 DPIP';

  @override
  String get yearReviewPicturePlacesCaption => '在地图上点亮去过的乡镇市区';

  @override
  String get yearReviewTaiwanQuakesTitle => '台湾这一年的地震';

  @override
  String get yearReviewTaiwanQuakesCount => '规模 4.0 以上的地震';

  @override
  String get yearReviewTaiwanQuakesLegend => '县市颜色是最大震度，✕ 是震中，越大震度越强';

  @override
  String get yearReviewTaiwanQuakesByMonth => '各月规模 4.0 以上的地震';

  @override
  String get yearReviewTaiwanQuakesEmpty => '无法取得全国地震资料';

  @override
  String get yearReviewTaiwanQuakesNone => '这一年没有规模 4.0 以上的地震';
}

/// The translations for Chinese, as used in Hong Kong, using the Han script (`zh_Hant_HK`).
class AppLocalizationsZhHantHk extends AppLocalizationsZh {
  AppLocalizationsZhHantHk() : super('zh_Hant_HK');

  @override
  String typhoonValueLat(String lat) {
    return '北緯 $lat 度';
  }

  @override
  String get onboardingSkipBody =>
      '未授權定位與通知,DPIP 將無法即時通知你所在地的地震與災害。你仍可稍後在設定中開啟。';

  @override
  String get rainInterval24h => '24 時';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return '預計 $minutes 分鐘後停止下大雨';
  }

  @override
  String get mapTimelineObserved => '觀測';

  @override
  String get mapTimelineScrubPaused => '拖動過快，影格更新已暫停；放慢速度即可恢復。';

  @override
  String get regionSelectTitle => '選擇地區';

  @override
  String get skyTimeNoon => '正午';

  @override
  String get radarCountyOutlineSubtitle => '讓縣市界線在雷達回波下仍然清楚。';

  @override
  String get mapLayerSatelliteB03 => 'ひまわり 可見光-紅(B03)';

  @override
  String get reportFilterIntensity => '震度';

  @override
  String get mapLayerLightning => '閃電';

  @override
  String get restroomTypeMale => '男廁所';

  @override
  String get meshtasticLastReceived => '最近接收';

  @override
  String get reportDetailSortByCounty => '依縣市排序';

  @override
  String get onboardingPermUnusedApp => '保持 App 啟用';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android 會暫停你長期未開啟嘅 App 並撤銷佢哋嘅權限，噉會令災害警報無法送到你所在地。';

  @override
  String get onboardingPermBackgroundExec => '背景執行';

  @override
  String get onboardingPermBackgroundExecDesc => '關閉時，App 不會被喚醒回報你的位置。';

  @override
  String get onboardingPermVendorPower => '手機廠商省電設定';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand 會停止你最近沒開過的 App 的背景作業。App 無法偵測或變更，請手動允許。';
  }

  @override
  String get homeRainTrendScattered => '可能會有零星降雨';

  @override
  String get meshtasticUptime => '運行時間';

  @override
  String get weatherRankingTempExtremes => '溫度極值';

  @override
  String get themeLight => '淺色';

  @override
  String get mapTerrainReliefHint => '在底圖上顯示立體地形陰影';

  @override
  String get meshtasticEmptyMessage => '（空白訊息）';

  @override
  String get moreSectionRegion => '地區';

  @override
  String get mapLayerSatellite => 'ひまわり 紅外線(B13)';

  @override
  String get aedHoursSaturday => '週六開放時間';

  @override
  String get moonPhaseNew => '新月';

  @override
  String get notifySectionEew => '地震速報';

  @override
  String get mapResetNorth => '回到北方';

  @override
  String get rainInterval2d => '2 日';

  @override
  String get mapTownLabelsHint => '放大時顯示鄉鎮名稱';

  @override
  String get commonCancel => '取消';

  @override
  String get notifyOptTsunamiWarning => '只接收海嘯警報';

  @override
  String get mapLayerSatelliteBtdFog => 'ひまわり 夜間霧';

  @override
  String get moreSectionAdvanced => '進階';

  @override
  String get moreSectionMesh => 'Mesh 網絡';

  @override
  String get weatherRankingExtremeRange => '日溫差';

  @override
  String get permissionsTitle => '權限檢查';

  @override
  String get permissionsAttention => '權限需要處理';

  @override
  String get permissionsBody => 'DPIP 需要這些權限才能即時通知你。收不到警報時，通常就是其中一項尚未開啟。';

  @override
  String get notifySettingsMenu => '通知設定';

  @override
  String mapAppDefault(String app) {
    return '$app（預設）';
  }

  @override
  String get trendRange24h => '24 小時';

  @override
  String get mapLayerStyleJmaTooltip => '灰階為底，−40 °C 以下上色，凸顯雲頂高度';

  @override
  String get mapLayerRain => '雨量';

  @override
  String get mapLayerQpesums => '未來 1 小時降水預報';

  @override
  String get mapOverlaySectionMap => '地圖';

  @override
  String get mapTerrainRelief => '地形立體感';

  @override
  String get mapLegendCollapse => '收合圖例';

  @override
  String get updateAvailableTitle => '有新版本';

  @override
  String updateAvailableBody(String version) {
    return '新版本 $version 已發佈。';
  }

  @override
  String get updateAvailableStoreBody => '商店已有新的更新可供下載。';

  @override
  String get updateSkip => '略過此次';

  @override
  String get updateViewChangelog => '查看更新內容';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play 商店';

  @override
  String get updateDownload => '下載更新';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '從 $from 更新至 $to';
  }

  @override
  String get changelogShowSnapshots => '顯示測試版';

  @override
  String get changelogTitle => '更新日誌';

  @override
  String get reportFilterOrderDesc => '降序';

  @override
  String get meshtasticExcludeMqttSubtitle => '經網際網路橋接、並非無線電聽到的節點';

  @override
  String get reportFilterIntensityInfoTitle => '震度新制與舊制';

  @override
  String get mapLayerTyphoon => '颱風';

  @override
  String get radarOverlayMenuTooltip => '雷達圖層選項';

  @override
  String get meshtasticNodes => '節點';

  @override
  String get meshtasticSend => '傳送';

  @override
  String get typhoonOverlayStormL7Tooltip => '七級暴風圈＋平均圓（紫色）';

  @override
  String get aedType => '場所類型';

  @override
  String get termsOfService => '服務條款';

  @override
  String get typhoonLegendCircle25 => '十級風暴風圈';

  @override
  String get sponsorTitle => '支援 DPIP';

  @override
  String get mapNavSatellite => '衛星';

  @override
  String homeRainTrendUpdated(String time) {
    return '更新 $time';
  }

  @override
  String get onboardingNext => '下一步';

  @override
  String get weatherRankingMergeTown => '鄉鎮';

  @override
  String get mapLayerMonitor => '強震監視器';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP 官方 Threads';

  @override
  String get moreInstagram => 'DPIP 官方 Instagram';

  @override
  String get moreFacebook => 'DPIP Facebook 粉專';

  @override
  String get sponsorSubscriptions => '訂閱制';

  @override
  String typhoonValueLon(String lon) {
    return '東經 $lon 度';
  }

  @override
  String get skyTime => '天空時間';

  @override
  String get weatherModeCloudy => '多雲';

  @override
  String get skyTimeDusk => '暮色';

  @override
  String get meshtasticFirmware => '韌體';

  @override
  String get reportFilterDateEndNote => '結束日：當日 24:00（台北時間）';

  @override
  String get reportFilterSortMagnitude => '規模';

  @override
  String get meshtasticSilent => '已靜默';

  @override
  String get mapLayerCategoryEarthquake => '地震與海嘯';

  @override
  String get mapLayerSatelliteB12 => 'ひまわり 臭氧(B12)';

  @override
  String get restroomCategoryOther => '其他';

  @override
  String homeForecastHighLow(String high, String low) {
    return '最高 $high°C · 最低 $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => '開啟設定';

  @override
  String get mapLegendExpand => '圖例';

  @override
  String get monitorIntensityRanking => '各地震度排行';

  @override
  String get eewNone => '目前沒有地震速報';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => '海嘯消息、海嘯警報';

  @override
  String get meshtasticLayerOptions => '節點選項';

  @override
  String get onboardingAgreeContinue => '同意並繼續';

  @override
  String get commonRetry => '重試';

  @override
  String get meshtasticNodeId => '節點 ID';

  @override
  String reportDetailNumbered(String number) {
    return '編號 $number 顯著有感地震';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => '含平均圓';

  @override
  String get disasterMapOverlayRestroomTooltip => '顯示公廁';

  @override
  String get weatherRankingTitle => '觀測排行';

  @override
  String get homeRainTrendHeavySustained => '未來 1 小時會有持續大雨';

  @override
  String get notifySectionTsunami => '海嘯';

  @override
  String get restroomCategoryPark => '公園';

  @override
  String get moreLinkOpenFailed => '無法開啟連結';

  @override
  String get themeDark => '深色';

  @override
  String get sponsorRestore => '恢復購買';

  @override
  String get meshtasticChannelWorking => '正在設定 DPIP 頻道…';

  @override
  String get meshtasticRegionSwitch => '切換為 TW';

  @override
  String get meshtasticTraffic => '流量';

  @override
  String get mapLayerStyleBdTooltip => 'Dvorak BD 曲線——熱帶氣旋強度分析的階梯灰階';

  @override
  String get disasterMapOverlayAedTooltip => '顯示 AED 位置';

  @override
  String get mapLayerHumidity => '濕度';

  @override
  String get mapLayerSatelliteTransparentNight => '夜間 = 透明,顯示底圖';

  @override
  String get meshtasticScanning => '掃描中…';

  @override
  String regionSelectFull(int max) {
    return '最多只能選擇 $max 個地區';
  }

  @override
  String get meshtasticNewMessages => '新訊息';

  @override
  String get meshtasticBatteryHistory => '電量歷史';

  @override
  String get meshtasticStatAvg => '平均';

  @override
  String get meshtasticStatPeak => '峰值';

  @override
  String get meshtasticStatDrain => '掉電';

  @override
  String get meshtasticStatEta => '預估可用';

  @override
  String get meshtasticStatFull => '充滿';

  @override
  String get meshtasticStatTrend => '趨勢';

  @override
  String get meshtasticStatCharging => '充電中';

  @override
  String get meshtasticStatStable => '穩定';

  @override
  String get meshtasticNodesTotal => '已知';

  @override
  String get meshtasticNodesOnline => '在線';

  @override
  String get meshtasticRx => '接收';

  @override
  String get meshtasticTx => '發送';

  @override
  String get meshtasticNodesHistory => '節點數歷史';

  @override
  String get meshtasticTrafficHistory => '流量歷史';

  @override
  String meshtasticEtaHours(int n) {
    return '約 $n 小時';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '約 $n 天';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'ExpTech 官方網站';

  @override
  String get navMore => '更多';

  @override
  String get meshtasticDpipChannel => 'DPIP 頻道';

  @override
  String get disasterMapOverlaySectionLayers => '圖層';

  @override
  String get mapLayerSatelliteB05 => 'ひまわり 近紅外(B05)';

  @override
  String get typhoonLabelNe => '東北側';

  @override
  String get meshtasticCopied => '已複製訊息';

  @override
  String get reportListEmpty => '目前沒有地震報告';

  @override
  String get reportListEnd => '已到最後一頁';

  @override
  String get mapLayerSatelliteTruecolor => 'ひまわり 真彩色';

  @override
  String get typhoonOverlaySectionExtra => '覆蓋層';

  @override
  String get eewSWave => '震波';

  @override
  String get meshtasticBusyTitle => '另一個 App 正在使用這台裝置';

  @override
  String get restroomCategoryCultural => '文化育樂活動場所';

  @override
  String get typhoonLabelWind => '近中心最大風速';

  @override
  String get radarGlobalOutlineHint => '各國國界外框';

  @override
  String get notifyEvacuation => '防災資訊';

  @override
  String get typhoonLegendCircle15 => '七級風暴風圈';

  @override
  String get dataSectionAstronomy => '天文';

  @override
  String get homeRainTrendLightSustained => '未來 1 小時會有持續小雨';

  @override
  String get commonError => '發生錯誤';

  @override
  String get moonPhaseWaningCrescent => '殘月';

  @override
  String get meshtasticPower => '電力';

  @override
  String get mapTimelineNow => '現在';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => '報告頁面';

  @override
  String get trendRange7d => '7 天';

  @override
  String typhoonWarningAreas(String areas) {
    return '警戒區域：$areas';
  }

  @override
  String get rainIntervalSection => '統計時間';

  @override
  String get notifyTitle => '通知';

  @override
  String get meshtasticTxPower => '發射功率';

  @override
  String get restroomCategoryLabel => '類別';

  @override
  String get sponsorRestoring => '正在恢復購買…';

  @override
  String get sponsorIntro =>
      'DPIP 致力於提供即時防災資訊，沒有廣告或其他營利模式。您的支援能幫助我們維持伺服器運作並持續開發。';

  @override
  String get typhoonLabelStormAvg => '十級風平均暴風半徑';

  @override
  String get restroomCategoryCommercial => '商業營業場所';

  @override
  String get aedRegion => '縣市區域';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return '預計 $minutes 分鐘後停止下小雨';
  }

  @override
  String get reportDetailInfo => '詳細資訊';

  @override
  String get mapNavWind => '風向';

  @override
  String get windForecastOverlayMenuTooltip => '風場預報圖層選項';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute分';
  }

  @override
  String get rainInterval6h => '6 時';

  @override
  String get restroomTypeUnspecified => '未設定';

  @override
  String get typhoonOverlayProbabilityHint => '會隱藏預測圓錐';

  @override
  String get mapLayerSatelliteGlobalOutline => '國界';

  @override
  String get mapNavTemperature => '溫度';

  @override
  String get typhoonLegendForecastPoint => '預測點';

  @override
  String get reportListYesterday => '昨天';

  @override
  String get moreSectionLinks => '相關連結';

  @override
  String get feedOffline => '連接中斷';

  @override
  String freshnessSavedCopy(String age) {
    return '連唔到網絡・顯示緊 $age前嘅資料';
  }

  @override
  String get freshnessSavedCopyUnknownAge => '連唔到網絡・顯示緊之前儲存嘅資料';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分鐘',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個鐘',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 日',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => '重播中';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '顯示';

  @override
  String get rainInterval3d => '3 日';

  @override
  String get defaultMapLayerSubtitle => '開啟地圖分頁時顯示此圖層，底部導覽列圖示與文字會一併更新。';

  @override
  String get aedDescription => '備註';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '雷達回波（對齊颱風報文時間）';

  @override
  String get onboardingPermLocationDesc => '依你所在位置推送本地警報。';

  @override
  String get mapLayerSatelliteB16 => 'ひまわり 二氧化碳(B16)';

  @override
  String get homeActiveEventsEmpty => '目前沒有生效中的事件';

  @override
  String get typhoonLabelPosition => '中心位置';

  @override
  String get weatherRankingBy => '依';

  @override
  String get typhoonIntensityMild => '輕度颱風';

  @override
  String get windForecastGlobalOutlineHint => '各國國界外框';

  @override
  String get rainInterval1h => '1 時';

  @override
  String get eewLocalIntensity => '所在地預估';

  @override
  String get mapLayerRadar => '雷達合成回波圖';

  @override
  String get restroomCategoryReligious => '宗教禮儀場所';

  @override
  String get meshtasticRole => '角色';

  @override
  String get mapLayerSatelliteCloudCloudy => '有雲';

  @override
  String get skyTimeSunrise => '日出';

  @override
  String get meshtasticJumpToLatest => '跳到最新';

  @override
  String get meshtasticNoMessages => '尚無訊息';

  @override
  String get onboardingPermNotifyDesc => '在地震、天氣與災害發生時,即時傳遞警報通知。';

  @override
  String get radarTownOutline => '鄉鎮界線';

  @override
  String get mapLayerStyleSection => '顯示樣式';

  @override
  String get disasterMapOverlayMenuTooltip => '防災地圖圖層';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => '近期聽到';

  @override
  String get typhoonLabelSw => '西南側';

  @override
  String typhoonForecastLead(String hours) {
    return '預測 +$hours 小時';
  }

  @override
  String get changelogTypeStable => '正式版';

  @override
  String get mapLayerSatelliteTransparentClear => '晴空 = 透明,顯示底圖';

  @override
  String get mapOverlaySectionReference => '參考圖層';

  @override
  String get mapLayerSatelliteB02 => 'ひまわり 可見光-綠(B02)';

  @override
  String get weatherRankingEmpty => '目前沒有可排序的觀測';

  @override
  String get notifySectionOther => '其他';

  @override
  String get weatherRankingCurrent => '當下';

  @override
  String get weatherRankingLatest => '最新';

  @override
  String get weatherRankingPickTime => '選擇資料時間';

  @override
  String get weatherRankingRainMissingAt => '此時間沒有雨量資料';

  @override
  String weatherRankingMeta(String time, int count) {
    return '資料時間：$time\n共 $count 觀測點';
  }

  @override
  String get onboardingTermsAgree => '我已閱讀並同意服務條款';

  @override
  String get mapLayerSatelliteTransparentNoVegetation => '< 0.1 = 透明(無植被)';

  @override
  String get notifyOptLocalIntensity4 => '所在地震度4以上';

  @override
  String get eewArrived => '已抵達';

  @override
  String get meshtasticNoDevices => '找不到 Meshtastic 裝置';

  @override
  String get mapLayerCategoryLife => '生活';

  @override
  String get reportFilterSortIntensity => '震度';

  @override
  String get meshtasticStateDisconnected => '未連線';

  @override
  String get typhoonIntensityIntense => '強烈颱風';

  @override
  String get mapLayerOrderTitle => '調整圖層順序';

  @override
  String get mapLayerShow => '顯示圖層';

  @override
  String get mapLayerHide => '隱藏圖層';

  @override
  String get mapLayerShowAll => '全部顯示';

  @override
  String get mapLayerHideAll => '全部隱藏';

  @override
  String get dpmYes => '是';

  @override
  String get meshtasticNoHistory => '歷史紀錄還不夠';

  @override
  String get reportDetailLocalIntensityUnavailable => '沒有震度訊息';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => '深度';

  @override
  String get onboardingScrollHint => '向下捲動以繼續';

  @override
  String get mapNavQpesums => '預報';

  @override
  String get notifyAdvisory => '天氣警告及特報';

  @override
  String get reportFilterReset => '重設';

  @override
  String get mapLayerSatelliteMndwi => 'ひまわり 改良水體指數';

  @override
  String get typhoonOverlaySectionStorm => '暴風圈';

  @override
  String get moonPhaseFull => '滿月';

  @override
  String meshtasticBinaryPayload(String size) {
    return '二進位內容 · $size';
  }

  @override
  String get moonPhaseWaningGibbous => '虧凸月';

  @override
  String get replayEewWaiting => '目前重播時間尚無速報資料';

  @override
  String get replayEewRetrying => '速報資料載入失敗，正在重試';

  @override
  String get replayEewUnavailable => '速報資料暫時無法取得';

  @override
  String get replayEewNone => '此次重播未偵測到速報資料';

  @override
  String get replayEewNoneDetail => '已取樣事件開始、中段與結束';

  @override
  String get reportFilterIntensityInfoModernTitle => '新制（2020 起）';

  @override
  String typhoonDataTime(String time) {
    return '資料時間\n$time';
  }

  @override
  String get restroomTypeAccessible => '無障礙廁所';

  @override
  String get moreSectionAbout => '關於';

  @override
  String get meshtasticSelectDevice => '選擇裝置';

  @override
  String get onboardingIntroBody =>
      'DPIP 是與你並肩的防災夥伴,整合強震即時警報、地震報告、天氣與各類災害資訊,在關鍵時刻即時通知你。\n\n• 地震:強震即時警報、震度速報與地震報告\n• 天氣:雷暴即時訊息、天氣警告及特報\n• 海嘯與防災資訊\n\n接下來,我們會請你閱讀服務條款,並授權幾項讓 DPIP 能即時守護你的權限。';

  @override
  String get shelterCapacityLabel => '收容人數';

  @override
  String get reportShareTitle => '地震分享圖片';

  @override
  String get reportSharePreview => '地震分享圖預覽';

  @override
  String get reportSharePreviewUpdating => '地震分享圖預覽更新中';

  @override
  String get reportShareFormat => '格式';

  @override
  String get reportShareStoryFormat => '限時動態';

  @override
  String get reportSharePostFormat => '社交平台帖文';

  @override
  String get reportShareLandscapeFormat => '橫向圖片';

  @override
  String get reportShareMapMode => '地圖';

  @override
  String get reportShareTheme => '外觀';

  @override
  String get reportShareFollowApp => '跟隨應用程式';

  @override
  String get reportShareNoMap => '無地圖';

  @override
  String get reportShareCluster => '群組';

  @override
  String get reportShareStations => '測站';

  @override
  String get reportShareTowns => '鄉鎮';

  @override
  String get reportDetailImageSaveSettingsRequired => '請在設定中允許取用相片，再試儲存。';

  @override
  String get reportDetailImageSaveRestricted => '裝置限制了相片存取權限。';

  @override
  String get reportDetailImageSaveUnavailable => '此裝置不支援儲存至相簿。';

  @override
  String get reportShareInstagram => 'Instagram 限時動態';

  @override
  String get reportShareInstagramAccessibility => '分享到 Instagram 限時動態';

  @override
  String get reportShareInstagramUnavailable => '這部裝置目前無法使用 Instagram 限時動態。';

  @override
  String get reportShareInstagramOpened => '已開啟 Instagram。請在限時動態編輯器確認圖片。';

  @override
  String get reportShareInstagramLaunchFailed => '未能開啟 Instagram 限時動態，請重試。';

  @override
  String get reportShareOtherMethods => '其他分享方式';

  @override
  String get reportShareExporting => '正在匯出圖片';

  @override
  String get reportShareSend => '分享';

  @override
  String get reportShareCopy => '複製';

  @override
  String get reportShareSave => '儲存';

  @override
  String get reportShareCopied => '已複製圖片';

  @override
  String get reportShareCopyFailed => '未能複製圖片';

  @override
  String get reportShareUnsupportedLanguage => '地震分享圖片目前只支援繁體中文（台灣）。';

  @override
  String get reportShareUnsupportedReport => '這份地震報告缺少可驗證的資料，無法製作分享圖片。';

  @override
  String get reportShareRendererUnavailable => '此版本無法載入地震分享圖片的原生程式庫。';

  @override
  String get reportShareRendererIncompatible => '原生函式庫不支援此格式。';

  @override
  String get reportShareCoverageTitle => '超出地圖支援範圍';

  @override
  String get reportShareCoverageMessage => '此地震報告的地圖範圍超出目前支援區域，你仍可使用資訊卡分享地震資訊。';

  @override
  String get reportShareSwitchToInformationCard => '切換至 4:5 資訊卡';

  @override
  String get reportShareTimeout => '製作分享圖片逾時，請重試。';

  @override
  String get reportShareRenderFailed => '無法製作地震分享圖片，請重試。';

  @override
  String get reportShareExportFailed => '無法開啟系統分享，請重試。';

  @override
  String get reportDetailImage => '地震報告圖';

  @override
  String get reportDetailIntensityMap => '等震度圖';

  @override
  String get reportDetailPgaMap => '最大地動加速度圖';

  @override
  String get reportDetailPgvMap => '最大地動速度圖';

  @override
  String get reportDetailIntensityMapUnavailable => '等震度圖尚未提供';

  @override
  String get reportDetailPgaMapUnavailable => '最大地動加速度圖尚未提供';

  @override
  String get reportDetailPgvMapUnavailable => '最大地動速度圖尚未提供';

  @override
  String get reportDetailImageLoadFailed => '圖片載入失敗，請重試';

  @override
  String get reportDetailImageRetry => '重試';

  @override
  String get meshtasticStateConfiguring => '設定中…';

  @override
  String get typhoonLabelGaleAvg => '七級風平均暴風半徑';

  @override
  String get onboardingPermNotify => '通知';

  @override
  String get meshtasticClearMessages => '清除訊息';

  @override
  String get meshtasticNotifyMessages => '新訊息通知';

  @override
  String get defaultMapLayerSettings => '地圖預設圖層';

  @override
  String get mapRecenterTaiwanTitle => '台灣置中';

  @override
  String get mapRecenterTaiwanSubtitle => '每次進入地圖都拉回整個台灣';

  @override
  String get eewSourceSettings => '地震速報來源';

  @override
  String get eewSourceSubtitle => '選擇要顯示哪些機構發布的地震速報。';

  @override
  String get eewSourceAll => '所有來源';

  @override
  String get eewSourceAllDescription => '顯示所有機構發布的地震速報。';

  @override
  String get eewSourceCwaOnly => '僅中央氣象署';

  @override
  String get eewSourceCwaOnlyDescription => '只顯示中央氣象署發布的地震速報。';

  @override
  String get moreSectionNotify => '通知';

  @override
  String get notifyUnavailable => '推送尚未就緒,請稍後再試。';

  @override
  String get mapLayerOrderReset => '回復預設順序';

  @override
  String get weatherRankingMergeCounty => '縣市';

  @override
  String get moreSectionApp => '取得 App';

  @override
  String get moreSectionBeta => '測試版';

  @override
  String get moreAndroidBeta => 'Android 測試版';

  @override
  String get moreTestFlight => 'iOS 測試版（TestFlight）';

  @override
  String get moreSectionPartners => '合作夥伴';

  @override
  String get morePartnersNote => '依合作時間先後排列。感謝這些個人與公司對防災的貢獻，他們讓 DPIP 成為可能。';

  @override
  String get morePartnerGeoscience => '巨科資訊有限公司';

  @override
  String get morePartnerTwds => '台灣數位串流有限公司';

  @override
  String get morePartnerThinktron => '興創知能股份有限公司';

  @override
  String get morePartnerJimsun => '阿良的嵌入式系統技術學習區';

  @override
  String get reportFilterIntensityInfoLegacyBody => '震度僅 0–7，沒有 5弱／5強／6弱／6強。';

  @override
  String get mapLayerSatelliteSst => 'ひまわり 海表溫度';

  @override
  String get qpesumsOverlayMenuTooltip => '定量降水預報圖層選項';

  @override
  String get mapTimelineFuture => '未來';

  @override
  String get typhoonLegendCircleAvg => '平均圓';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth 公里';
  }

  @override
  String get typhoonLabelSe => '東南側';

  @override
  String get radarTownOutlineHint => '較細的分區';

  @override
  String eewCountdown(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get typhoonLabelGust => '瞬間最大陣風';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => '使用條款';

  @override
  String get restroomTypeGenderNeutral => '性別友善廁所';

  @override
  String get notifyThunderstorm => '雷暴即時訊息';

  @override
  String get skyTimeGolden => '黃金時刻';

  @override
  String get moonAge => '月齡';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => '選擇地區後可查看預報';

  @override
  String get mapLayers => '圖層';

  @override
  String get mapImmersive => '沉浸式地圖';

  @override
  String get mapImmersiveExit => '結束沉浸式';

  @override
  String get meshtasticHardware => '硬體';

  @override
  String get languageSettings => '語言設定';

  @override
  String get language => '語言';

  @override
  String homeForecastFeelsLike(String temp) {
    return '體感 $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => '對齊報文時間';

  @override
  String get skyTimeDawn => '黎明';

  @override
  String get skyTimeAfternoon => '下午';

  @override
  String get meshtasticLastHeard => '最後聽到';

  @override
  String get typhoonWarningTitle => '颱風警報';

  @override
  String get moreSourceCode => '原始碼';

  @override
  String get mapLayerCategoryWeather => '氣象觀測';

  @override
  String get mapLayerSatelliteB09 => 'ひまわり 中層水氣(B09)';

  @override
  String get windForecastTownOutlineHint => '更細的網格';

  @override
  String get mapLayerSatelliteCloudmask => 'ひまわり 雲遮罩';

  @override
  String get mapAppCopyCoordinates => '複製座標';

  @override
  String get reportFilterIntensityInfoIntro =>
      '中央氣象署自 2020 年 1 月 1 日（臺北時間）起改用新制震度。';

  @override
  String get mapNavEarthquake => '地震';

  @override
  String get restroomGradeAverage => '普通級';

  @override
  String get mapLayerSatelliteBtdCo2 => 'ひまわり 卷雲/雲高';

  @override
  String get onboardingPermBackgroundDesc => '選擇「一律允許」,關閉 App 也能推送本地警報。';

  @override
  String get mapTimelineForecast => '預報';

  @override
  String get restroomTypeLabel => '廁所類型';

  @override
  String get navEarthquake => '地震';

  @override
  String get typhoonOverlayStormL10Tooltip => '十級暴風圈＋平均圓（黃色）';

  @override
  String get moonPhaseWaxingGibbous => '盈凸月';

  @override
  String get reportDetailTitle => '地震報告';

  @override
  String get moreTremReport => 'TREM 偵測報告';

  @override
  String weatherDataTime(String station, String time) {
    return '$station ∙ 資料時間 $time';
  }

  @override
  String get meshtasticNoNodes => '尚未聽到任何節點';

  @override
  String get meshtasticViaMqtt => '經 MQTT（網際網路）';

  @override
  String get radarCountyOutline => '縣市界線';

  @override
  String get commonClose => '關閉';

  @override
  String get restroomGradeLabel => '等級';

  @override
  String get rainIntervalNow => '今日';

  @override
  String get changelogCurrentVersion => '目前版本';

  @override
  String get typhoonLabelPressure => '中心氣壓';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '放大時顯示預測點詳細卡片';

  @override
  String get aedOpenRemark => '開放時間備註';

  @override
  String get onboardingPermsBody => '為了在災害發生的第一時間通知你,請授權以下權限。你隨時可以在系統設定中更改。';

  @override
  String get typhoonOverlaySectionWeather => '天氣底圖';

  @override
  String get notifyOptWeatherLocal => '接收所在地';

  @override
  String get mapNavRain => '雨量';

  @override
  String get moonDays => '天';

  @override
  String mapLegendUnit(String unit) {
    return '單位：$unit';
  }

  @override
  String get weatherModeClear => '晴天';

  @override
  String get meshtasticRadio => '電台';

  @override
  String get commonEmpty => '沒有資料';

  @override
  String get mapLayerSatelliteB01 => 'ひまわり 可見光-藍(B01)';

  @override
  String get meshtasticExternalPower => '外部供電';

  @override
  String get moonPhaseLastQuarter => '下弦月';

  @override
  String get reportFilterOrderAsc => '升序';

  @override
  String get reportFilterApply => '套用';

  @override
  String get reportDetailImageUnavailable => '報告圖尚未提供';

  @override
  String get reportDetailImageSave => '儲存圖片';

  @override
  String get reportDetailImageSaved => '已儲存到相簿';

  @override
  String get reportDetailImageSaveFailed => '儲存圖片失敗';

  @override
  String get reportDetailImageSavePermissionDenied => '需要相簿權限才能儲存圖片';

  @override
  String get reportDetailReplay => '重播';

  @override
  String get mapLayerRestroom => '公廁';

  @override
  String get restroomCategoryWelfare => '社福機構、集會場所';

  @override
  String get restroomGradeExcellent => '特優級';

  @override
  String get meshtasticLastSent => '最近送出';

  @override
  String get meshtasticName => '名稱';

  @override
  String get meshtasticScan => '掃描';

  @override
  String get mapLayerCategoryForecast => '數值預報';

  @override
  String get meshtasticChannelFailed => '無法設定 DPIP 頻道';

  @override
  String get themeSystem => '跟隨系統';

  @override
  String get mapLayerSatelliteNdvi => 'ひまわり 植生指數';

  @override
  String get typhoonLegendForecast => '預測路徑';

  @override
  String typhoonValueHpa(String n) {
    return '$n 百帕';
  }

  @override
  String get weatherPrecipitation => '降水量';

  @override
  String get moonNextFullMoon => '下次滿月';

  @override
  String get dpmSheetEmpty => '點選地圖上的標記查看詳情';

  @override
  String get onboardingSkipLeave => '仍要略過';

  @override
  String get aedPlaceDesc => '放置位置說明';

  @override
  String get onboardingSkipTitle => '尚未完成授權';

  @override
  String get restroomTypeFamily => '親子廁所';

  @override
  String typhoonValueKm(String n) {
    return '$n 公里';
  }

  @override
  String get onboardingPermBattery => '省電白名單';

  @override
  String get typhoonLabelNw => '西北側';

  @override
  String get moonPhaseWaxingCrescent => '眉月';

  @override
  String get restroomCategoryLeisure => '休閒娛樂場所';

  @override
  String get mapLayerTemperature => '溫度';

  @override
  String get aedCategory => '場所分類';

  @override
  String get meshtasticChannels => '頻道';

  @override
  String get monitorSpectrogramHint => '有地震？使用頻譜圖查看';

  @override
  String get monitorWaiting => '等待資料…';

  @override
  String get typhoonOverlayForecastCallouts => '預測點資訊';

  @override
  String get reportDetailEpicenter => '震央座標';

  @override
  String get meshtasticVoltage => '電壓';

  @override
  String get mapLayerMeshtasticSubtitle => '電台聽到過的 LoRa 網狀網路節點';

  @override
  String get mapLayerWind => '風向';

  @override
  String get reportDetailMagnitude => '地震規模';

  @override
  String get reportDetailAreaIntensity => '各地震度';

  @override
  String get rainInterval12h => '12 時';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => '強震監視器';

  @override
  String get onboardingStart => '開始使用';

  @override
  String sponsorPerMonth(String price) {
    return '$price / 月';
  }

  @override
  String get mapLayerPressure => '氣壓';

  @override
  String get mapLayerSatelliteB04 => 'ひまわり 近紅外(B04)';

  @override
  String get mapLayerSatelliteTransparentZero => '零差值 = 透明(無訊號)';

  @override
  String get shelterIndoorLabel => '室內收容';

  @override
  String get notifyOptOff => '關閉';

  @override
  String get reportFilterSortTime => '時間';

  @override
  String get mapLayerSatelliteCloudProbablyClear => '可能晴空';

  @override
  String get weatherModeThunderstorm => '雷暴';

  @override
  String get homeViewOnMap => '前往地圖察看';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '舊制（2020 以前）';

  @override
  String get typhoonLabelSpeed => '過去移動時速';

  @override
  String mapAppOpenFailed(String app) {
    return '無法開啟 $app';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB 合成(JMA 配方)';

  @override
  String get meshtasticReceived => '已接收';

  @override
  String get weatherRankingExtremeLow => '今日最低';

  @override
  String get mapLayerSatelliteB10 => 'ひまわり 低層水氣(B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => '可能有雲';

  @override
  String get mapLayerSatelliteTransparentNoWater => '≤ 0 = 透明(無水體)';

  @override
  String get shelterCategoryLabel => '適用災害';

  @override
  String get meshtasticStateConnecting => '連線中…';

  @override
  String get moonTitle => '月亮';

  @override
  String get weatherRankingGust => '陣風';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => '伺服器狀態';

  @override
  String get notifySectionWeather => '天氣';

  @override
  String get meshtasticPreset => '調變預設';

  @override
  String get dataSectionSeismic => '地震';

  @override
  String get changelogBodyEmpty => '此版本沒有說明。';

  @override
  String get changelogOpenOnGitHub => '在 GitHub 查看';

  @override
  String get radarGlobalOutline => '國界';

  @override
  String get notifyEew => '緊急地震速報';

  @override
  String get regionNationwide => '全國';

  @override
  String get regionCurrent => '所在地';

  @override
  String get meshtasticNotConnected => '尚未連線至裝置';

  @override
  String get weatherModeSnow => '下雪';

  @override
  String get mapLayerMeshtastic => 'Meshtastic 節點';

  @override
  String get moreDeveloper => '偵錯資訊';

  @override
  String get mapLayerSatelliteB14 => 'ひまわり 長波紅外線(B14)';

  @override
  String get meshtasticChannelUse => '頻道使用率';

  @override
  String get mapNavLightning => '閃電';

  @override
  String get homeForecastEmpty => '目前沒有預報資料';

  @override
  String get sponsorOneTime => '單次支援';

  @override
  String get mapLayerSatelliteBtdSplit => 'ひまわり 分割視窗';

  @override
  String get onboardingPermBackground => '背景定位';

  @override
  String get aedEmergencyPhone => '緊急聯絡電話';

  @override
  String get dpmOpenInMaps => '開啟地圖';

  @override
  String get meshtasticNotifyNodes => '新節點通知';

  @override
  String get onboardingPermCriticalDesc => '讓危及生命的強震即時警報,即使在靜音或勿擾模式下也能發出聲響。';

  @override
  String get mapLayerSatelliteTransparentWarm => '晴空(暖端) = 透明,顯示底圖';

  @override
  String get meshtasticSent => '已送出';

  @override
  String get homeForecastTitle => '24小時預報';

  @override
  String get typhoonLegendWarningAreas => '警報區域';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '已隱藏 $count 個';
  }

  @override
  String get notifyOptLocalIntensity1 => '所在地震度1以上';

  @override
  String get mapTimelinePast => '歷史';

  @override
  String get restroomTypeFemale => '女廁所';

  @override
  String get reportListToday => '今天';

  @override
  String get meshtasticTapNode => '點選節點查看詳細資訊';

  @override
  String get commonLoading => '載入中…';

  @override
  String get typhoonIntensityModerate => '中度颱風';

  @override
  String get mapLayerSatelliteAsh => 'ひまわり 火山灰';

  @override
  String get rainInterval3h => '3 時';

  @override
  String get mapLayerCategorySatellite => '衛星';

  @override
  String get meshtasticChannelReady => 'DPIP 頻道已就緒';

  @override
  String get mapLayerSatelliteNightmicrophysics => 'ひまわり 夜間微物理';

  @override
  String get typhoonIntensityTd => '熱帶性低氣壓';

  @override
  String get reportFilterDate => '日期';

  @override
  String get sponsorRestoreUnavailable => '無法連線至商店，請稍後再試';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '尚未新增常用地區';

  @override
  String get onboardingPermBatteryDesc => '允許 DPIP 在背景持續運作,避免警報延遲或漏收。';

  @override
  String get mapNavDisaster => '防災';

  @override
  String get radarScanRangeSubtitle => '標示四座雷達實際觀測到的範圍。';

  @override
  String get aedHoursSunday => '週日開放時間';

  @override
  String get reportDetailOriginTime => '發震時間';

  @override
  String get trendNoData => '沒有趨勢資料';

  @override
  String get onboardingPermLocation => '定位';

  @override
  String get moreDiscord => 'Discord 社群';

  @override
  String get mapNavPressure => '氣壓';

  @override
  String get mapLayerSatelliteB13 => 'ひまわり 紅外線(B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => '目前沒有更新日誌';

  @override
  String get reportFilterDateStartNote => '開始日：當日 00:00（台北時間）';

  @override
  String get eewTitle => '地震速報';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '已選 $count/$max';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'ひまわり 二氧化硫/雲相';

  @override
  String get meshtasticStateError => '錯誤';

  @override
  String get weatherModeOvercast => '陰天';

  @override
  String get reportDetailDepth => '震源深度';

  @override
  String get typhoonOverlayWarningTooltip => '標示警報區域縣市';

  @override
  String get reportFilterDatePick => '選擇日期';

  @override
  String get onboardingSkipStay => '返回授權';

  @override
  String get commonFetchFailed => '無法獲取資料,請稍後重試';

  @override
  String get shelterOutdoorLabel => '室外收容';

  @override
  String get meshtasticStateConnected => '已連線';

  @override
  String get mapNavRadar => '雷達';

  @override
  String get mapLayerSatelliteCloudClear => '晴空';

  @override
  String eewSummary(String magnitude, String depth) {
    return '規模 $magnitude・深度 $depth 公里';
  }

  @override
  String get locationBannerPermission => '尚未授權定位,無法針對你的所在地推送警報。';

  @override
  String get typhoonOverlayWeatherNoneTooltip => '不疊雷達或紅外線';

  @override
  String get radarCountyOutlineHint => '畫在回波之上';

  @override
  String get windForecastCountyOutlineHint => '繪製於風場之上';

  @override
  String get homeRainTrendTitle => '近 1 小時降水趨勢';

  @override
  String get moonPhaseFirstQuarter => '上弦月';

  @override
  String get mapLayerCategoryTyphoon => '颱風';

  @override
  String get meshtasticUtilization => '空中工時（24 小時）';

  @override
  String get restroomTypeMixed => '混合廁所';

  @override
  String get restroomGradeGood => '優等級';

  @override
  String get notifyTsunami => '海嘯資訊';

  @override
  String get navData => '資料';

  @override
  String get mapLayerSatelliteBtdWvirw => 'ひまわり 過衝雲頂';

  @override
  String get meshtasticReadingAge => '數值時間';

  @override
  String get mapAppCallFailed => '此裝置無法撥打電話';

  @override
  String get reportFilterAny => '不限';

  @override
  String get weatherRankingMergeTo => '合併至';

  @override
  String get notifyIntensity => '震度速報';

  @override
  String get rainIntervalMenu => '累積時段';

  @override
  String get reportDetailLocalFelt => '小區域有感地震';

  @override
  String get meshtasticDevice => '裝置';

  @override
  String get onboardingGrant => '授權';

  @override
  String get weatherModeRain => '雨天';

  @override
  String get shelterVulnerableOkLabel => '適合避難弱者安置';

  @override
  String get stationSheetEmpty => '點選任一測站查看觀測值';

  @override
  String get typhoonLegendProbability => '侵襲機率';

  @override
  String get reportFilterMagnitude => '規模';

  @override
  String get skyTimeMorning => '上午';

  @override
  String get experimentalFeatures => '實驗性功能';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '再點 $count 下，即可在「實驗性功能」顯示隱藏選項',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '已在「實驗性功能」顯示隱藏選項';

  @override
  String get experimentalUnlockAlready => '「實驗性功能」已顯示隱藏選項';

  @override
  String get onboardingTermsBody =>
      '使用 DPIP 前,請詳閱以下注意事項:\n\n• 任何資訊應以中央氣象署發布之內容為準。\n\n• 根據網絡狀態、伺服器狀態、應用程式狀態、上游資料來源狀態等,有收不到資訊的可能性,我們會盡力避免此類情況,但不保證一定不會發生。\n\n• 強烈搖晃有機會比通知早抵達用戶所在地。\n\n• 地震速報為快速計算之結果,可能存在較大誤差,應理解並謹慎使用。\n\n• 任何不被官方所認可的行為均有可能承擔法律風險,請務必遵守相關規範。\n\n此外,為提供本地化警報,本服務會在前景及背景收集並上傳您的概略位置與裝置推送識別碼,僅用於決定應向您推送之警報。\n\n點按下方「同意並繼續」即表示您已閱讀、理解並同意上述事項。';

  @override
  String get reportFilterTitle => '篩選';

  @override
  String get onboardingPermCritical => '重大通知';

  @override
  String get onboardingPermUrgentAndroid => '勿擾模式下的重大通知';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '依需要選擇可在勿擾模式期間發出的重大通知。靜音、音量及目前模式仍會影響聲音。';

  @override
  String get permissionGuideUrgentAndroid => '請在頻道設定中選擇是否允許此通知打斷勿擾模式，再返回 DPIP。';

  @override
  String get urgentNotificationBypassesDnd => '勿擾模式期間仍允許通知';

  @override
  String get urgentNotificationFollowsDnd => '遵循勿擾模式';

  @override
  String trendCumulativeTotal(String total) {
    return '累計 $total mm';
  }

  @override
  String get languageName => '繁體中文(香港)';

  @override
  String get reportListEmptyFiltered => '沒有符合條件的地震報告';

  @override
  String get meshtasticExcludeMqtt => '隱藏 MQTT 節點';

  @override
  String get mapNavTyphoon => '颱風';

  @override
  String get weatherModeSand => '沙塵';

  @override
  String get notifyReport => '地震報告';

  @override
  String get mapAppCoordinatesCopied => '已複製座標';

  @override
  String get skyTimeNight => '夜晚';

  @override
  String get sponsorRecommended => '推薦';

  @override
  String get mapLayerSatelliteB15 => 'ひまわり 長波紅外線(B15)';

  @override
  String get weatherRankingWind => '風速';

  @override
  String get feedStale => '資料可能已過期';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · $level 級';
  }

  @override
  String get navHome => '主頁';

  @override
  String get meshtasticRegionLabel => '地區';

  @override
  String get mapLayerSatelliteCloudtop => 'ひまわり 雲頂溫度';

  @override
  String get moonTimelineCaption => '月相';

  @override
  String get openSourceLicenses => '引用套件';

  @override
  String get reportFilterSortDepth => '深度';

  @override
  String mapTimelineDataTime(String time) {
    return '資料時間 $time';
  }

  @override
  String get mapTimelineSemanticsLabel => '時間軸';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time，$date';
  }

  @override
  String get radarScanRange => '顯示掃描範圍';

  @override
  String get meshtasticHopLimit => '跳數上限';

  @override
  String get weatherRankingExtremeHigh => '今日最高';

  @override
  String get sponsorPrivacy => '私隱權政策';

  @override
  String get reportDetailLocalIntensity => '所在地的震度';

  @override
  String get mapLayerSatelliteNaturalcolor => 'ひまわり 自然色';

  @override
  String get meshtasticAirtime => '發射佔空比';

  @override
  String shelterCapacityValue(int n) {
    return '$n 人';
  }

  @override
  String lightningLegendCc(int minutes) {
    return '雲間 · $minutes 分內';
  }

  @override
  String get meshtasticSendHint => '要廣播的訊息';

  @override
  String monitorDelay(String value) {
    return '延遲 $value ms';
  }

  @override
  String get dpmNo => '否';

  @override
  String get mapLayerSatelliteB08 => 'ひまわり 上層水氣(B08)';

  @override
  String get meshtasticReconnecting => '重新連線中…';

  @override
  String get radarTownOutlineSubtitle => '讓鄉鎮界線在雷達回波下仍然清楚。';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip => '紅外線（對齊颱風報文時間）';

  @override
  String get radarScanRangeHint => '框外空白代表未觀測';

  @override
  String typhoonPickerTd(String no) {
    return '熱帶性低氣壓 TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'ひまわり 水氣';

  @override
  String get regionAddButton => '新增地區';

  @override
  String get regionSearchHint => '搜尋縣市或鄉鎮';

  @override
  String get regionSearchEmpty => '搵唔到符合嘅縣市或鄉鎮';

  @override
  String get regionSearchTownHint => '搜尋鄉鎮';

  @override
  String get regionSearchTownEmpty => '搵唔到符合嘅鄉鎮';

  @override
  String get regionSearchTownsHeader => '鄉鎮';

  @override
  String get displaySettings => '顯示設定';

  @override
  String get restroomGradePoor => '不合格';

  @override
  String get restroomCategoryTourist => '觀光地區及風景區';

  @override
  String get locationBannerServiceOff => '定位服務已關閉,無法針對你的所在地推送警報。';

  @override
  String get mapLayerStyleTooltip => '顯示樣式';

  @override
  String lightningLegendCg(int minutes) {
    return '對地 · $minutes 分內';
  }

  @override
  String get skyTimeAuto => '自動';

  @override
  String get appLogs => 'App 日誌';

  @override
  String get feedConnecting => '連接中…';

  @override
  String get notifyBannerDisabled => '通知已關閉,將收不到災害警報。';

  @override
  String get weatherHumidity => '濕度';

  @override
  String typhoonValueMs(String n) {
    return '每秒 $n 公尺';
  }

  @override
  String homeForecastHumidity(String value) {
    return '濕度 $value%';
  }

  @override
  String get meshtasticBusyBody =>
      '請先在另一個 Meshtastic App 中斷線。兩個 App 同時連同一台裝置會互相搶走訊息，導致部分訊息遺失。';

  @override
  String get meshtasticChannelNoSlot => '沒有可用的頻道空位 — 請先在裝置上空出一個';

  @override
  String get restroomCategoryTransport => '交通';

  @override
  String get meshtasticBattery => '電量';

  @override
  String get meshtasticDistance => '距離';

  @override
  String get meshtasticSnrTrend => '訊號趨勢 (SNR)';

  @override
  String get meshtasticBatteryTrend => '電量趨勢';

  @override
  String get typhoonOverlayMenuTooltip => '颱風圖層選項';

  @override
  String get mapLayerSatelliteBtdOzone => 'ひまわり 對流層頂';

  @override
  String meshtasticRegionMismatch(String region) {
    return '裝置地區為 $region — DPIP 需要 TW';
  }

  @override
  String get notifySectionEarthquake => '地震';

  @override
  String get mapLayerDisasterMap => '防災地圖';

  @override
  String get weatherModeFog => '大霧';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => '氣象廳灰階慣例：溫度越低越白';

  @override
  String get moreAnnouncements => '公告';

  @override
  String get moreTagline => '防災資訊整合平台';

  @override
  String get moreVersionStable => '正式版';

  @override
  String get moreVersionNotes => '本次更新';

  @override
  String get moreVersionNotesHighlightsSubtitle => '這個版本做了哪些改變';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train 重點整理';
  }

  @override
  String get releaseHighlightsTabNormal => '做了哪些改變';

  @override
  String get releaseHighlightsTabAdvanced => '深入技術';

  @override
  String get releaseHighlightsEmpty => '目前沒有內容。';

  @override
  String get releaseHighlightsPrev => '上一頁';

  @override
  String get releaseHighlightsNext => '下一頁';

  @override
  String get releaseHighlightsDone => '完成';

  @override
  String get releaseHighlightsSeeNotes => '查看完整更新日誌';

  @override
  String get moreVersionNotesEmpty => '找不到目前版本的更新日誌';

  @override
  String get reportNotFound => '搵唔到呢份地震報告';

  @override
  String get moreVersionSnapshot => '測試版';

  @override
  String get mapLayerSatelliteTransparentNoData => '無資料(陸地) = 透明';

  @override
  String get restroomCategoryGovernment => '民眾洽公場所';

  @override
  String get typhoonLegendCurrent => '目前中心';

  @override
  String get aedAddress => '地址';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => '測試版';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '震度為 0–4、5弱、5強、6弱、6強、7。篩選滑桿依新制；列表中較早的地震會以舊制標示顯示。';

  @override
  String get typhoonOverlayWeatherNone => '無';

  @override
  String get mapLayerStyleGray => '灰階（JMA）';

  @override
  String get weatherModeAuto => '自動';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto（$mode）';
  }

  @override
  String get typhoonLabelProbCircle => '70%機率圓';

  @override
  String get notifyOptAll => '接收全部';

  @override
  String get displayTheme => '主題';

  @override
  String get mapLayerSatelliteB07 => 'ひまわり 短波紅外(B07)';

  @override
  String get typhoonLabelDirection => '過去移動方向';

  @override
  String get regionManageTitle => '常用地區';

  @override
  String get regionSaveNote =>
      '通知依 GPS 或手動設定的所在地發送，常用地區僅供查看資訊，不影響通知發送。手動所在地請與實際位置保持一致，以免錯過當地通知。';

  @override
  String get typhoonLegendCone => '預測圓錐';

  @override
  String get moreCwaEew => '中央氣象署強震即時警報';

  @override
  String get onboardingPermsTitle => '權限授權';

  @override
  String get mapLayerStyleJma => '雲頂強調（JMA）';

  @override
  String get rainInterval10m => '10 分';

  @override
  String get meshtasticConnectAnyway => '仍要連線';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'ひまわり 近紅外(B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance => '低反射率/夜間 = 透明,顯示底圖';

  @override
  String chartHourLabel(int hour) {
    return '$hour時';
  }

  @override
  String get mapLayerShelter => '避難收容場所';

  @override
  String get typhoonOverlayProbabilityTooltip => '顯示侵襲機率（會隱藏預測圓錐）';

  @override
  String get mapLayerSatelliteNdwi => 'ひまわり 水體指數';

  @override
  String get disasterMapOverlayShelterTooltip => '顯示避難收容場所';

  @override
  String get mapNavHumidity => '濕度';

  @override
  String get reportDetailSortByIntensity => '依震度排序';

  @override
  String get homeRainTrendNoData => '無資料';

  @override
  String get mapLayerCategoryRadar => '雷達';

  @override
  String get meshtasticShortName => '簡稱';

  @override
  String get mapLayerSatelliteAirmass => 'ひまわり 氣團';

  @override
  String get dataSectionWeather => '氣象';

  @override
  String get aedHoursWeekday => '平日開放時間';

  @override
  String get homeActiveEventsTitle => '生效中事件';

  @override
  String get faq => '常見問題';

  @override
  String eewSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get reportFilterSort => '排序方式';

  @override
  String get meshtasticRegionConfirm =>
      '要將這台裝置切換為 TW 地區嗎？裝置會重新啟動並短暫斷線，上面的其他頻道也會一起改變。';

  @override
  String get dataEarthquakeSubtitle => '地震報告';

  @override
  String get typhoonNoActive => '目前無颱風';

  @override
  String get mapLayerSatelliteB11 => 'ひまわり 二氧化硫/雲相(B11)';

  @override
  String get navEvents => '事件';

  @override
  String get onboardingTermsTitle => '服務條款';

  @override
  String get mapOsmOverlay => '詳細地圖';

  @override
  String get mapOsmOverlayHint => '顯示更完整的道路、建物與地名';

  @override
  String get mapOsmDetails => '詳細設定';

  @override
  String get moreDataSources => '資料來源';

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
    return '已啟用 $enabled / 共 $total 個圖層';
  }

  @override
  String get mapOsmSurface => '地表';

  @override
  String get mapOsmParks => '公園';

  @override
  String get mapOsmLandUse => '土地利用';

  @override
  String get mapOsmAirportAreas => '機場區域';

  @override
  String get mapOsmWater => '水域';

  @override
  String get mapOsmRivers => '河川';

  @override
  String get mapOsmBoundaries => '邊界';

  @override
  String get mapOsmBuildings => '建物';

  @override
  String get mapOsmRoads => '道路';

  @override
  String get mapOsmRoadNames => '道路名稱';

  @override
  String get mapOsmWaterNames => '水域名稱';

  @override
  String get mapOsmPeaks => '山峰';

  @override
  String get mapOsmAirportNames => '機場名稱';

  @override
  String get mapOsmPlaceNames => '地名';

  @override
  String get mapOsmPoi => '地標';

  @override
  String get mapOsmHouseNumbers => '門牌號碼';

  @override
  String get mapOsmRestoreAll => '全部恢復';

  @override
  String get mapOsmSectionNatural => '地表與自然';

  @override
  String get mapOsmSectionRoadsAndBuildings => '道路與建物';

  @override
  String get mapOsmSectionLabelsAndPlaces => '地名與標示';

  @override
  String get mapTownLabels => '鄉鎮名稱';

  @override
  String get mapSettingsPanel => '地圖設定面板';

  @override
  String get notifySetFailed => '設定失敗,請稍後再試。';

  @override
  String get meshtasticDisconnect => '斷線';

  @override
  String get meshtasticUndecoded => '無法解密';

  @override
  String get notifyAnnouncement => '公告';

  @override
  String get onboardingIntroTitle => '歡迎使用 DPIP';

  @override
  String get regionCurrentUnavailable => '目前所在地不在服務範圍內';

  @override
  String get languageSystem => '系統預設';

  @override
  String get skyTimeSunset => '日落';

  @override
  String get mapLayerSatelliteDust => 'ひまわり 沙塵';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => '修改';

  @override
  String get weatherDynamicState => '天氣動態狀態';

  @override
  String get moonNow => '現在';

  @override
  String get moonSectionAppearance => '外觀';

  @override
  String get moonSectionRiseSet => '月出月落';

  @override
  String get moonSectionUpcoming => '接下來';

  @override
  String get moonSectionCalendar => '月曆';

  @override
  String get moonDistance => '距離';

  @override
  String get moonKilometres => '公里';

  @override
  String get moonApparentSize => '視直徑';

  @override
  String get moonRise => '月出';

  @override
  String get moonSet => '月落';

  @override
  String get moonNextNewMoon => '下次新月';

  @override
  String get moonAlwaysUp => '整日在地平線上';

  @override
  String get moonNoEvent => '當日無';

  @override
  String get sunTitle => '太陽';

  @override
  String get sunSectionDaylight => '日照';

  @override
  String get sunSectionTwilight => '曙暮光';

  @override
  String get sunSectionLight => '光線';

  @override
  String get sunSectionSundial => '日晷';

  @override
  String get sunSectionTerms => '節氣';

  @override
  String get sunRise => '日出';

  @override
  String get sunSet => '日沒';

  @override
  String get sunNoon => '正午';

  @override
  String get sunDayLength => '白晝長度';

  @override
  String get sunTwilightCivil => '民用';

  @override
  String get sunTwilightNautical => '航海';

  @override
  String get sunTwilightAstronomical => '天文';

  @override
  String get sunGoldenHourMorning => '晨間黃金時刻';

  @override
  String get sunGoldenHourEvening => '昏間黃金時刻';

  @override
  String get sunBlueHour => '藍調時刻';

  @override
  String get sunEquationOfTime => '均時差';

  @override
  String get sunMinutes => '分';

  @override
  String get solarTermNext => '下一個節氣';

  @override
  String get planetsTitle => '行星';

  @override
  String get planetsSectionTonight => '此刻';

  @override
  String get planetUp => '地平線上';

  @override
  String get planetDown => '地平線下';

  @override
  String get planetInGlare => '太近太陽';

  @override
  String get planetMagnitude => '亮度';

  @override
  String get planetElongation => '距日距角';

  @override
  String get planetSky => '時段';

  @override
  String get planetEvening => '昏星';

  @override
  String get planetMorning => '晨星';

  @override
  String get planetDistance => '距離';

  @override
  String get planetAu => '天文單位';

  @override
  String get planetAltitude => '仰角';

  @override
  String get planetMercury => '水星';

  @override
  String get planetVenus => '金星';

  @override
  String get planetMars => '火星';

  @override
  String get planetJupiter => '木星';

  @override
  String get planetSaturn => '土星';

  @override
  String get planetUranus => '天王星';

  @override
  String get planetNeptune => '海王星';

  @override
  String get solarTermVernalEquinox => '春分';

  @override
  String get solarTermPureBrightness => '清明';

  @override
  String get solarTermGrainRain => '穀雨';

  @override
  String get solarTermStartOfSummer => '立夏';

  @override
  String get solarTermGrainFull => '小滿';

  @override
  String get solarTermGrainInEar => '芒種';

  @override
  String get solarTermSummerSolstice => '夏至';

  @override
  String get solarTermMinorHeat => '小暑';

  @override
  String get solarTermMajorHeat => '大暑';

  @override
  String get solarTermStartOfAutumn => '立秋';

  @override
  String get solarTermEndOfHeat => '處暑';

  @override
  String get solarTermWhiteDew => '白露';

  @override
  String get solarTermAutumnalEquinox => '秋分';

  @override
  String get solarTermColdDew => '寒露';

  @override
  String get solarTermFrostDescent => '霜降';

  @override
  String get solarTermStartOfWinter => '立冬';

  @override
  String get solarTermMinorSnow => '小雪';

  @override
  String get solarTermMajorSnow => '大雪';

  @override
  String get solarTermWinterSolstice => '冬至';

  @override
  String get solarTermMinorCold => '小寒';

  @override
  String get solarTermMajorCold => '大寒';

  @override
  String get solarTermStartOfSpring => '立春';

  @override
  String get solarTermRainWater => '雨水';

  @override
  String get solarTermAwakeningOfInsects => '驚蟄';

  @override
  String get tonightTitle => '今夜';

  @override
  String get tonightSectionDark => '觀測窗口';

  @override
  String get tonightAstronomicalNight => '天文夜';

  @override
  String get tonightNeverDark => '整夜不全暗';

  @override
  String get tonightDarkWindow => '暗窗';

  @override
  String get tonightMoonAllNight => '月亮整夜在天上';

  @override
  String get tonightDarkTotal => '總暗時';

  @override
  String get tonightMoonlight => '月光';

  @override
  String get tonightSectionShowers => '流星雨';

  @override
  String get tonightRadiantDown => '輻射點不升起';

  @override
  String get tonightPerHour => '顆/時';

  @override
  String get tonightSectionSatellites => '衛星過境';

  @override
  String get tonightSectionTargets => '此刻可觀測目標';

  @override
  String get showerQuadrantids => '象限儀座';

  @override
  String get showerLyrids => '天琴座';

  @override
  String get showerEtaAquariids => '寶瓶座η';

  @override
  String get showerDeltaAquariids => '寶瓶座δ';

  @override
  String get showerPerseids => '英仙座';

  @override
  String get showerOrionids => '獵戶座';

  @override
  String get showerSouthernTaurids => '金牛座南';

  @override
  String get showerLeonids => '獅子座';

  @override
  String get showerGeminids => '雙子座';

  @override
  String get showerUrsids => '小熊座';

  @override
  String get deepSkyOpenCluster => '疏散星團';

  @override
  String get deepSkyGlobularCluster => '球狀星團';

  @override
  String get deepSkySpiralGalaxy => '螺旋星系';

  @override
  String get deepSkyEllipticalGalaxy => '橢圓星系';

  @override
  String get deepSkyIrregularGalaxy => '不規則星系';

  @override
  String get deepSkyPlanetaryNebula => '行星狀星雲';

  @override
  String get deepSkySupernovaRemnant => '超新星遺跡';

  @override
  String get deepSkyEmissionNebula => '發射星雲';

  @override
  String get deepSkyReflectionNebula => '反射星雲';

  @override
  String get deepSkyAsterism => '星群';

  @override
  String get almanacTitle => '曆法';

  @override
  String get almanacSectionToday => '今日';

  @override
  String get almanacGregorian => '西曆';

  @override
  String get almanacLunar => '農曆';

  @override
  String get almanacYear => '歲次';

  @override
  String get almanacMonthLength => '月大小';

  @override
  String get almanacLongMonth => '三十日';

  @override
  String get almanacShortMonth => '二十九日';

  @override
  String get almanacLeapPrefix => '閏';

  @override
  String get almanacSectionLunarEclipses => '月食';

  @override
  String get almanacSectionSolarEclipses => '日食';

  @override
  String get almanacNoSolarEclipse => '範圍內無';

  @override
  String get eclipseTotal => '全食';

  @override
  String get eclipsePartial => '偏食';

  @override
  String get eclipseAnnular => '環食';

  @override
  String get eclipsePenumbral => '半影食';

  @override
  String get zodiacRat => '鼠';

  @override
  String get zodiacOx => '牛';

  @override
  String get zodiacTiger => '虎';

  @override
  String get zodiacRabbit => '兔';

  @override
  String get zodiacDragon => '龍';

  @override
  String get zodiacSnake => '蛇';

  @override
  String get zodiacHorse => '馬';

  @override
  String get zodiacGoat => '羊';

  @override
  String get zodiacMonkey => '猴';

  @override
  String get zodiacRooster => '雞';

  @override
  String get zodiacDog => '狗';

  @override
  String get zodiacPig => '豬';

  @override
  String get tideTitle => '潮汐';

  @override
  String get tideDisclaimer => '僅為天文引潮力，非港口潮汐表。水位請參考氣象署公布之潮汐預報。';

  @override
  String get tideSectionNow => '此刻';

  @override
  String get tidePhase => '週期';

  @override
  String get tideSpring => '大潮';

  @override
  String get tideNeap => '小潮';

  @override
  String get tideMiddling => '中潮';

  @override
  String get tideLunarDistanceFactor => '月球引力';

  @override
  String get tideEquilibrium => '平衡潮高';

  @override
  String get tideMetres => '公尺';

  @override
  String get tidePerigeanSpring => '下次近地點大潮';

  @override
  String get tideSectionTurningPoints => '轉折點';

  @override
  String get tideHigh => '高';

  @override
  String get tideLow => '低';

  @override
  String get skyChartTitle => '星圖';

  @override
  String get skyChartNorth => '北';

  @override
  String get skyChartEast => '東';

  @override
  String get skyChartSouth => '南';

  @override
  String get skyChartWest => '西';

  @override
  String tonightElementAge(int days) {
    return '軌道資料 $days 天前';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leap$month 月 $day 日';
  }

  @override
  String get tonightNoShowers => '目前無流星雨';

  @override
  String get tonightNoPasses => '48 小時內無可見過境';

  @override
  String get tonightSatellitesUnavailable => '無法讀取軌道資料';

  @override
  String get tonightNoTargets => '無足夠高度的目標';

  @override
  String get skyChartUnavailable => '無法讀取星表';

  @override
  String get permissionSettingsTitle => '請到系統設定開啟';

  @override
  String get permissionSettingsHint => '返回 App 後會自動重新檢查。';

  @override
  String get permissionOpenSettings => '前往設定';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」已被拒絕，系統不會再詢問。請到設定中開啟。';
  }

  @override
  String get permissionGuideNotification => '請到系統設定中開啟通知權限。';

  @override
  String get permissionGuideForegroundLocation => '請到系統設定中開啟精確位置權限。';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '請在「$option」中改為「允許所有時間」。';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      '請到系統設定中允許背景執行,避免收到通知時被系統暫停。';

  @override
  String get permissionGuideUnusedPause => '若應用程式被標記為「未使用」,請在系統設定中改為「允許」。';

  @override
  String get permissionGuideUnusedFreeSpace => '若應用程式因暫存空間不足被暫停,請清除暫存後重新開啟。';

  @override
  String get permissionGuideUnusedRevoke => '若應用程式權限被撤銷,請在系統設定中重新授予。';

  @override
  String get permissionGuideUnusedPlayProtect =>
      '若被 Play 保護機制暫停,請到 Google Play 中檢查應用程式狀態。';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '請到「$vendor」的省電設定中,將本應用程式設為「不限制」。';
  }

  @override
  String get permissionLiveActivities => '即時動態';

  @override
  String get permissionLiveActivitiesDesc =>
      '強震即時警報發布期間，在鎖定畫面與動態島持續顯示最新資訊。關閉時仍會照常收到通知。';

  @override
  String get permissionGuideLiveActivities =>
      'iOS 無法直接開到這個開關。接下來會開啟「設定」中的 DPIP 頁面，請在其中開啟「即時動態」。';

  @override
  String get permissionTurnOff => '關閉';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '強震即時警報發布期間，在狀態列與通知欄持續顯示倒數與最新資訊。關閉時仍會照常收到通知。';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS 無法直接開到這個開關。接下來會開啟「設定」中的 DPIP 頁面，請在其中關閉「即時動態」。';

  @override
  String get permissionGuideLiveUpdate =>
      '請在接下來開啟的系統設定頁面中，允許 DPIP 顯示 Live Update。';

  @override
  String get permissionGuideLiveUpdateOff =>
      '請在接下來開啟的系統設定頁面中，關閉 DPIP 的 Live Update。';

  @override
  String get permissionSwitchOnTitle => '請到系統設定開啟';

  @override
  String get permissionSwitchOffTitle => '請到系統設定關閉';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」只能在系統設定中開啟。';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」只能在系統設定中關閉，關閉後仍會照常收到通知。';
  }

  @override
  String get notifyLivePresentationOn => '已開啟，點一下前往系統設定關閉';

  @override
  String get notifyLivePresentationOff => '已關閉，點一下前往系統設定開啟';

  @override
  String get permissionStillRequired => '仍然需要此權限,請到設定中開啟。';

  @override
  String get permissionVerifyManually => '請手動確認此權限已在系統設定中開啟。';

  @override
  String get permissionBackgroundLocationOption => '「允許所有時間」';

  @override
  String get displayTextSize => '文字大小';

  @override
  String get displayTextSizeDesc => '只調整 App 介面的文字，地圖上的文字維持原本大小。';

  @override
  String get displayTextWeight => '文字粗細';

  @override
  String get displayTextWeightDesc => '文字較粗時可能更容易閱讀。';

  @override
  String get displayContrast => '對比度';

  @override
  String get displayContrastDesc => '對比越高，文字與背景越分明。';

  @override
  String get displayColorVision => '色覺調整';

  @override
  String get displayColorVisionDesc => '整個 App 的顏色都會一併調整，包括地圖。';

  @override
  String get displayColorVisionNone => '標準';

  @override
  String get displayColorVisionProtan => '紅色弱';

  @override
  String get displayColorVisionDeutan => '綠色弱';

  @override
  String get displayColorVisionTritan => '藍黃色弱';

  @override
  String get displayPreviewSample => '地震報告範例';

  @override
  String get displayScaleSmall => '小';

  @override
  String get displayScaleDefault => '預設';

  @override
  String get displayScaleLarge => '大';

  @override
  String get displayScaleHuge => '特大';

  @override
  String get displayWeightNormal => '一般';

  @override
  String get displayWeightMedium => '中等';

  @override
  String get displayWeightBold => '粗體';

  @override
  String get displayContrastStandard => '標準';

  @override
  String get displayContrastMedium => '中等';

  @override
  String get displayContrastHigh => '高';

  @override
  String get meshtasticDirect => '直連';

  @override
  String meshtasticHopsAway(int n) {
    return '$n 跳';
  }

  @override
  String get meshtasticStatRelayShare => '為他人轉發';

  @override
  String get meshtasticStatRelayShareHint => '佔本機發送量的比例';

  @override
  String get meshtasticStatRelayValue => '轉發成功率';

  @override
  String get meshtasticStatRelaySolePath => '經常是唯一路徑 — 網絡依賴此節點';

  @override
  String get meshtasticStatRelayRedundant => '其他節點也覆蓋同樣路徑';

  @override
  String get meshtasticStatRedundancy => '重複接收';

  @override
  String get meshtasticStatThinEdge => '備援路徑少 — 一個中繼失效就可能斷線';

  @override
  String get meshtasticStatWellCovered => '有多條路徑可達';

  @override
  String get meshtasticStatErrorRate => '接收錯誤率';

  @override
  String get meshtasticStatErrorRateHint => '空中時間不變卻升高 = 干擾';

  @override
  String get meshtasticTraceRoute => '追蹤路由';

  @override
  String get meshtasticTracing => '追蹤中…';

  @override
  String get meshtasticTraceUnreadable => '無法解讀的回覆';

  @override
  String get meshtasticTraceOffline => '未連線至電台';

  @override
  String get meshtasticTraceCooldown => '電台限制每 30 秒一次';

  @override
  String get meshtasticTraceNoReply => '沒有回應 — 超出範圍或金鑰不同';

  @override
  String get meshtasticTraceDirect => '直達 — 中間無中繼';

  @override
  String meshtasticTraceHops(int n) {
    return '$n 跳';
  }

  @override
  String get moreDumpDiagnostics => '傾印除錯資訊及日誌';

  @override
  String get moreDumpDiagnosticsHint => '上載後複製連結';

  @override
  String get dumpIncludeSensitive => '包含精確位置';

  @override
  String get dumpIncludeSensitiveHint => '包含日誌及背景定位中的座標；未勾選時會以 null 取代';

  @override
  String get dumpUpload => '上載';

  @override
  String get dumpUploaded => '已上載';

  @override
  String get dumpLinkCopied => '連結已複製到剪貼簿';

  @override
  String get dumpCopyAgain => '再複製一次';

  @override
  String get dumpUploadFailed => '上載失敗，請稍後再試';

  @override
  String get rainScaleSection => '色階間距';

  @override
  String get rainScaleFine => '小間距';

  @override
  String get rainScaleCoarse => '大間距';

  @override
  String get notifyTestTitle => '測試通知';

  @override
  String get notifyTestIntro => '點一下就會實際發送該則警報。重大警報會以最大音量播放，並穿透靜音與勿擾模式。';

  @override
  String get notifyTestCriticalDenied => '這台裝置未允許「重要警告」，重大警報在靜音時同樣不會發出聲音。';

  @override
  String get notifyTestPermissionOff => '通知已關閉，測試不會有任何反應。';

  @override
  String get notifyTestBehaviourOverrides => '會穿透靜音與勿擾模式';

  @override
  String get notifyTestBehaviourAlerts => '有聲音並跳出橫幅，但手機靜音時不會響';

  @override
  String get notifyTestBehaviourSounds => '有聲音、不跳出橫幅，手機靜音時不會響';

  @override
  String get notifyTestBehaviourSilent => '無聲，只出現在通知中心';

  @override
  String get notifyTestFailed => '無法發送測試通知。';

  @override
  String get notifyTestLiveActivityIos => '即時動態';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      '點一下播放約 30 秒的測試地震，等卡片出現後再到鎖定畫面或動態島查看；震央會標示「（測試）」。';

  @override
  String get notifyTestLiveActivityBackground =>
      'App 在背景時無法開始新的即時動態，請在 App 內等卡片都出現後再離開。';

  @override
  String get notifyTestLiveUpdateHint =>
      '點一下播放約 30 秒的測試地震，到狀態列或通知欄查看；震央會標示「（測試）」。';

  @override
  String get notifyTestScenarioCwaReports => '氣象署地震速報';

  @override
  String get notifyTestScenarioCwaUpgrade => '氣象署升級為緊急地震速報';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM 精度提升';

  @override
  String get notifyTestScenarioTremLocalOverride => 'TREM 所在地以即時資料估算';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM 無震源參數推定';

  @override
  String get notifyTestScenarioTremFinal => 'TREM 強震到最終報';

  @override
  String get notifyTestScenarioTremCancel => 'TREM 取消報';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM 同時兩個地震';

  @override
  String get moreBugReports => '已回報的錯誤';

  @override
  String get bugTrackerEmpty => '還沒有已回報的錯誤';

  @override
  String get bugTrackerReplies => '回覆';

  @override
  String get bugTrackerGoToDiscord => '找不到你的問題？快前往 Discord 回報！';

  @override
  String get bugTrackerNoMatch => '沒有符合所選標籤的錯誤回報';

  @override
  String get bugTrackerDeveloper => '開發人員';

  @override
  String get bugTrackerCannotDisplay => '無法顯示此內容，請在 Discord 上查看';

  @override
  String get bugTrackerJoinDiscussion => '至 Discord 參與討論';

  @override
  String get bugTrackerSortLast => '最後討論';

  @override
  String get bugTrackerSortMostDiscussed => '最多討論';

  @override
  String get bugTrackerStaff => '工作人員';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return '所在地預估震度，$intensity。';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return '預估最大震度，$intensity。';
  }

  @override
  String get eewSpokenAnnouncementTitle => '朗讀預估震度';

  @override
  String get eewSpokenAnnouncementDescription => '開啟強震監視器時，先以語音朗讀預估震度，再播放警示音。';

  @override
  String get mapOverlaySectionData => '資料圖層';

  @override
  String get radarLightningOverlay => '顯示閃電';

  @override
  String get radarLightningOverlayHint => '顯示與畫面回波同一時間嘅落雷';

  @override
  String get radarLightningOverlaySubtitle => '喺目前嘅雷達回波上疊加同一時間嘅閃電落雷。';

  @override
  String get radarWindOverlay => '顯示風向';

  @override
  String get radarWindOverlayHint => '顯示與畫面回波同一時間嘅測站風向';

  @override
  String get radarWindOverlaySubtitle => '喺目前嘅雷達回波上疊加同一時間嘅測站風向同風速。';

  @override
  String get moreSectionAccessibility => '無障礙';

  @override
  String get eewSpokenAnnouncementOn => '開啟';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '先以語音朗讀預估震度，再播放警示音——警示音會因此延後一句話的長度。';

  @override
  String get eewSpokenAnnouncementOff => '關閉';

  @override
  String get mapLayerTsunami => '海嘯警報';

  @override
  String get tsunamiCurrent => '目前';

  @override
  String get tsunamiHistory => '歷史';

  @override
  String get tsunamiLegendEpicenter => '地震震央';

  @override
  String get tsunamiEarthquake => '地震資訊';

  @override
  String get tsunamiPredictions => '預估海嘯到達時間及波高';

  @override
  String get tsunamiObservations => '各地觀測到的海嘯';

  @override
  String get tsunamiBandOver3m => '超過 3 公尺';

  @override
  String get tsunamiBand1To3m => '1～3 公尺';

  @override
  String get tsunamiBand30cmTo1m => '0.3～1 公尺';

  @override
  String get tsunamiBandUnder30cm => '小於 0.3 公尺';

  @override
  String get tsunamiEmpty => '目前沒有海嘯警報';

  @override
  String get tsunamiEvent => '事件';

  @override
  String get tsunamiHistoryEmpty => '沒有歷史海嘯事件';

  @override
  String get tsunamiNoCurrent => '最近 7 天沒有海嘯警報事件';

  @override
  String tsunamiReportNumber(int n) {
    return '第 $n 報';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm 公分';
  }

  @override
  String get mapLayerLocationTrack => '軌跡';

  @override
  String get mapLayerLocationTrackSubtitle => '這部手機去過的地方，只存在本機';

  @override
  String get locationTrackRangeToday => '今日';

  @override
  String get locationTrackRangeDay => '單日';

  @override
  String get locationTrackRangeWeek => '7 日';

  @override
  String get locationTrackRangeMonth => '30 日';

  @override
  String get locationTrackRangeAll => '全部';

  @override
  String locationTrackRangePoints(String count) {
    return '$count 個點';
  }

  @override
  String get locationTrackRangeEmpty => '這段期間沒有紀錄';

  @override
  String get locationTrackLocalOnly =>
      '只會儲存在這部手機上，不會上載。解除安裝 App 或清除 App 資料後就會消失。';

  @override
  String get locationTrackEmpty => '還沒有軌跡';

  @override
  String get locationTrackEmptyBody => '允許背景位置後，這部手機會自動記錄移動軌跡。';

  @override
  String get locationTrackStorage => '儲存空間';

  @override
  String locationTrackStored(String count, String size) {
    return '已儲存 $count 個點 · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return '最早一點：$date';
  }

  @override
  String locationTrackLatest(String time) {
    return '最新一點：$time';
  }

  @override
  String get locationTrackCapacity =>
      '最多保留 50 MB，約可存 300 萬個點以上；以一般每日 100–300 個點估算，大約是數十年的紀錄。存滿後會先刪除最舊的點。';

  @override
  String locationTrackGapNote(int hours) {
    return '相隔超過 $hours 小時的點不會連線。';
  }

  @override
  String get locationTrackClear => '清除軌跡';

  @override
  String get locationTrackClearConfirm => '這部手機上記錄的所有軌跡都會刪除，而且無法復原。';

  @override
  String get locationTrackCleared => '已清除軌跡';

  @override
  String get locationTrackLegendNewer => '較新';

  @override
  String get locationTrackLegendOlder => '較舊';

  @override
  String get locationTrackLegendLatest => '最新位置';

  @override
  String get locationTrackLegendStay => '停留地點';

  @override
  String get locationTrackTimelineSection => '時間軸';

  @override
  String get locationTrackMetricDistance => '移動距離';

  @override
  String get locationTrackMetricPlaces => '停留地點';

  @override
  String get locationTrackMetricMoving => '移動時間';

  @override
  String get locationTrackStayLabel => '停留地點';

  @override
  String locationTrackStayDuration(String duration) {
    return '停留 $duration';
  }

  @override
  String get locationTrackTripWalking => '步行';

  @override
  String get locationTrackTripCycling => '踩單車';

  @override
  String get locationTrackTripDriving => '移動';

  @override
  String get locationTrackPrevDay => '前一日';

  @override
  String get locationTrackNextDay => '後一日';

  @override
  String get locationTrackPickDate => '選擇日期';

  @override
  String get locationTrackRecenter => '顯示全部軌跡';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours 小時';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get locationTrackDurationUnderMinute => '少於 1 分鐘';

  @override
  String get locationTrackDayEmptyAction => '查看最近 7 日';

  @override
  String get locationTrackMoreActions => '更多選項';

  @override
  String get locationTrackExportCsvGz => '匯出軌跡 (.csv.gz)';

  @override
  String get locationTrackImportMerge => '匯入並合併軌跡';

  @override
  String get locationTrackExportFailed => '匯出軌跡失敗';

  @override
  String locationTrackImportMerged(String added, String total) {
    return '已合併 $added 個新點（共 $total 個點）';
  }

  @override
  String get locationTrackImportEmpty => '檔案中沒有有效的軌跡資料';

  @override
  String get locationTrackImportFailed => '匯入軌跡失敗';

  @override
  String get eewCancelled => '已取消';

  @override
  String get eewCancelledNotice => '發布單位已取消此速報';

  @override
  String get eewFeedDown => '地震速報連接中斷，重新連接中…';

  @override
  String get notifyPresetSection => '快速設定';

  @override
  String get notifyPresetRecommended => '建議';

  @override
  String get notifyPresetRecommendedDescription =>
      '所在地的地震、天氣及防災警訊，以及海嘯消息及公告；略過與震度速報重複的地震報告';

  @override
  String get notifyPresetAll => '全部';

  @override
  String get notifyPresetAllDescription => '每個頻道均接收全部，包括全台各地的地震';

  @override
  String get notifyPresetEmergencyOnly => '僅緊急';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '只在攸關安全時通知：所在地震度 4 或以上的地震速報、所在地的天氣及防災警訊，以及海嘯警報';

  @override
  String get notifyPresetCustom => '自訂';

  @override
  String get notifyPresetCustomDescription => '在下方逐項調整各頻道';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '套用「$preset」？';
  }

  @override
  String get notifyPresetConfirmBody => '下方每個頻道都會改為這個組合，取代你逐項調整的設定。';

  @override
  String get notifyPresetApply => '套用';

  @override
  String get notifyPresetApplying => '正在套用…';

  @override
  String get onboardingNotifyTitle => '通知偏好';

  @override
  String get onboardingNotifyBody => '先選一個起點，之後隨時可以在「通知設定」中逐項調整。每個選項都會保留地震速報。';

  @override
  String get onboardingNotifySkip => '略過，之後再設定';

  @override
  String get seismometerTitle => '地震儀';

  @override
  String get seismometerIntensity => '計測震度';

  @override
  String seismometerCalibrating(int seconds) {
    return '校正中，請保持手機靜止（$seconds 秒）';
  }

  @override
  String seismometerBuffering(int percent) {
    return '累積資料中 $percent%';
  }

  @override
  String get seismometerMeasuring => '量測中';

  @override
  String get seismometerUnavailable => '這部裝置沒有可用的加速度計';

  @override
  String get seismometerSessionMax => '最大震度';

  @override
  String get seismometerAcceleration => '加速度';

  @override
  String get seismometerPeakAcceleration => '最大加速度';

  @override
  String get seismometerSampleRate => '取樣率';

  @override
  String get seismometerReset => '重設';

  @override
  String get seismometerDisclaimer =>
      '請將手機平放在穩固的平面上。手機感測器精度有限，量測結果僅供參考，並不代表中央氣象署發布的震度。';

  @override
  String get seismometerAlgorithm => '依 ES-Net 的 JMA 計測震度演算法計算';

  @override
  String get waveformLayerSubtitle => '測站最近 5 分鐘的即時波形與頻譜';

  @override
  String get waveformBand => '垂直向速度，1–10 Hz 濾波';

  @override
  String waveformBehind(int seconds) {
    return '延遲 $seconds 秒';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': '與那國島',
      'ISG': '石垣島',
      'JMJ2': '宮古島',
      'JOW': '沖繩',
      'HKPS': '香港',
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
  String get waveformMore => '用 QuakeNeko 查看更多';

  @override
  String get waveformTrace => '波形';

  @override
  String get waveformSpectrogram => '頻譜圖';

  @override
  String get waveformQuiet => '弱';

  @override
  String get waveformStrong => '強';

  @override
  String get waveformUsual => '平時';

  @override
  String get waveformDotEmpty => '沒有資料';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$station$plot，最近 5 分鐘';
  }

  @override
  String waveformNewest(String time) {
    return '最新資料 $time';
  }

  @override
  String get waveformNoData => '這個測站目前沒有傳送資料';

  @override
  String get waveformNoStations => '目前沒有測站在傳送資料';

  @override
  String get waveformDisclaimer => '這是儀器資料，僅供參考，不是官方的地震報告或警報。';

  @override
  String get trendRainPastHour => '過去 1 小時雨量';

  @override
  String get trendRainHourLastReading => '截至該小時最後一筆的 1 小時雨量';

  @override
  String get experimentalCategorySound => '音效';

  @override
  String get experimentalCategoryGraphics => '圖形';

  @override
  String get experimentalCategoryTools => '工具';

  @override
  String get experimentalSeismometer => '地震儀';

  @override
  String get experimentalSeismometerSubtitle => '在資料分頁顯示地震儀';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa 離線通訊（開發中）';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic 仍在開發中';

  @override
  String get experimentalMeshtasticWarningBody =>
      '這是尚未完善的功能，可能出現問題或無法使用。開啟後「更多」會出現 Mesh 入口，地圖亦會多一個 Mesh 圖層。';

  @override
  String get experimentalMeshtasticWarningConfirm => '仍要開啟';

  @override
  String get aiChatTitle => 'AI 助理';

  @override
  String get aiChatNew => '新對話';

  @override
  String get aiChatAbout => '說明';

  @override
  String get aiChatInputHint => '問問地震、天氣或颱風…';

  @override
  String get aiChatSend => '傳送';

  @override
  String get aiChatStop => '停止';

  @override
  String get aiChatDisclaimer => 'AI 可能出錯，緊急時請以官方警報為準。';

  @override
  String get aiChatEmptyTitle => '想知道甚麼？';

  @override
  String get aiChatSuggestionQuakes => '最近有地震嗎？';

  @override
  String get aiChatSuggestionRain => '我這裡今天會下雨嗎？';

  @override
  String get aiChatSuggestionTyphoon => '現在有颱風嗎？';

  @override
  String get aiChatSuggestionAlerts => '目前有哪些災害警報？';

  @override
  String get aiChatThinking => '思考中…';

  @override
  String get aiChatWaiting => '等待回應…';

  @override
  String get aiChatStopped => '已停止';

  @override
  String get aiChatOpenSettings => '開啟設定';

  @override
  String get aiChatCopied => '已複製';

  @override
  String get aiChatSetupTitle => '仍未設定 AI 服務';

  @override
  String get aiChatSetupBody => '填入你自己的 AI 服務網址、金鑰和模型就可以開始。';

  @override
  String get aiChatSetupAction => '前往設定';

  @override
  String get aiIntroTitle => 'AI 助理';

  @override
  String get aiIntroBody => '問問最近的地震、明天的天氣或颱風動態。AI 會先即時查詢 DPIP 的資料，再用你的語言回答。';

  @override
  String get aiIntroOwnKeyTitle => '使用你自己的 AI 服務';

  @override
  String get aiIntroOwnKeyBody =>
      '填入任何兼容 OpenAI 格式、支援工具呼叫的 AI 服務網址和金鑰，例如 OpenAI、Google Gemini、Anthropic、OpenRouter。用量和費用由你的 AI 服務計算。';

  @override
  String get aiIntroLocalTitle => '金鑰只會儲存在這部手機，對話不會儲存';

  @override
  String get aiIntroLocalBody =>
      'API 金鑰儲存在系統的金鑰庫（iOS 鑰匙圈、Android Keystore），不會上載到 ExpTech，也不會隨備份還原到其他手機。對話不會被儲存，關閉 App 後就會消失。';

  @override
  String get aiIntroDataTitle => '資料怎樣傳送';

  @override
  String get aiIntroDataBody =>
      '你的問題會從手機直接傳送到你設定的 AI 服務，不經過 ExpTech。AI 需要資料時，App 會向 DPIP 的公開資料伺服器查詢，只傳送查詢條件（例如地區代碼或日期），不包含金鑰和對話。為了知道「我這裡」是哪裡，你在 App 中的所在地和收藏的鄉鎮（只有名稱和代碼）會一併告訴 AI。';

  @override
  String get aiIntroCautionTitle => 'AI 可能出錯';

  @override
  String get aiIntroCautionBody =>
      'AI 的回答僅供參考。可能有危險時，請先保護自己，並以中央氣象署和政府的官方警報與指示為準。';

  @override
  String get aiIntroMcpTitle => '自己動手做';

  @override
  String get aiIntroMcpBody =>
      'DPIP 的資料亦以 MCP 伺服器形式開放，唯讀、不需要金鑰。可以接駁到 Claude、ChatGPT 或其他支援 MCP 的工具，做出你自己的應用。';

  @override
  String get aiIntroStart => '開始設定';

  @override
  String get aiMcpTitle => 'DPIP MCP 伺服器';

  @override
  String get aiMcpBody => '支援 Streamable HTTP 的 MCP 用戶端都可以直接使用這個網址。';

  @override
  String get aiMcpCopyUrl => '複製網址';

  @override
  String get aiMcpCopyConfig => '複製設定範例';

  @override
  String get aiMcpCopied => '已複製';

  @override
  String get aiSettingsTitle => 'AI 設定';

  @override
  String get aiSettingsService => 'AI 服務';

  @override
  String get aiSettingsServiceBody =>
      '任何兼容 OpenAI 格式（/chat/completions）並支援工具呼叫的服務都可以。點選下方的服務會自動填入網址。';

  @override
  String get aiSettingsBaseUrl => 'API 網址';

  @override
  String get aiSettingsBaseUrlHelper => 'API 的根網址，通常以 /v1 結尾。';

  @override
  String get aiSettingsUrlEmpty => '請輸入網址';

  @override
  String get aiSettingsUrlInvalid => '這不是有效的網址';

  @override
  String get aiSettingsUrlInsecure =>
      '請使用 https://。只有連接這部手機本身（localhost）時才可以用 http://。';

  @override
  String get aiSettingsApiKey => 'API 金鑰';

  @override
  String get aiSettingsApiKeyHelper => '只會儲存在這部手機的系統金鑰庫。不需要金鑰的服務可以留空。';

  @override
  String get aiSettingsApiKeySaved => '已儲存金鑰。留空會保留原本的金鑰；更換服務網址後會刪除。';

  @override
  String get aiSettingsShowKey => '顯示金鑰';

  @override
  String get aiSettingsHideKey => '隱藏金鑰';

  @override
  String get aiSettingsRemoveKey => '刪除已儲存的金鑰';

  @override
  String get aiSettingsKeyRemoved => '已刪除金鑰';

  @override
  String get aiSettingsModel => '模型';

  @override
  String get aiSettingsModelHelper =>
      '需要支援工具呼叫（function calling）的模型。點右邊的按鈕可以取得服務的模型清單。';

  @override
  String get aiSettingsModelEmpty => '請輸入或選擇模型';

  @override
  String get aiSettingsFetchModels => '取得模型清單';

  @override
  String get aiSettingsFilterModels => '搜尋模型';

  @override
  String get aiSettingsNoModels => '這個服務沒有列出任何模型，請直接輸入名稱。';

  @override
  String get aiSettingsSave => '儲存';

  @override
  String get aiSettingsSaved => '已儲存';

  @override
  String get aiSettingsSaveFailed => '無法儲存設定，請再試一次。';

  @override
  String get aiSettingsPrivacy => '私隱';

  @override
  String get aiSettingsPrivacyBody =>
      '金鑰只會儲存在這部手機的系統金鑰庫，不會上載到 ExpTech。對話只在手機和你的 AI 服務之間傳送，不會被儲存。AI 查詢資料時，只有查詢條件會傳送到 DPIP 的資料伺服器。';

  @override
  String get aiSettingsForget => '清除所有 AI 設定';

  @override
  String get aiSettingsForgetTitle => '清除 AI 設定？';

  @override
  String get aiSettingsForgetBody => '會從這部手機刪除網址、模型和金鑰。';

  @override
  String get aiSettingsForgetConfirm => '清除';

  @override
  String get aiSettingsForgotten => '已清除 AI 設定';

  @override
  String get aiToolEarthquake => '地震資料';

  @override
  String get aiToolWeather => '天氣資料';

  @override
  String get aiToolTyphoon => '颱風資料';

  @override
  String get aiToolTsunami => '海嘯資料';

  @override
  String get aiToolNotices => '災害通知';

  @override
  String get aiToolPlaces => '地點';

  @override
  String get aiToolTimeline => '資料時間';

  @override
  String get aiToolOther => '資料';

  @override
  String aiToolRunning(String subject) {
    return '正在查詢$subject…';
  }

  @override
  String aiToolDone(String subject) {
    return '已查詢$subject';
  }

  @override
  String aiToolFailed(String subject) {
    return '$subject查詢失敗';
  }

  @override
  String get aiErrorUnauthorized => 'API 金鑰無效、過期，或沒有使用這個模型的權限。';

  @override
  String get aiErrorNotFound => '找不到 API 或模型，請檢查網址和模型名稱。';

  @override
  String get aiErrorRateLimited => '已達到 AI 服務的速率限制或額度上限，請稍後再試或檢查計劃。';

  @override
  String get aiErrorRejected => 'AI 服務拒絕了這個請求，所選的模型可能不支援工具呼叫。';

  @override
  String get aiErrorServer => 'AI 服務暫時出錯，請稍後再試。';

  @override
  String get aiErrorNetwork => '無法連接 AI 服務，請檢查網絡。';

  @override
  String get aiErrorTimeout => 'AI 服務太久沒有回應。';

  @override
  String get aiErrorBadResponse => '無法辨識 AI 服務的回應，這個網址可能不是兼容 OpenAI 格式的 API。';

  @override
  String get aiErrorToolsUnavailable => '暫時無法連接 DPIP 資料伺服器，請稍後再試。';

  @override
  String get aiErrorTooManySteps => 'AI 查詢了太多次資料仍未有結論，請把問題問得更具體。';

  @override
  String aiErrorServiceSaid(String detail) {
    return '服務的訊息：$detail';
  }

  @override
  String get locationModeTitle => '所在地與通知區域';

  @override
  String get locationModeAuto => '自動（GPS 定位）';

  @override
  String get locationModeAutoSubtitle => '依手機的位置決定所在地與通知區域，移動時自動更新。建議使用。';

  @override
  String get locationModeManual => '手動指定鄉鎮';

  @override
  String get locationModeManualSubtitle => '固定使用你選的鄉鎮，並停用 GPS。';

  @override
  String locationModeManualSummary(String place) {
    return '手動：$place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '目前為手動設定。所在地與所有通知都固定在$place，GPS 已停用；你不在這裡時，可能收不到所在地的緊急警報。';
  }

  @override
  String get locationModeSwitchToAuto => '切回自動（GPS）';

  @override
  String get locationModeChangeTown => '變更鄉鎮';

  @override
  String get locationModeWarningTitle => '除非必要，請勿手動設定';

  @override
  String get locationModeWarningGpsOff => 'GPS 會停用，所在地不再隨你移動';

  @override
  String get locationModeWarningFixedTown => '地震速報、海嘯、警特報等所有通知，都只依你選的鄉鎮發送';

  @override
  String get locationModeWarningMayMiss => '不在這個鄉鎮時，可能收不到所在地的緊急警報';

  @override
  String get locationModeWarningHint => '除非手機無法定位，否則請保持自動。';

  @override
  String get locationModeWarningAcknowledge => '我了解手動設定可能讓我收不到所在地的緊急警報';

  @override
  String get locationModeWarningContinue => '仍要手動設定';

  @override
  String get locationModeKeepAuto => '保持自動';

  @override
  String get locationModePickTownTitle => '選擇鄉鎮';

  @override
  String get locationModeSwitchedToAuto => '已切回自動，改用 GPS 定位';

  @override
  String get homeManualLocationHint => '所在地為手動設定，點此可切回自動';

  @override
  String locationModeWarningDismiss(int days) {
    return '關閉，$days 天後再提醒';
  }

  @override
  String get locationModeManualBadge => '所在地為手動設定';

  @override
  String get eventHazardEarthquake => '地震';

  @override
  String get eventHazardTsunami => '海嘯';

  @override
  String get eventHazardWind => '強風';

  @override
  String get eventHazardHeavyRain => '暴雨';

  @override
  String get eventHazardFlood => '水浸';

  @override
  String get eventHazardRiverRise => '河道水位';

  @override
  String get eventHazardDamRelease => '水塘排洪';

  @override
  String get eventHazardSwell => '大浪';

  @override
  String get eventHazardDebrisFlow => '泥石流';

  @override
  String get eventHazardLandslideDam => '堰塞湖';

  @override
  String get eventHazardThunderstorm => '雷暴';

  @override
  String get eventHazardFog => '大霧';

  @override
  String get eventHazardRoadClosure => '道路封閉';

  @override
  String get eventHazardAnnouncement => '公告';

  @override
  String get eventHazardClosure => '停工停課';

  @override
  String get eventHazardOther => '其他';

  @override
  String get eventStatusCancelled => '已取消';

  @override
  String get eventStatusOpenEnded => '結束時間未定';

  @override
  String get eventStatusActive => '生效中';

  @override
  String get eventStatusEnded => '已結束';

  @override
  String eventReportSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get eventReportKindIssue => '發出';

  @override
  String get eventReportKindUpdate => '更新';

  @override
  String get eventReportKindCorrect => '已更正';

  @override
  String get eventReportKindCancel => '取消';

  @override
  String get eventReportKindUnknown => '未知';

  @override
  String get eventDetailTitle => '事件詳情';

  @override
  String get eventDetailReports => '歷次報告';

  @override
  String eventDetailEnds(String time) {
    return '結束時間：$time';
  }

  @override
  String get eventDetailEndsUndetermined => '未定';

  @override
  String get eventDetailShowOriginal => '顯示原文';

  @override
  String get eventDetailShowTranslation => '顯示翻譯';

  @override
  String eventDetailShowAll(int count) {
    return '顯示全部（$count）';
  }

  @override
  String get eventDetailShowLess => '收起';

  @override
  String get eventDetailEewLatest => '最新推算';

  @override
  String get eventDetailIntensityByArea => '各地震度';

  @override
  String get eventDetailMissingStations => '未有回傳的測站';

  @override
  String get eventDetailTsunamiByArea => '各地區預測';

  @override
  String get eventDetailTsunamiObserved => '實際觀測';

  @override
  String get eventDetailAffectedAreas => '受影響地區';

  @override
  String get eventDetailStations => '測站';

  @override
  String get eventFactMagnitude => '規模';

  @override
  String get eventFactDepth => '深度';

  @override
  String get eventFactMaxIntensity => '最高震度';

  @override
  String get eventFactEpicenter => '震中';

  @override
  String get eventFactOriginTime => '發震時間';

  @override
  String get eventFactSerial => '報數';

  @override
  String get eventFactWaveHeight => '浪高';

  @override
  String get eventFactArrivalTime => '到達時間';

  @override
  String get eventFactRainfall => '每小時雨量';

  @override
  String get eventFactWindSpeed => '風速';

  @override
  String get eventFactGust => '陣風';

  @override
  String get eventFactVisibility => '能見度';

  @override
  String get eventFactWaterLevel => '水位';

  @override
  String get eventFactWarningLevel => '警戒水位';

  @override
  String get eventFactLightningStrikes => '雷擊次數';

  @override
  String get eventFactRoad => '道路';

  @override
  String get eventFactLocation => '地點';

  @override
  String get eventFactStation => '監測站';

  @override
  String get eventUntranslatedTag => '尚未翻譯';

  @override
  String get eventUntranslatedNotice => '這則還沒有翻譯成你使用的語言，先顯示中文原文。';

  @override
  String get liveUpdateChannelName => '地震速報即時動態';

  @override
  String get liveUpdateChannelDescription => '在狀態列持續顯示最新一報與震波抵達倒數，不會發出聲音。';

  @override
  String get liveUpdateKindWarning => '緊急地震速報';

  @override
  String get liveUpdateKindForecast => '地震速報';

  @override
  String get liveUpdateKindCancelled => '取消報';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial(最終)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial(取消)';
  }

  @override
  String get liveUpdateSourceCwa => '氣象署';

  @override
  String get liveUpdatePrecisionUsable => '精度可用';

  @override
  String get liveUpdatePrecisionLow => '精度低';

  @override
  String get liveUpdatePrecisionAssumed => '假定震源';

  @override
  String get liveUpdateNoSourceParameters => '無震源參數推定';

  @override
  String get liveUpdateLocalRealtime => '所在地・即時';

  @override
  String get liveUpdateMaxEstimate => '最大預估';

  @override
  String get liveUpdateArrived => '抵達';

  @override
  String get liveUpdateCancelledChip => '取消';

  @override
  String get liveUpdateNotProvided => '未提供';

  @override
  String get liveUpdateNoteCancelled => '剛剛的緊急地震速報已被取消';

  @override
  String get liveUpdateNoteFinal => '請注意今後的資訊。';

  @override
  String get liveUpdateNoteSevere => '緊急地震速報的特別警報，請注意自身安全。';

  @override
  String get liveUpdateNoteFirstAlert => '緊急地震速報已發布，請警惕強烈震動。';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '因檢測到較大的加速度，故預估震度 $intensity。';
  }

  @override
  String get liveUpdateNoteDirect => '根據即時數據，直接估算的預估震度。';

  @override
  String get liveUpdateNoteLowPrecision => '僅使用了有限數量的觀測點，地震震央的精度可能較低。';

  @override
  String get liveUpdateDisclaimer => '最終結果應以氣象署發布之內容為準';

  @override
  String get liveUpdateIntensityLevelSuffix => '級';

  @override
  String get liveUpdateIntensityLowerSuffix => '弱';

  @override
  String get liveUpdateIntensityUpperSuffix => '強';

  @override
  String get liveUpdateArrivalLabel => '抵達';

  @override
  String get notifyVolumeSection => '音量';

  @override
  String get notifyVolumeExplain =>
      '鬧鐘音量在手機靜音或震動時通常仍會響；通知音量跟著手機的通知音量，靜音或震動時不會響。';

  @override
  String get notifyVolumeChoiceAlarm => '鬧鐘音量';

  @override
  String get notifyVolumeChoiceNotification => '通知音量';

  @override
  String get notifyVolumeChoiceByLevel => '依警報等級';

  @override
  String get notifyVolumeChoiceByLevelDetail => '重大警報用鬧鐘音量，其他用通知音量';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume（預設）';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => '露點';

  @override
  String get homeDetailRainChance => '降雨機率';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '最高 $pop% · 平均濕度 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '降雨高峰 $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return '最強風 $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return '體感 $min°–$max°';
  }

  @override
  String get homeDetailElevation => '海拔';

  @override
  String homeDetailBeaufort(String level) {
    return '$level 級';
  }

  @override
  String get moreSectionAccount => '帳戶';

  @override
  String get accountTitle => 'ExpTech 帳戶';

  @override
  String get accountSignedOut => '未登入';

  @override
  String get accountOptional => '登入是選用的。地震速報、天氣和通知不需要帳戶也能使用。';

  @override
  String get accountSignIn => '登入或註冊';

  @override
  String get accountSigningIn => '登入中…';

  @override
  String get accountSignInHint => '會開啟瀏覽器。輸入電郵地址和收到的驗證碼即可，不需要密碼。第一次登入會建立帳戶。';

  @override
  String accountUserId(String id) {
    return '用戶 ID $id';
  }

  @override
  String get accountManage => '管理帳戶';

  @override
  String get accountDelete => '刪除帳戶';

  @override
  String get accountDeleteHint => '會開啟網頁，在那裡完成刪除。';

  @override
  String get accountSignOut => '登出';

  @override
  String get accountSignOutTitle => '要登出 ExpTech 帳戶嗎？';

  @override
  String get accountSignOutBody => '會從這部手機移除登入資料，並撤銷這部手機的存取權。';

  @override
  String get accountSignOutNotRevoked =>
      '已從這部手機登出，但連不上伺服器，無法撤銷存取權。你可以到帳戶管理頁刪除名為「DPIP」的 Token。';

  @override
  String get accountErrorNetwork => '連不上登入伺服器，請檢查網絡後再試一次。';

  @override
  String get accountErrorServer => '登入伺服器發生問題，請稍後再試。';

  @override
  String get accountErrorRejected => '登入沒有完成，請再試一次。';

  @override
  String get accountErrorTooManyTokens =>
      '這個帳戶的 API Token 數量已達上限。請到帳戶管理頁刪除不用的 Token，再登入一次。';

  @override
  String get accountErrorNoBrowser => '無法開啟瀏覽器。';

  @override
  String get accountErrorStorage => '這部手機無法安全儲存登入資料，所以沒有登入。';

  @override
  String get accountErrorExpired => '登入已失效，請重新登入。';

  @override
  String get mapEventNoArea => '呢則事件冇可標示嘅範圍';

  @override
  String get mapEventAreaFailed => '無法載入事件範圍';

  @override
  String yearReviewTitle(int year) {
    return '你嘅 $year 年度回顧';
  }

  @override
  String get yearReviewBannerSubtitle => '睇吓呢一年你喺 DPIP 留低嘅足跡';

  @override
  String get yearReviewClose => '閂埋';

  @override
  String yearReviewIntroHeadline(int year) {
    return '你嘅 $year 年度回顧';
  }

  @override
  String get yearReviewIntroBody => '呢一年，DPIP 陪住你留意每次地震同天氣變化。';

  @override
  String get yearReviewTapHint => '撳一下繼續';

  @override
  String get yearReviewPrivacyNote => '本機資料唔會上載到伺服器。';

  @override
  String get yearReviewUsageTitle => '使用回顧';

  @override
  String get yearReviewUsageEmpty => '仲未有使用紀錄，明年見。';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return '由 $date 開始記錄，明年見。';
  }

  @override
  String get yearReviewUsageOpens => '開啟次數';

  @override
  String get yearReviewUsageActiveDays => '使用日數';

  @override
  String get yearReviewUsageMinutes => '使用時間';

  @override
  String get yearReviewUsageBusiestHour => '最常開啟嘅時段';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => '最常睇';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 日',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分鐘',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => '行過嘅地方';

  @override
  String get yearReviewTrackEmpty => '開咗背景定位先會記錄足跡';

  @override
  String get yearReviewTrackKmLabel => '移動距離（公里）';

  @override
  String yearReviewTrackLoop(String laps) {
    return '等於環島 $laps 圈';
  }

  @override
  String get yearReviewTrackPlaces => '去過嘅地點';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => '定位點';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => '最常出門嘅月份';

  @override
  String yearReviewTrackMonth(int month) {
    return '$month 月';
  }

  @override
  String get yearReviewTrackNorth => '最北';

  @override
  String get yearReviewTrackSouth => '最南';

  @override
  String get yearReviewTrackEast => '最東';

  @override
  String get yearReviewTrackWest => '最西';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => '有感地震';

  @override
  String get yearReviewQuakesEmpty => '設定所在地後就可以睇';

  @override
  String get yearReviewQuakesFelt => '震度 1 以上嘅次數';

  @override
  String get yearReviewQuakesNone => '呢一年冇感地震紀錄';

  @override
  String get yearReviewQuakesMaxIntensity => '最大震度';

  @override
  String get yearReviewQuakesStrongest => '最強嘅一次';

  @override
  String get yearReviewQuakesMagnitudeLabel => '規模';

  @override
  String yearReviewQuakesCity(String city) {
    return '以 $city 計算';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return '你嘅 $year 同 DPIP';
  }

  @override
  String get yearReviewSummaryOpens => '開啟次數';

  @override
  String get yearReviewSummaryDistance => '移動距離';

  @override
  String get yearReviewSummaryQuakes => '有感地震';

  @override
  String get yearReviewSummaryNoData => '仲未有資料';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km 公里';
  }

  @override
  String get yearReviewShare => '分享';

  @override
  String get yearReviewShareFailed => '分享唔到，請再試一次';

  @override
  String yearReviewShareSubject(int year) {
    return '我嘅 $year 年度回顧';
  }

  @override
  String get yearReviewPlacesTitle => '待過嘅地方';

  @override
  String get yearReviewPlacesTowns => '去過嘅鄉鎮市區';

  @override
  String get yearReviewPlacesTopTitle => '待得最耐嘅地方';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours 個鐘';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town（$city）';
  }

  @override
  String get yearReviewPlacesOvernight => '最常過夜';

  @override
  String get yearReviewPlacesEmpty => '開咗背景定位先會記錄去過嘅地方';

  @override
  String get yearReviewWeatherTitle => '所在地嘅天氣';

  @override
  String get yearReviewWeatherHottest => '最熱';

  @override
  String get yearReviewWeatherColdest => '最凍';

  @override
  String get yearReviewWeatherWettest => '最高時雨量（mm）';

  @override
  String get yearReviewWeatherDays => '記錄日數';

  @override
  String get yearReviewWeatherEmpty => '仲未有天氣紀錄';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return '由 $date 開始記錄，明年見';
  }

  @override
  String get yearReviewQuakeMonthsTitle => '每月有感地震';

  @override
  String get yearReviewQuakeMonthsByMonth => '各月次數';

  @override
  String get yearReviewQuakeDistribution => '震度分布';

  @override
  String get yearReviewQuakeLatest => '最近一次';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => '揀分享圖';

  @override
  String get yearReviewPictureSummary => '總覽';

  @override
  String get yearReviewPictureUsage => '使用時間';

  @override
  String get yearReviewPicturePlaces => '去過嘅地方';

  @override
  String get yearReviewPictureTrack => '移動軌跡';

  @override
  String yearReviewPictureTrackNote(int month) {
    return '呢張圖會畫出你 $month 月行過嘅大概路線（準確至約 1 公里），睇到嘅人可能估到你成日去邊。';
  }

  @override
  String get yearReviewPictureFailed => '整唔到分享圖，請再試一次。';

  @override
  String get yearReviewPictureSummaryCaption => '一張圖睇晒呢一年';

  @override
  String get yearReviewPictureUsageCaption => '你通常幾點開 DPIP';

  @override
  String get yearReviewPicturePlacesCaption => '喺地圖上點亮去過嘅鄉鎮市區';

  @override
  String get yearReviewTaiwanQuakesTitle => '台灣呢一年嘅地震';

  @override
  String get yearReviewTaiwanQuakesCount => '規模 4.0 以上嘅地震';

  @override
  String get yearReviewTaiwanQuakesLegend => '縣市顏色係最大震度，✕ 係震央，越大震度越強';

  @override
  String get yearReviewTaiwanQuakesByMonth => '各月規模 4.0 以上嘅地震';

  @override
  String get yearReviewTaiwanQuakesEmpty => '拎唔到全國地震資料';

  @override
  String get yearReviewTaiwanQuakesNone => '呢一年冇規模 4.0 以上嘅地震';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String typhoonValueLat(String lat) {
    return '北緯 $lat 度';
  }

  @override
  String get onboardingSkipBody =>
      '未授權定位與通知,DPIP 將無法即時通知你所在地的地震與災害。你仍可稍後在設定中開啟。';

  @override
  String get rainInterval24h => '24 時';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return '預計 $minutes 分鐘後停止下大雨';
  }

  @override
  String get mapTimelineObserved => '觀測';

  @override
  String get mapTimelineScrubPaused => '拖動過快，影格更新已暫停；放慢速度即可恢復。';

  @override
  String get regionSelectTitle => '選擇地區';

  @override
  String get skyTimeNoon => '正午';

  @override
  String get radarCountyOutlineSubtitle => '讓縣市界線在雷達回波下仍然清楚。';

  @override
  String get mapLayerSatelliteB03 => 'ひまわり 可見光-紅(B03)';

  @override
  String get reportFilterIntensity => '震度';

  @override
  String get mapLayerLightning => '閃電';

  @override
  String get restroomTypeMale => '男廁所';

  @override
  String get meshtasticLastReceived => '最近接收';

  @override
  String get reportDetailSortByCounty => '依縣市排序';

  @override
  String get onboardingPermUnusedApp => '保持 App 啟用';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android 會暫停你長期未開啟的 App 並撤銷其權限，這會讓災害警報無法送達你所在地。';

  @override
  String get onboardingPermBackgroundExec => '背景執行';

  @override
  String get onboardingPermBackgroundExecDesc => '關閉時，App 不會被喚醒回報你的位置。';

  @override
  String get onboardingPermVendorPower => '手機廠商省電設定';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand 會停止你最近沒開過的 App 的背景作業。App 無法偵測或變更，請手動允許。';
  }

  @override
  String get homeRainTrendScattered => '可能會有零星降雨';

  @override
  String get meshtasticUptime => '運行時間';

  @override
  String get weatherRankingTempExtremes => '溫度極值';

  @override
  String get themeLight => '淺色';

  @override
  String get mapTerrainReliefHint => '在底圖上顯示立體地形陰影';

  @override
  String get meshtasticEmptyMessage => '（空白訊息）';

  @override
  String get moreSectionRegion => '地區';

  @override
  String get mapLayerSatellite => 'ひまわり 紅外線(B13)';

  @override
  String get aedHoursSaturday => '週六開放時間';

  @override
  String get moonPhaseNew => '新月';

  @override
  String get notifySectionEew => '地震速報';

  @override
  String get mapResetNorth => '回到北方';

  @override
  String get rainInterval2d => '2 日';

  @override
  String get mapTownLabelsHint => '放大時顯示鄉鎮名稱';

  @override
  String get commonCancel => '取消';

  @override
  String get notifyOptTsunamiWarning => '只接收海嘯警報';

  @override
  String get mapLayerSatelliteBtdFog => 'ひまわり 夜間霧';

  @override
  String get moreSectionAdvanced => '進階';

  @override
  String get moreSectionMesh => 'Mesh 網路';

  @override
  String get weatherRankingExtremeRange => '日溫差';

  @override
  String get permissionsTitle => '權限檢查';

  @override
  String get permissionsAttention => '權限需要處理';

  @override
  String get permissionsBody => 'DPIP 需要這些權限才能即時通知你。收不到警報時，通常就是其中一項尚未開啟。';

  @override
  String get notifySettingsMenu => '通知設定';

  @override
  String mapAppDefault(String app) {
    return '$app（預設）';
  }

  @override
  String get trendRange24h => '24 小時';

  @override
  String get mapLayerStyleJmaTooltip => '灰階為底，−40 °C 以下上色，凸顯雲頂高度';

  @override
  String get mapLayerRain => '雨量';

  @override
  String get mapLayerQpesums => '未來 1 小時降水預報';

  @override
  String get mapOverlaySectionMap => '地圖';

  @override
  String get mapTerrainRelief => '地形立體感';

  @override
  String get mapLegendCollapse => '收合圖例';

  @override
  String get updateAvailableTitle => '有新版本';

  @override
  String updateAvailableBody(String version) {
    return '新版本 $version 已發布。';
  }

  @override
  String get updateAvailableStoreBody => '商店已有新的更新可供下載。';

  @override
  String get updateSkip => '略過此次';

  @override
  String get updateViewChangelog => '查看更新內容';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play 商店';

  @override
  String get updateDownload => '下載更新';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '從 $from 更新至 $to';
  }

  @override
  String get changelogShowSnapshots => '顯示測試版';

  @override
  String get changelogTitle => '更新日誌';

  @override
  String get reportFilterOrderDesc => '降序';

  @override
  String get meshtasticExcludeMqttSubtitle => '經網際網路橋接、並非無線電聽到的節點';

  @override
  String get reportFilterIntensityInfoTitle => '震度新制與舊制';

  @override
  String get mapLayerTyphoon => '颱風';

  @override
  String get radarOverlayMenuTooltip => '雷達圖層選項';

  @override
  String get meshtasticNodes => '節點';

  @override
  String get meshtasticSend => '傳送';

  @override
  String get typhoonOverlayStormL7Tooltip => '七級暴風圈＋平均圓（紫色）';

  @override
  String get aedType => '場所類型';

  @override
  String get termsOfService => '服務條款';

  @override
  String get typhoonLegendCircle25 => '十級風暴風圈';

  @override
  String get sponsorTitle => '支援 DPIP';

  @override
  String get mapNavSatellite => '衛星';

  @override
  String homeRainTrendUpdated(String time) {
    return '更新 $time';
  }

  @override
  String get onboardingNext => '下一步';

  @override
  String get weatherRankingMergeTown => '鄉鎮';

  @override
  String get mapLayerMonitor => '強震監視器';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP 官方 Threads';

  @override
  String get moreInstagram => 'DPIP 官方 Instagram';

  @override
  String get moreFacebook => 'DPIP Facebook 粉專';

  @override
  String get sponsorSubscriptions => '訂閱制';

  @override
  String typhoonValueLon(String lon) {
    return '東經 $lon 度';
  }

  @override
  String get skyTime => '天空時間';

  @override
  String get weatherModeCloudy => '多雲';

  @override
  String get skyTimeDusk => '暮色';

  @override
  String get meshtasticFirmware => '韌體';

  @override
  String get reportFilterDateEndNote => '結束日：當日 24:00（臺北時間）';

  @override
  String get reportFilterSortMagnitude => '規模';

  @override
  String get meshtasticSilent => '已靜默';

  @override
  String get mapLayerCategoryEarthquake => '地震與海嘯';

  @override
  String get mapLayerSatelliteB12 => 'ひまわり 臭氧(B12)';

  @override
  String get restroomCategoryOther => '其他';

  @override
  String homeForecastHighLow(String high, String low) {
    return '最高 $high°C · 最低 $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => '開啟設定';

  @override
  String get mapLegendExpand => '圖例';

  @override
  String get monitorIntensityRanking => '各地震度排行';

  @override
  String get eewNone => '目前沒有地震速報';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => '海嘯消息、海嘯警報';

  @override
  String get meshtasticLayerOptions => '節點選項';

  @override
  String get onboardingAgreeContinue => '同意並繼續';

  @override
  String get commonRetry => '重試';

  @override
  String get meshtasticNodeId => '節點 ID';

  @override
  String reportDetailNumbered(String number) {
    return '編號 $number 顯著有感地震';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => '含平均圓';

  @override
  String get disasterMapOverlayRestroomTooltip => '顯示公廁';

  @override
  String get weatherRankingTitle => '觀測排行';

  @override
  String get homeRainTrendHeavySustained => '未來 1 小時會有持續大雨';

  @override
  String get notifySectionTsunami => '海嘯';

  @override
  String get restroomCategoryPark => '公園';

  @override
  String get moreLinkOpenFailed => '無法開啟連結';

  @override
  String get themeDark => '深色';

  @override
  String get sponsorRestore => '恢復購買';

  @override
  String get meshtasticChannelWorking => '正在設定 DPIP 頻道…';

  @override
  String get meshtasticRegionSwitch => '切換為 TW';

  @override
  String get meshtasticTraffic => '流量';

  @override
  String get mapLayerStyleBdTooltip => 'Dvorak BD 曲線——熱帶氣旋強度分析的階梯灰階';

  @override
  String get disasterMapOverlayAedTooltip => '顯示 AED 位置';

  @override
  String get mapLayerHumidity => '濕度';

  @override
  String get mapLayerSatelliteTransparentNight => '夜間 = 透明,顯示底圖';

  @override
  String get meshtasticScanning => '掃描中…';

  @override
  String regionSelectFull(int max) {
    return '最多只能選擇 $max 個地區';
  }

  @override
  String get meshtasticNewMessages => '新訊息';

  @override
  String get meshtasticBatteryHistory => '電量歷史';

  @override
  String get meshtasticStatAvg => '平均';

  @override
  String get meshtasticStatPeak => '峰值';

  @override
  String get meshtasticStatDrain => '掉電';

  @override
  String get meshtasticStatEta => '預估可用';

  @override
  String get meshtasticStatFull => '充滿';

  @override
  String get meshtasticStatTrend => '趨勢';

  @override
  String get meshtasticStatCharging => '充電中';

  @override
  String get meshtasticStatStable => '穩定';

  @override
  String get meshtasticNodesTotal => '已知';

  @override
  String get meshtasticNodesOnline => '在線';

  @override
  String get meshtasticRx => '接收';

  @override
  String get meshtasticTx => '發送';

  @override
  String get meshtasticNodesHistory => '節點數歷史';

  @override
  String get meshtasticTrafficHistory => '流量歷史';

  @override
  String meshtasticEtaHours(int n) {
    return '約 $n 小時';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '約 $n 天';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'ExpTech 官方網站';

  @override
  String get navMore => '更多';

  @override
  String get meshtasticDpipChannel => 'DPIP 頻道';

  @override
  String get disasterMapOverlaySectionLayers => '圖層';

  @override
  String get mapLayerSatelliteB05 => 'ひまわり 近紅外(B05)';

  @override
  String get typhoonLabelNe => '東北側';

  @override
  String get meshtasticCopied => '已複製訊息';

  @override
  String get reportListEmpty => '目前沒有地震報告';

  @override
  String get reportListEnd => '已到最後一頁';

  @override
  String get mapLayerSatelliteTruecolor => 'ひまわり 真彩色';

  @override
  String get typhoonOverlaySectionExtra => '覆蓋層';

  @override
  String get eewSWave => '震波';

  @override
  String get meshtasticBusyTitle => '另一個 App 正在使用這台裝置';

  @override
  String get restroomCategoryCultural => '文化育樂活動場所';

  @override
  String get typhoonLabelWind => '近中心最大風速';

  @override
  String get radarGlobalOutlineHint => '各國國界外框';

  @override
  String get notifyEvacuation => '防災資訊';

  @override
  String get typhoonLegendCircle15 => '七級風暴風圈';

  @override
  String get dataSectionAstronomy => '天文';

  @override
  String get homeRainTrendLightSustained => '未來 1 小時會有持續小雨';

  @override
  String get commonError => '發生錯誤';

  @override
  String get moonPhaseWaningCrescent => '殘月';

  @override
  String get meshtasticPower => '電力';

  @override
  String get mapTimelineNow => '現在';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => '報告頁面';

  @override
  String get trendRange7d => '7 天';

  @override
  String typhoonWarningAreas(String areas) {
    return '警戒區域：$areas';
  }

  @override
  String get rainIntervalSection => '統計時間';

  @override
  String get notifyTitle => '通知';

  @override
  String get meshtasticTxPower => '發射功率';

  @override
  String get restroomCategoryLabel => '類別';

  @override
  String get sponsorRestoring => '正在恢復購買…';

  @override
  String get sponsorIntro =>
      'DPIP 致力於提供即時防災資訊，沒有廣告或其他營利模式。您的支援能幫助我們維持伺服器運作並持續開發。';

  @override
  String get typhoonLabelStormAvg => '十級風平均暴風半徑';

  @override
  String get restroomCategoryCommercial => '商業營業場所';

  @override
  String get aedRegion => '縣市區域';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return '預計 $minutes 分鐘後停止下小雨';
  }

  @override
  String get reportDetailInfo => '詳細資訊';

  @override
  String get mapNavWind => '風向';

  @override
  String get windForecastOverlayMenuTooltip => '風場預報圖層選項';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute分';
  }

  @override
  String get rainInterval6h => '6 時';

  @override
  String get restroomTypeUnspecified => '未設定';

  @override
  String get typhoonOverlayProbabilityHint => '會隱藏預測圓錐';

  @override
  String get mapLayerSatelliteGlobalOutline => '國界';

  @override
  String get mapNavTemperature => '溫度';

  @override
  String get typhoonLegendForecastPoint => '預測點';

  @override
  String get reportListYesterday => '昨天';

  @override
  String get moreSectionLinks => '相關連結';

  @override
  String get feedOffline => '連線中斷';

  @override
  String freshnessSavedCopy(String age) {
    return '無法連線・顯示 $age前的資料';
  }

  @override
  String get freshnessSavedCopyUnknownAge => '無法連線・顯示先前儲存的資料';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分鐘',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小時',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => '重播中';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '顯示';

  @override
  String get rainInterval3d => '3 日';

  @override
  String get defaultMapLayerSubtitle => '開啟地圖分頁時顯示此圖層，底部導覽列圖示與文字會一併更新。';

  @override
  String get aedDescription => '備註';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '雷達回波（對齊颱風報文時間）';

  @override
  String get onboardingPermLocationDesc => '依你所在位置推送在地警報。';

  @override
  String get mapLayerSatelliteB16 => 'ひまわり 二氧化碳(B16)';

  @override
  String get homeActiveEventsEmpty => '目前沒有生效中的事件';

  @override
  String get typhoonLabelPosition => '中心位置';

  @override
  String get weatherRankingBy => '依';

  @override
  String get typhoonIntensityMild => '輕度颱風';

  @override
  String get windForecastGlobalOutlineHint => '各國國界外框';

  @override
  String get rainInterval1h => '1 時';

  @override
  String get eewLocalIntensity => '所在地預估';

  @override
  String get mapLayerRadar => '雷達合成回波圖';

  @override
  String get restroomCategoryReligious => '宗教禮儀場所';

  @override
  String get meshtasticRole => '角色';

  @override
  String get mapLayerSatelliteCloudCloudy => '有雲';

  @override
  String get skyTimeSunrise => '日出';

  @override
  String get meshtasticJumpToLatest => '跳到最新';

  @override
  String get meshtasticNoMessages => '尚無訊息';

  @override
  String get onboardingPermNotifyDesc => '在地震、天氣與災害發生時,即時傳遞警報通知。';

  @override
  String get radarTownOutline => '鄉鎮界線';

  @override
  String get mapLayerStyleSection => '顯示樣式';

  @override
  String get disasterMapOverlayMenuTooltip => '防災地圖圖層';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => '近期聽到';

  @override
  String get typhoonLabelSw => '西南側';

  @override
  String typhoonForecastLead(String hours) {
    return '預測 +$hours 小時';
  }

  @override
  String get changelogTypeStable => '正式版';

  @override
  String get mapLayerSatelliteTransparentClear => '晴空 = 透明,顯示底圖';

  @override
  String get mapOverlaySectionReference => '參考圖層';

  @override
  String get mapLayerSatelliteB02 => 'ひまわり 可見光-綠(B02)';

  @override
  String get weatherRankingEmpty => '目前沒有可排序的觀測';

  @override
  String get notifySectionOther => '其他';

  @override
  String get weatherRankingCurrent => '當下';

  @override
  String get weatherRankingLatest => '最新';

  @override
  String get weatherRankingPickTime => '選擇資料時間';

  @override
  String get weatherRankingRainMissingAt => '此時間沒有雨量資料';

  @override
  String weatherRankingMeta(String time, int count) {
    return '資料時間：$time\n共 $count 觀測點';
  }

  @override
  String get onboardingTermsAgree => '我已閱讀並同意服務條款';

  @override
  String get mapLayerSatelliteTransparentNoVegetation => '< 0.1 = 透明(無植被)';

  @override
  String get notifyOptLocalIntensity4 => '所在地震度4以上';

  @override
  String get eewArrived => '已抵達';

  @override
  String get meshtasticNoDevices => '找不到 Meshtastic 裝置';

  @override
  String get mapLayerCategoryLife => '生活';

  @override
  String get reportFilterSortIntensity => '震度';

  @override
  String get meshtasticStateDisconnected => '未連線';

  @override
  String get typhoonIntensityIntense => '強烈颱風';

  @override
  String get mapLayerOrderTitle => '調整圖層順序';

  @override
  String get mapLayerShow => '顯示圖層';

  @override
  String get mapLayerHide => '隱藏圖層';

  @override
  String get mapLayerShowAll => '全部顯示';

  @override
  String get mapLayerHideAll => '全部隱藏';

  @override
  String get dpmYes => '是';

  @override
  String get meshtasticNoHistory => '歷史紀錄還不夠';

  @override
  String get reportDetailLocalIntensityUnavailable => '沒有震度訊息';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => '深度';

  @override
  String get onboardingScrollHint => '往下捲動以繼續';

  @override
  String get mapNavQpesums => '預報';

  @override
  String get notifyAdvisory => '天氣警特報';

  @override
  String get reportFilterReset => '重設';

  @override
  String get mapLayerSatelliteMndwi => 'ひまわり 改良水體指數';

  @override
  String get typhoonOverlaySectionStorm => '暴風圈';

  @override
  String get moonPhaseFull => '滿月';

  @override
  String meshtasticBinaryPayload(String size) {
    return '二進位內容 · $size';
  }

  @override
  String get moonPhaseWaningGibbous => '虧凸月';

  @override
  String get replayEewWaiting => '目前重播時間尚無速報資料';

  @override
  String get replayEewRetrying => '速報資料載入失敗，正在重試';

  @override
  String get replayEewUnavailable => '速報資料暫時無法取得';

  @override
  String get replayEewNone => '此次重播未偵測到速報資料';

  @override
  String get replayEewNoneDetail => '已取樣事件開始、中段與結束';

  @override
  String get reportFilterIntensityInfoModernTitle => '新制（2020 起）';

  @override
  String typhoonDataTime(String time) {
    return '資料時間\n$time';
  }

  @override
  String get restroomTypeAccessible => '無障礙廁所';

  @override
  String get moreSectionAbout => '關於';

  @override
  String get meshtasticSelectDevice => '選擇裝置';

  @override
  String get onboardingIntroBody =>
      'DPIP 是與你並肩的防災夥伴,整合強震即時警報、地震報告、天氣與各類災害資訊,在關鍵時刻即時通知你。\n\n• 地震:強震即時警報、震度速報與地震報告\n• 天氣:雷雨即時訊息、天氣警特報\n• 海嘯與防災資訊\n\n接下來,我們會請你閱讀服務條款,並授權幾項讓 DPIP 能即時守護你的權限。';

  @override
  String get shelterCapacityLabel => '收容人數';

  @override
  String get reportShareTitle => '地震分享圖';

  @override
  String get reportSharePreview => '地震分享圖預覽';

  @override
  String get reportSharePreviewUpdating => '地震分享圖預覽更新中';

  @override
  String get reportShareFormat => '格式';

  @override
  String get reportShareStoryFormat => '限時動態';

  @override
  String get reportSharePostFormat => '社群貼文';

  @override
  String get reportShareLandscapeFormat => '橫式圖片';

  @override
  String get reportShareMapMode => '地圖';

  @override
  String get reportShareTheme => '外觀';

  @override
  String get reportShareFollowApp => '跟隨 App';

  @override
  String get reportShareNoMap => '無地圖';

  @override
  String get reportShareCluster => '群集';

  @override
  String get reportShareStations => '測站';

  @override
  String get reportShareTowns => '鄉鎮';

  @override
  String get reportDetailImageSaveSettingsRequired => '請在設定中允許取用照片，再試一次儲存。';

  @override
  String get reportDetailImageSaveRestricted => '這部裝置限制了相簿取用權限。';

  @override
  String get reportDetailImageSaveUnavailable => '這部裝置不支援儲存到相簿。';

  @override
  String get reportShareInstagram => 'Instagram 限時動態';

  @override
  String get reportShareInstagramAccessibility => '分享到 Instagram 限時動態';

  @override
  String get reportShareInstagramUnavailable => '這部裝置目前無法使用 Instagram 限時動態。';

  @override
  String get reportShareInstagramOpened => '已開啟 Instagram。請在限時動態編輯器確認圖片。';

  @override
  String get reportShareInstagramLaunchFailed => '無法開啟 Instagram 限時動態，請重試。';

  @override
  String get reportShareOtherMethods => '其他分享方式';

  @override
  String get reportShareExporting => '正在匯出圖片';

  @override
  String get reportShareSend => '分享';

  @override
  String get reportShareCopy => '複製';

  @override
  String get reportShareSave => '儲存';

  @override
  String get reportShareCopied => '已複製圖片';

  @override
  String get reportShareCopyFailed => '無法複製圖片';

  @override
  String get reportShareUnsupportedLanguage => '地震分享圖目前僅支援繁體中文（臺灣）。';

  @override
  String get reportShareUnsupportedReport => '這份地震報告缺少可驗證的資料，無法產生分享圖。';

  @override
  String get reportShareRendererUnavailable => '此版本無法載入地震分享圖的原生函式庫。';

  @override
  String get reportShareRendererIncompatible => '原生函式庫不支援此格式。';

  @override
  String get reportShareCoverageTitle => '超出地圖支援範圍';

  @override
  String get reportShareCoverageMessage => '此地震報告的地圖範圍超出目前支援區域，你仍可使用資訊卡分享地震資訊。';

  @override
  String get reportShareSwitchToInformationCard => '切換至 4:5 資訊卡';

  @override
  String get reportShareTimeout => '產生分享圖逾時，請重試。';

  @override
  String get reportShareRenderFailed => '無法產生地震分享圖，請重試。';

  @override
  String get reportShareExportFailed => '無法開啟系統分享，請重試。';

  @override
  String get reportDetailImage => '地震報告圖';

  @override
  String get reportDetailIntensityMap => '等震度圖';

  @override
  String get reportDetailPgaMap => '最大地動加速度圖';

  @override
  String get reportDetailPgvMap => '最大地動速度圖';

  @override
  String get reportDetailIntensityMapUnavailable => '等震度圖尚未提供';

  @override
  String get reportDetailPgaMapUnavailable => '最大地動加速度圖尚未提供';

  @override
  String get reportDetailPgvMapUnavailable => '最大地動速度圖尚未提供';

  @override
  String get reportDetailImageLoadFailed => '圖片載入失敗，請重試';

  @override
  String get reportDetailImageRetry => '重試';

  @override
  String get meshtasticStateConfiguring => '設定中…';

  @override
  String get typhoonLabelGaleAvg => '七級風平均暴風半徑';

  @override
  String get onboardingPermNotify => '通知';

  @override
  String get meshtasticClearMessages => '清除訊息';

  @override
  String get meshtasticNotifyMessages => '新訊息通知';

  @override
  String get defaultMapLayerSettings => '地圖預設圖層';

  @override
  String get mapRecenterTaiwanTitle => '台灣置中';

  @override
  String get mapRecenterTaiwanSubtitle => '每次進入地圖都拉回整個台灣';

  @override
  String get eewSourceSettings => '地震速報來源';

  @override
  String get eewSourceSubtitle => '選擇要顯示哪些單位發布的地震速報。';

  @override
  String get eewSourceAll => '所有來源';

  @override
  String get eewSourceAllDescription => '顯示所有機構發布的地震速報。';

  @override
  String get eewSourceCwaOnly => '僅中央氣象署';

  @override
  String get eewSourceCwaOnlyDescription => '只顯示中央氣象署發布的地震速報。';

  @override
  String get moreSectionNotify => '通知';

  @override
  String get notifyUnavailable => '推播尚未就緒，請稍後再試。';

  @override
  String get mapLayerOrderReset => '回復預設順序';

  @override
  String get weatherRankingMergeCounty => '縣市';

  @override
  String get moreSectionApp => '取得 App';

  @override
  String get moreSectionBeta => '測試版';

  @override
  String get moreAndroidBeta => 'Android 測試版';

  @override
  String get moreTestFlight => 'iOS 測試版（TestFlight）';

  @override
  String get moreSectionPartners => '合作夥伴';

  @override
  String get morePartnersNote => '依合作時間先後排列。感謝這些個人與公司對防災的貢獻，他們讓 DPIP 成為可能。';

  @override
  String get morePartnerGeoscience => '巨科資訊有限公司';

  @override
  String get morePartnerTwds => '台灣數位串流有限公司';

  @override
  String get morePartnerThinktron => '興創知能股份有限公司';

  @override
  String get morePartnerJimsun => '阿良的嵌入式系統技術學習區';

  @override
  String get reportFilterIntensityInfoLegacyBody => '震度僅 0–7，沒有 5弱／5強／6弱／6強。';

  @override
  String get mapLayerSatelliteSst => 'ひまわり 海表溫度';

  @override
  String get qpesumsOverlayMenuTooltip => '定量降水預報圖層選項';

  @override
  String get mapTimelineFuture => '未來';

  @override
  String get typhoonLegendCircleAvg => '平均圓';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth 公里';
  }

  @override
  String get typhoonLabelSe => '東南側';

  @override
  String get radarTownOutlineHint => '較細的分區';

  @override
  String eewCountdown(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get typhoonLabelGust => '瞬間最大陣風';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => '使用條款';

  @override
  String get restroomTypeGenderNeutral => '性別友善廁所';

  @override
  String get notifyThunderstorm => '雷雨即時訊息';

  @override
  String get skyTimeGolden => '黃金時刻';

  @override
  String get moonAge => '月齡';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => '選擇鄉鎮後可查看預報';

  @override
  String get mapLayers => '圖層';

  @override
  String get mapImmersive => '沉浸式地圖';

  @override
  String get mapImmersiveExit => '結束沉浸式';

  @override
  String get meshtasticHardware => '硬體';

  @override
  String get languageSettings => '語言設定';

  @override
  String get language => '語言';

  @override
  String homeForecastFeelsLike(String temp) {
    return '體感 $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => '對齊報文時間';

  @override
  String get skyTimeDawn => '黎明';

  @override
  String get skyTimeAfternoon => '下午';

  @override
  String get meshtasticLastHeard => '最後聽到';

  @override
  String get typhoonWarningTitle => '颱風警報';

  @override
  String get moreSourceCode => '原始碼';

  @override
  String get mapLayerCategoryWeather => '氣象觀測';

  @override
  String get mapLayerSatelliteB09 => 'ひまわり 中層水氣(B09)';

  @override
  String get windForecastTownOutlineHint => '更細的網格';

  @override
  String get mapLayerSatelliteCloudmask => 'ひまわり 雲遮罩';

  @override
  String get mapAppCopyCoordinates => '複製座標';

  @override
  String get reportFilterIntensityInfoIntro =>
      '中央氣象署自 2020 年 1 月 1 日（臺北時間）起改用新制震度。';

  @override
  String get mapNavEarthquake => '地震';

  @override
  String get restroomGradeAverage => '普通級';

  @override
  String get mapLayerSatelliteBtdCo2 => 'ひまわり 卷雲/雲高';

  @override
  String get onboardingPermBackgroundDesc => '選擇「一律允許」,關閉 App 也能推送在地警報。';

  @override
  String get mapTimelineForecast => '預報';

  @override
  String get restroomTypeLabel => '廁所類型';

  @override
  String get navEarthquake => '地震';

  @override
  String get typhoonOverlayStormL10Tooltip => '十級暴風圈＋平均圓（黃色）';

  @override
  String get moonPhaseWaxingGibbous => '盈凸月';

  @override
  String get reportDetailTitle => '地震報告';

  @override
  String get moreTremReport => 'TREM 檢知報告';

  @override
  String weatherDataTime(String station, String time) {
    return '$station ∙ 資料時間 $time';
  }

  @override
  String get meshtasticNoNodes => '尚未聽到任何節點';

  @override
  String get meshtasticViaMqtt => '經 MQTT（網際網路）';

  @override
  String get radarCountyOutline => '縣市界線';

  @override
  String get commonClose => '關閉';

  @override
  String get restroomGradeLabel => '等級';

  @override
  String get rainIntervalNow => '今日';

  @override
  String get changelogCurrentVersion => '目前版本';

  @override
  String get typhoonLabelPressure => '中心氣壓';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '放大時顯示預測點詳細卡片';

  @override
  String get aedOpenRemark => '開放時間備註';

  @override
  String get onboardingPermsBody => '為了在災害發生的第一時間通知你,請授權以下權限。你隨時可以在系統設定中變更。';

  @override
  String get typhoonOverlaySectionWeather => '天氣底圖';

  @override
  String get notifyOptWeatherLocal => '接收所在地';

  @override
  String get mapNavRain => '雨量';

  @override
  String get moonDays => '天';

  @override
  String mapLegendUnit(String unit) {
    return '單位：$unit';
  }

  @override
  String get weatherModeClear => '晴天';

  @override
  String get meshtasticRadio => '電台';

  @override
  String get commonEmpty => '沒有資料';

  @override
  String get mapLayerSatelliteB01 => 'ひまわり 可見光-藍(B01)';

  @override
  String get meshtasticExternalPower => '外部供電';

  @override
  String get moonPhaseLastQuarter => '下弦月';

  @override
  String get reportFilterOrderAsc => '升序';

  @override
  String get reportFilterApply => '套用';

  @override
  String get reportDetailImageUnavailable => '報告圖尚未提供';

  @override
  String get reportDetailImageSave => '儲存圖片';

  @override
  String get reportDetailImageSaved => '已儲存到相簿';

  @override
  String get reportDetailImageSaveFailed => '儲存圖片失敗';

  @override
  String get reportDetailImageSavePermissionDenied => '需要相簿權限才能儲存圖片';

  @override
  String get reportDetailReplay => '重播';

  @override
  String get mapLayerRestroom => '公廁';

  @override
  String get restroomCategoryWelfare => '社福機構、集會場所';

  @override
  String get restroomGradeExcellent => '特優級';

  @override
  String get meshtasticLastSent => '最近送出';

  @override
  String get meshtasticName => '名稱';

  @override
  String get meshtasticScan => '掃描';

  @override
  String get mapLayerCategoryForecast => '數值預報';

  @override
  String get meshtasticChannelFailed => '無法設定 DPIP 頻道';

  @override
  String get themeSystem => '跟隨系統';

  @override
  String get mapLayerSatelliteNdvi => 'ひまわり 植生指數';

  @override
  String get typhoonLegendForecast => '預測路徑';

  @override
  String typhoonValueHpa(String n) {
    return '$n 百帕';
  }

  @override
  String get weatherPrecipitation => '降水量';

  @override
  String get moonNextFullMoon => '下次滿月';

  @override
  String get dpmSheetEmpty => '點選地圖上的標記查看詳情';

  @override
  String get onboardingSkipLeave => '仍要略過';

  @override
  String get aedPlaceDesc => '放置位置說明';

  @override
  String get onboardingSkipTitle => '尚未完成授權';

  @override
  String get restroomTypeFamily => '親子廁所';

  @override
  String typhoonValueKm(String n) {
    return '$n 公里';
  }

  @override
  String get onboardingPermBattery => '省電白名單';

  @override
  String get typhoonLabelNw => '西北側';

  @override
  String get moonPhaseWaxingCrescent => '眉月';

  @override
  String get restroomCategoryLeisure => '休閒娛樂場所';

  @override
  String get mapLayerTemperature => '溫度';

  @override
  String get aedCategory => '場所分類';

  @override
  String get meshtasticChannels => '頻道';

  @override
  String get monitorSpectrogramHint => '有地震？使用頻譜圖查看';

  @override
  String get monitorWaiting => '等待資料…';

  @override
  String get typhoonOverlayForecastCallouts => '預測點資訊';

  @override
  String get reportDetailEpicenter => '震央座標';

  @override
  String get meshtasticVoltage => '電壓';

  @override
  String get mapLayerMeshtasticSubtitle => '電台聽到過的 LoRa 網狀網路節點';

  @override
  String get mapLayerWind => '風向';

  @override
  String get reportDetailMagnitude => '地震規模';

  @override
  String get reportDetailAreaIntensity => '各地震度';

  @override
  String get rainInterval12h => '12 時';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => '強震監視器';

  @override
  String get onboardingStart => '開始使用';

  @override
  String sponsorPerMonth(String price) {
    return '$price / 月';
  }

  @override
  String get mapLayerPressure => '氣壓';

  @override
  String get mapLayerSatelliteB04 => 'ひまわり 近紅外(B04)';

  @override
  String get mapLayerSatelliteTransparentZero => '零差值 = 透明(無訊號)';

  @override
  String get shelterIndoorLabel => '室內收容';

  @override
  String get notifyOptOff => '關閉';

  @override
  String get reportFilterSortTime => '時間';

  @override
  String get mapLayerSatelliteCloudProbablyClear => '可能晴空';

  @override
  String get weatherModeThunderstorm => '雷雨';

  @override
  String get homeViewOnMap => '前往地圖察看';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '舊制（2020 以前）';

  @override
  String get typhoonLabelSpeed => '過去移動時速';

  @override
  String mapAppOpenFailed(String app) {
    return '無法開啟 $app';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB 合成(JMA 配方)';

  @override
  String get meshtasticReceived => '已接收';

  @override
  String get weatherRankingExtremeLow => '今日最低';

  @override
  String get mapLayerSatelliteB10 => 'ひまわり 低層水氣(B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => '可能有雲';

  @override
  String get mapLayerSatelliteTransparentNoWater => '≤ 0 = 透明(無水體)';

  @override
  String get shelterCategoryLabel => '適用災害';

  @override
  String get meshtasticStateConnecting => '連線中…';

  @override
  String get moonTitle => '月亮';

  @override
  String get weatherRankingGust => '陣風';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => '伺服器狀態';

  @override
  String get notifySectionWeather => '天氣';

  @override
  String get meshtasticPreset => '調變預設';

  @override
  String get dataSectionSeismic => '地震';

  @override
  String get changelogBodyEmpty => '此版本沒有說明。';

  @override
  String get changelogOpenOnGitHub => '在 GitHub 查看';

  @override
  String get radarGlobalOutline => '國界';

  @override
  String get notifyEew => '緊急地震速報';

  @override
  String get regionNationwide => '全國';

  @override
  String get regionCurrent => '所在地';

  @override
  String get meshtasticNotConnected => '尚未連線至裝置';

  @override
  String get weatherModeSnow => '下雪';

  @override
  String get mapLayerMeshtastic => 'Meshtastic 節點';

  @override
  String get moreDeveloper => '除錯資訊';

  @override
  String get mapLayerSatelliteB14 => 'ひまわり 長波紅外線(B14)';

  @override
  String get meshtasticChannelUse => '頻道使用率';

  @override
  String get mapNavLightning => '閃電';

  @override
  String get homeForecastEmpty => '目前沒有預報資料';

  @override
  String get sponsorOneTime => '單次支援';

  @override
  String get mapLayerSatelliteBtdSplit => 'ひまわり 分割視窗';

  @override
  String get onboardingPermBackground => '背景定位';

  @override
  String get aedEmergencyPhone => '緊急聯絡電話';

  @override
  String get dpmOpenInMaps => '開啟地圖';

  @override
  String get meshtasticNotifyNodes => '新節點通知';

  @override
  String get onboardingPermCriticalDesc => '讓危及生命的強震即時警報,即使在靜音或勿擾模式下也能發出聲響。';

  @override
  String get mapLayerSatelliteTransparentWarm => '晴空(暖端) = 透明,顯示底圖';

  @override
  String get meshtasticSent => '已送出';

  @override
  String get homeForecastTitle => '24小時預報';

  @override
  String get typhoonLegendWarningAreas => '警報區域';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '已隱藏 $count 個';
  }

  @override
  String get notifyOptLocalIntensity1 => '所在地震度1以上';

  @override
  String get mapTimelinePast => '歷史';

  @override
  String get restroomTypeFemale => '女廁所';

  @override
  String get reportListToday => '今天';

  @override
  String get meshtasticTapNode => '點選節點查看詳細資訊';

  @override
  String get commonLoading => '載入中…';

  @override
  String get typhoonIntensityModerate => '中度颱風';

  @override
  String get mapLayerSatelliteAsh => 'ひまわり 火山灰';

  @override
  String get rainInterval3h => '3 時';

  @override
  String get mapLayerCategorySatellite => '衛星';

  @override
  String get meshtasticChannelReady => 'DPIP 頻道已就緒';

  @override
  String get mapLayerSatelliteNightmicrophysics => 'ひまわり 夜間微物理';

  @override
  String get typhoonIntensityTd => '熱帶性低氣壓';

  @override
  String get reportFilterDate => '日期';

  @override
  String get sponsorRestoreUnavailable => '無法連線至商店，請稍後再試';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '尚未新增常用地區';

  @override
  String get onboardingPermBatteryDesc => '允許 DPIP 在背景持續運作,避免警報延遲或漏收。';

  @override
  String get mapNavDisaster => '防災';

  @override
  String get radarScanRangeSubtitle => '標示四座雷達實際觀測到的範圍。';

  @override
  String get aedHoursSunday => '週日開放時間';

  @override
  String get reportDetailOriginTime => '發震時間';

  @override
  String get trendNoData => '沒有趨勢資料';

  @override
  String get onboardingPermLocation => '定位';

  @override
  String get moreDiscord => 'Discord 社群';

  @override
  String get mapNavPressure => '氣壓';

  @override
  String get mapLayerSatelliteB13 => 'ひまわり 紅外線(B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => '目前沒有更新日誌';

  @override
  String get reportFilterDateStartNote => '開始日：當日 00:00（臺北時間）';

  @override
  String get eewTitle => '地震速報';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '已選 $count/$max';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'ひまわり 二氧化硫/雲相';

  @override
  String get meshtasticStateError => '錯誤';

  @override
  String get weatherModeOvercast => '陰天';

  @override
  String get reportDetailDepth => '震源深度';

  @override
  String get typhoonOverlayWarningTooltip => '標示警報區域縣市';

  @override
  String get reportFilterDatePick => '選擇日期';

  @override
  String get onboardingSkipStay => '返回授權';

  @override
  String get commonFetchFailed => '無法獲取資料,請稍後重試';

  @override
  String get shelterOutdoorLabel => '室外收容';

  @override
  String get meshtasticStateConnected => '已連線';

  @override
  String get mapNavRadar => '雷達';

  @override
  String get mapLayerSatelliteCloudClear => '晴空';

  @override
  String eewSummary(String magnitude, String depth) {
    return '規模 $magnitude・深度 $depth 公里';
  }

  @override
  String get locationBannerPermission => '尚未授權定位,無法針對你的所在地推送警報。';

  @override
  String get typhoonOverlayWeatherNoneTooltip => '不疊雷達或紅外線';

  @override
  String get radarCountyOutlineHint => '畫在回波之上';

  @override
  String get windForecastCountyOutlineHint => '繪製於風場之上';

  @override
  String get homeRainTrendTitle => '近 1 小時降水趨勢';

  @override
  String get moonPhaseFirstQuarter => '上弦月';

  @override
  String get mapLayerCategoryTyphoon => '颱風';

  @override
  String get meshtasticUtilization => '空中工時（24 小時）';

  @override
  String get restroomTypeMixed => '混合廁所';

  @override
  String get restroomGradeGood => '優等級';

  @override
  String get notifyTsunami => '海嘯資訊';

  @override
  String get navData => '資料';

  @override
  String get mapLayerSatelliteBtdWvirw => 'ひまわり 過衝雲頂';

  @override
  String get meshtasticReadingAge => '數值時間';

  @override
  String get mapAppCallFailed => '此裝置無法撥打電話';

  @override
  String get reportFilterAny => '不限';

  @override
  String get weatherRankingMergeTo => '合併至';

  @override
  String get notifyIntensity => '震度速報';

  @override
  String get rainIntervalMenu => '累積時段';

  @override
  String get reportDetailLocalFelt => '小區域有感地震';

  @override
  String get meshtasticDevice => '裝置';

  @override
  String get onboardingGrant => '授權';

  @override
  String get weatherModeRain => '雨天';

  @override
  String get shelterVulnerableOkLabel => '適合避難弱者安置';

  @override
  String get stationSheetEmpty => '點選任一測站查看觀測值';

  @override
  String get typhoonLegendProbability => '侵襲機率';

  @override
  String get reportFilterMagnitude => '規模';

  @override
  String get skyTimeMorning => '上午';

  @override
  String get experimentalFeatures => '實驗性功能';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '再點 $count 下，即可在「實驗性功能」顯示隱藏選項',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '已在「實驗性功能」顯示隱藏選項';

  @override
  String get experimentalUnlockAlready => '「實驗性功能」已顯示隱藏選項';

  @override
  String get onboardingTermsBody =>
      '使用 DPIP 前,請詳閱以下注意事項:\n\n• 任何資訊應以中央氣象署發布之內容為準。\n\n• 根據網路狀態、伺服器狀態、應用程式狀態、上游資料來源狀態等,有收不到資訊的可能性,我們會盡力避免此類情況,但不保證一定不會發生。\n\n• 強烈搖晃有機率比通知早抵達使用者所在地。\n\n• 地震速報為快速計算之結果,可能存在較大誤差,應理解並謹慎使用。\n\n• 任何不被官方所認可的行為均有可能承擔法律風險,請務必遵守相關規範。\n\n此外,為提供在地化警報,本服務會在前景及背景蒐集並上傳您的概略位置與裝置推播識別碼,僅用於決定應向您推送之警報。\n\n點選下方「同意並繼續」即表示您已閱讀、理解並同意上述事項。';

  @override
  String get reportFilterTitle => '篩選';

  @override
  String get onboardingPermCritical => '重大通知';

  @override
  String get onboardingPermUrgentAndroid => '勿擾模式下的重大通知';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '依需求選擇可在勿擾模式期間發出的重大通知。靜音、音量及目前模式仍會影響聲音。';

  @override
  String get permissionGuideUrgentAndroid => '請在頻道設定中選擇是否允許此通知打斷勿擾模式，再返回 DPIP。';

  @override
  String get urgentNotificationBypassesDnd => '勿擾模式期間仍允許通知';

  @override
  String get urgentNotificationFollowsDnd => '遵循勿擾模式';

  @override
  String trendCumulativeTotal(String total) {
    return '累計 $total mm';
  }

  @override
  String get languageName => '繁體中文(臺灣)';

  @override
  String get reportListEmptyFiltered => '沒有符合條件的地震報告';

  @override
  String get meshtasticExcludeMqtt => '隱藏 MQTT 節點';

  @override
  String get mapNavTyphoon => '颱風';

  @override
  String get weatherModeSand => '沙塵';

  @override
  String get notifyReport => '地震報告';

  @override
  String get mapAppCoordinatesCopied => '已複製座標';

  @override
  String get skyTimeNight => '夜晚';

  @override
  String get sponsorRecommended => '推薦';

  @override
  String get mapLayerSatelliteB15 => 'ひまわり 長波紅外線(B15)';

  @override
  String get weatherRankingWind => '風速';

  @override
  String get feedStale => '資料可能已過期';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · $level 級';
  }

  @override
  String get navHome => '首頁';

  @override
  String get meshtasticRegionLabel => '地區';

  @override
  String get mapLayerSatelliteCloudtop => 'ひまわり 雲頂溫度';

  @override
  String get moonTimelineCaption => '月相';

  @override
  String get openSourceLicenses => '引用套件';

  @override
  String get reportFilterSortDepth => '深度';

  @override
  String mapTimelineDataTime(String time) {
    return '資料時間 $time';
  }

  @override
  String get mapTimelineSemanticsLabel => '時間軸';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time，$date';
  }

  @override
  String get radarScanRange => '顯示掃描範圍';

  @override
  String get meshtasticHopLimit => '跳數上限';

  @override
  String get weatherRankingExtremeHigh => '今日最高';

  @override
  String get sponsorPrivacy => '隱私權政策';

  @override
  String get reportDetailLocalIntensity => '所在地的震度';

  @override
  String get mapLayerSatelliteNaturalcolor => 'ひまわり 自然色';

  @override
  String get meshtasticAirtime => '發射佔空比';

  @override
  String shelterCapacityValue(int n) {
    return '$n 人';
  }

  @override
  String lightningLegendCc(int minutes) {
    return '雲間 · $minutes 分內';
  }

  @override
  String get meshtasticSendHint => '要廣播的訊息';

  @override
  String monitorDelay(String value) {
    return '延遲 $value ms';
  }

  @override
  String get dpmNo => '否';

  @override
  String get mapLayerSatelliteB08 => 'ひまわり 上層水氣(B08)';

  @override
  String get meshtasticReconnecting => '重新連線中…';

  @override
  String get radarTownOutlineSubtitle => '讓鄉鎮界線在雷達回波下仍然清楚。';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip => '紅外線（對齊颱風報文時間）';

  @override
  String get radarScanRangeHint => '框外空白代表未觀測';

  @override
  String typhoonPickerTd(String no) {
    return '熱帶性低氣壓 TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'ひまわり 水氣';

  @override
  String get regionAddButton => '新增地區';

  @override
  String get regionSearchHint => '搜尋縣市或鄉鎮市區';

  @override
  String get regionSearchEmpty => '找不到符合的縣市或鄉鎮市區';

  @override
  String get regionSearchTownHint => '搜尋鄉鎮市區';

  @override
  String get regionSearchTownEmpty => '找不到符合的鄉鎮市區';

  @override
  String get regionSearchTownsHeader => '鄉鎮市區';

  @override
  String get displaySettings => '顯示設定';

  @override
  String get restroomGradePoor => '不合格';

  @override
  String get restroomCategoryTourist => '觀光地區及風景區';

  @override
  String get locationBannerServiceOff => '定位服務已關閉,無法針對你的所在地推送警報。';

  @override
  String get mapLayerStyleTooltip => '顯示樣式';

  @override
  String lightningLegendCg(int minutes) {
    return '對地 · $minutes 分內';
  }

  @override
  String get skyTimeAuto => '自動';

  @override
  String get appLogs => 'App 日誌';

  @override
  String get feedConnecting => '連線中…';

  @override
  String get notifyBannerDisabled => '通知已關閉,將收不到災害警報。';

  @override
  String get weatherHumidity => '濕度';

  @override
  String typhoonValueMs(String n) {
    return '每秒 $n 公尺';
  }

  @override
  String homeForecastHumidity(String value) {
    return '濕度 $value%';
  }

  @override
  String get meshtasticBusyBody =>
      '請先在另一個 Meshtastic App 中斷線。兩個 App 同時連同一台裝置會互相搶走訊息，導致部分訊息遺失。';

  @override
  String get meshtasticChannelNoSlot => '沒有可用的頻道空位 — 請先在裝置上空出一個';

  @override
  String get restroomCategoryTransport => '交通';

  @override
  String get meshtasticBattery => '電量';

  @override
  String get meshtasticDistance => '距離';

  @override
  String get meshtasticSnrTrend => '訊號趨勢 (SNR)';

  @override
  String get meshtasticBatteryTrend => '電量趨勢';

  @override
  String get typhoonOverlayMenuTooltip => '颱風圖層選項';

  @override
  String get mapLayerSatelliteBtdOzone => 'ひまわり 對流層頂';

  @override
  String meshtasticRegionMismatch(String region) {
    return '裝置地區為 $region — DPIP 需要 TW';
  }

  @override
  String get notifySectionEarthquake => '地震';

  @override
  String get mapLayerDisasterMap => '防災地圖';

  @override
  String get weatherModeFog => '大霧';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => '氣象廳灰階慣例：溫度越低越白';

  @override
  String get moreAnnouncements => '公告';

  @override
  String get moreTagline => '防災資訊整合平台';

  @override
  String get moreVersionStable => '正式版';

  @override
  String get moreVersionNotes => '本次更新';

  @override
  String get moreVersionNotesHighlightsSubtitle => '這個版本做了哪些改變';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train 重點整理';
  }

  @override
  String get releaseHighlightsTabNormal => '做了哪些改變';

  @override
  String get releaseHighlightsTabAdvanced => '深入技術';

  @override
  String get releaseHighlightsEmpty => '目前沒有內容。';

  @override
  String get releaseHighlightsPrev => '上一頁';

  @override
  String get releaseHighlightsNext => '下一頁';

  @override
  String get releaseHighlightsDone => '完成';

  @override
  String get releaseHighlightsSeeNotes => '查看完整更新日誌';

  @override
  String get moreVersionNotesEmpty => '找不到目前版本的更新日誌';

  @override
  String get reportNotFound => '找不到這份地震報告';

  @override
  String get moreVersionSnapshot => '測試版';

  @override
  String get mapLayerSatelliteTransparentNoData => '無資料(陸地) = 透明';

  @override
  String get restroomCategoryGovernment => '民眾洽公場所';

  @override
  String get typhoonLegendCurrent => '目前中心';

  @override
  String get aedAddress => '地址';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => '測試版';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '震度為 0–4、5弱、5強、6弱、6強、7。篩選滑桿依新制；列表中較早的地震會以舊制標示顯示。';

  @override
  String get typhoonOverlayWeatherNone => '無';

  @override
  String get mapLayerStyleGray => '灰階（JMA）';

  @override
  String get weatherModeAuto => '自動';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto（$mode）';
  }

  @override
  String get typhoonLabelProbCircle => '70%機率圓';

  @override
  String get notifyOptAll => '接收全部';

  @override
  String get displayTheme => '主題';

  @override
  String get mapLayerSatelliteB07 => 'ひまわり 短波紅外(B07)';

  @override
  String get typhoonLabelDirection => '過去移動方向';

  @override
  String get regionManageTitle => '常用地區';

  @override
  String get regionSaveNote =>
      '通知依 GPS 或手動設定的所在地發送，常用地區僅供查看資訊，不影響通知發送。手動所在地請與實際位置保持一致，以免錯過當地通知。';

  @override
  String get typhoonLegendCone => '預測圓錐';

  @override
  String get moreCwaEew => '中央氣象署強震即時警報';

  @override
  String get onboardingPermsTitle => '權限授權';

  @override
  String get mapLayerStyleJma => '雲頂強調（JMA）';

  @override
  String get rainInterval10m => '10 分';

  @override
  String get meshtasticConnectAnyway => '仍要連線';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'ひまわり 近紅外(B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance => '低反射率/夜間 = 透明,顯示底圖';

  @override
  String chartHourLabel(int hour) {
    return '$hour時';
  }

  @override
  String get mapLayerShelter => '避難收容場所';

  @override
  String get typhoonOverlayProbabilityTooltip => '顯示侵襲機率（會隱藏預測圓錐）';

  @override
  String get mapLayerSatelliteNdwi => 'ひまわり 水體指數';

  @override
  String get disasterMapOverlayShelterTooltip => '顯示避難收容場所';

  @override
  String get mapNavHumidity => '濕度';

  @override
  String get reportDetailSortByIntensity => '依震度排序';

  @override
  String get homeRainTrendNoData => '無資料';

  @override
  String get mapLayerCategoryRadar => '雷達';

  @override
  String get meshtasticShortName => '簡稱';

  @override
  String get mapLayerSatelliteAirmass => 'ひまわり 氣團';

  @override
  String get dataSectionWeather => '氣象';

  @override
  String get aedHoursWeekday => '平日開放時間';

  @override
  String get homeActiveEventsTitle => '生效中事件';

  @override
  String get faq => '常見問題';

  @override
  String eewSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get reportFilterSort => '排序方式';

  @override
  String get meshtasticRegionConfirm =>
      '要將這台裝置切換為 TW 地區嗎？裝置會重新啟動並短暫斷線，上面的其他頻道也會一起改變。';

  @override
  String get dataEarthquakeSubtitle => '地震報告';

  @override
  String get typhoonNoActive => '目前無颱風';

  @override
  String get mapLayerSatelliteB11 => 'ひまわり 二氧化硫/雲相(B11)';

  @override
  String get navEvents => '事件';

  @override
  String get onboardingTermsTitle => '服務條款';

  @override
  String get mapOsmOverlay => '詳細地圖';

  @override
  String get mapOsmOverlayHint => '顯示更完整的道路、建物與地名';

  @override
  String get mapOsmDetails => '詳細設定';

  @override
  String get moreDataSources => '資料來源';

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
    return '已啟用 $enabled / 共 $total 個圖層';
  }

  @override
  String get mapOsmSurface => '地表';

  @override
  String get mapOsmParks => '公園';

  @override
  String get mapOsmLandUse => '土地利用';

  @override
  String get mapOsmAirportAreas => '機場區域';

  @override
  String get mapOsmWater => '水域';

  @override
  String get mapOsmRivers => '河川';

  @override
  String get mapOsmBoundaries => '邊界';

  @override
  String get mapOsmBuildings => '建物';

  @override
  String get mapOsmRoads => '道路';

  @override
  String get mapOsmRoadNames => '道路名稱';

  @override
  String get mapOsmWaterNames => '水域名稱';

  @override
  String get mapOsmPeaks => '山峰';

  @override
  String get mapOsmAirportNames => '機場名稱';

  @override
  String get mapOsmPlaceNames => '地名';

  @override
  String get mapOsmPoi => '地標';

  @override
  String get mapOsmHouseNumbers => '門牌號碼';

  @override
  String get mapOsmRestoreAll => '全部恢復';

  @override
  String get mapOsmSectionNatural => '地表與自然';

  @override
  String get mapOsmSectionRoadsAndBuildings => '道路與建物';

  @override
  String get mapOsmSectionLabelsAndPlaces => '地名與標示';

  @override
  String get mapTownLabels => '鄉鎮名稱';

  @override
  String get mapSettingsPanel => '地圖設定面板';

  @override
  String get notifySetFailed => '設定失敗，請稍後再試。';

  @override
  String get meshtasticDisconnect => '斷線';

  @override
  String get meshtasticUndecoded => '無法解密';

  @override
  String get notifyAnnouncement => '公告';

  @override
  String get onboardingIntroTitle => '歡迎使用 DPIP';

  @override
  String get regionCurrentUnavailable => '目前所在地不在服務範圍內';

  @override
  String get languageSystem => '系統預設';

  @override
  String get skyTimeSunset => '日落';

  @override
  String get mapLayerSatelliteDust => 'ひまわり 沙塵';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => '修改';

  @override
  String get weatherDynamicState => '天氣動態狀態';

  @override
  String get moonNow => '現在';

  @override
  String get moonSectionAppearance => '外觀';

  @override
  String get moonSectionRiseSet => '月出月沒';

  @override
  String get moonSectionUpcoming => '接下來';

  @override
  String get moonSectionCalendar => '月曆';

  @override
  String get moonDistance => '距離';

  @override
  String get moonKilometres => '公里';

  @override
  String get moonApparentSize => '視直徑';

  @override
  String get moonRise => '月出';

  @override
  String get moonSet => '月沒';

  @override
  String get moonNextNewMoon => '下次新月';

  @override
  String get moonAlwaysUp => '整日在地平線上';

  @override
  String get moonNoEvent => '當日無';

  @override
  String get sunTitle => '太陽';

  @override
  String get sunSectionDaylight => '日照';

  @override
  String get sunSectionTwilight => '曙暮光';

  @override
  String get sunSectionLight => '光線';

  @override
  String get sunSectionSundial => '日晷';

  @override
  String get sunSectionTerms => '節氣';

  @override
  String get sunRise => '日出';

  @override
  String get sunSet => '日沒';

  @override
  String get sunNoon => '正午';

  @override
  String get sunDayLength => '白晝長度';

  @override
  String get sunTwilightCivil => '民用';

  @override
  String get sunTwilightNautical => '航海';

  @override
  String get sunTwilightAstronomical => '天文';

  @override
  String get sunGoldenHourMorning => '晨間黃金時刻';

  @override
  String get sunGoldenHourEvening => '昏間黃金時刻';

  @override
  String get sunBlueHour => '藍調時刻';

  @override
  String get sunEquationOfTime => '均時差';

  @override
  String get sunMinutes => '分';

  @override
  String get solarTermNext => '下一個節氣';

  @override
  String get planetsTitle => '行星';

  @override
  String get planetsSectionTonight => '此刻';

  @override
  String get planetUp => '地平線上';

  @override
  String get planetDown => '地平線下';

  @override
  String get planetInGlare => '太近太陽';

  @override
  String get planetMagnitude => '亮度';

  @override
  String get planetElongation => '距日距角';

  @override
  String get planetSky => '時段';

  @override
  String get planetEvening => '昏星';

  @override
  String get planetMorning => '晨星';

  @override
  String get planetDistance => '距離';

  @override
  String get planetAu => '天文單位';

  @override
  String get planetAltitude => '仰角';

  @override
  String get planetMercury => '水星';

  @override
  String get planetVenus => '金星';

  @override
  String get planetMars => '火星';

  @override
  String get planetJupiter => '木星';

  @override
  String get planetSaturn => '土星';

  @override
  String get planetUranus => '天王星';

  @override
  String get planetNeptune => '海王星';

  @override
  String get solarTermVernalEquinox => '春分';

  @override
  String get solarTermPureBrightness => '清明';

  @override
  String get solarTermGrainRain => '穀雨';

  @override
  String get solarTermStartOfSummer => '立夏';

  @override
  String get solarTermGrainFull => '小滿';

  @override
  String get solarTermGrainInEar => '芒種';

  @override
  String get solarTermSummerSolstice => '夏至';

  @override
  String get solarTermMinorHeat => '小暑';

  @override
  String get solarTermMajorHeat => '大暑';

  @override
  String get solarTermStartOfAutumn => '立秋';

  @override
  String get solarTermEndOfHeat => '處暑';

  @override
  String get solarTermWhiteDew => '白露';

  @override
  String get solarTermAutumnalEquinox => '秋分';

  @override
  String get solarTermColdDew => '寒露';

  @override
  String get solarTermFrostDescent => '霜降';

  @override
  String get solarTermStartOfWinter => '立冬';

  @override
  String get solarTermMinorSnow => '小雪';

  @override
  String get solarTermMajorSnow => '大雪';

  @override
  String get solarTermWinterSolstice => '冬至';

  @override
  String get solarTermMinorCold => '小寒';

  @override
  String get solarTermMajorCold => '大寒';

  @override
  String get solarTermStartOfSpring => '立春';

  @override
  String get solarTermRainWater => '雨水';

  @override
  String get solarTermAwakeningOfInsects => '驚蟄';

  @override
  String get tonightTitle => '今夜';

  @override
  String get tonightSectionDark => '觀測窗口';

  @override
  String get tonightAstronomicalNight => '天文夜';

  @override
  String get tonightNeverDark => '整夜不全暗';

  @override
  String get tonightDarkWindow => '暗窗';

  @override
  String get tonightMoonAllNight => '月亮整夜在天上';

  @override
  String get tonightDarkTotal => '總暗時';

  @override
  String get tonightMoonlight => '月光';

  @override
  String get tonightSectionShowers => '流星雨';

  @override
  String get tonightRadiantDown => '輻射點不升起';

  @override
  String get tonightPerHour => '顆/時';

  @override
  String get tonightSectionSatellites => '衛星過境';

  @override
  String get tonightSectionTargets => '此刻可觀測目標';

  @override
  String get showerQuadrantids => '象限儀座';

  @override
  String get showerLyrids => '天琴座';

  @override
  String get showerEtaAquariids => '寶瓶座η';

  @override
  String get showerDeltaAquariids => '寶瓶座δ';

  @override
  String get showerPerseids => '英仙座';

  @override
  String get showerOrionids => '獵戶座';

  @override
  String get showerSouthernTaurids => '金牛座南';

  @override
  String get showerLeonids => '獅子座';

  @override
  String get showerGeminids => '雙子座';

  @override
  String get showerUrsids => '小熊座';

  @override
  String get deepSkyOpenCluster => '疏散星團';

  @override
  String get deepSkyGlobularCluster => '球狀星團';

  @override
  String get deepSkySpiralGalaxy => '螺旋星系';

  @override
  String get deepSkyEllipticalGalaxy => '橢圓星系';

  @override
  String get deepSkyIrregularGalaxy => '不規則星系';

  @override
  String get deepSkyPlanetaryNebula => '行星狀星雲';

  @override
  String get deepSkySupernovaRemnant => '超新星遺跡';

  @override
  String get deepSkyEmissionNebula => '發射星雲';

  @override
  String get deepSkyReflectionNebula => '反射星雲';

  @override
  String get deepSkyAsterism => '星群';

  @override
  String get almanacTitle => '曆法';

  @override
  String get almanacSectionToday => '今日';

  @override
  String get almanacGregorian => '西曆';

  @override
  String get almanacLunar => '農曆';

  @override
  String get almanacYear => '歲次';

  @override
  String get almanacMonthLength => '月大小';

  @override
  String get almanacLongMonth => '三十日';

  @override
  String get almanacShortMonth => '二十九日';

  @override
  String get almanacLeapPrefix => '閏';

  @override
  String get almanacSectionLunarEclipses => '月食';

  @override
  String get almanacSectionSolarEclipses => '日食';

  @override
  String get almanacNoSolarEclipse => '範圍內無';

  @override
  String get eclipseTotal => '全食';

  @override
  String get eclipsePartial => '偏食';

  @override
  String get eclipseAnnular => '環食';

  @override
  String get eclipsePenumbral => '半影食';

  @override
  String get zodiacRat => '鼠';

  @override
  String get zodiacOx => '牛';

  @override
  String get zodiacTiger => '虎';

  @override
  String get zodiacRabbit => '兔';

  @override
  String get zodiacDragon => '龍';

  @override
  String get zodiacSnake => '蛇';

  @override
  String get zodiacHorse => '馬';

  @override
  String get zodiacGoat => '羊';

  @override
  String get zodiacMonkey => '猴';

  @override
  String get zodiacRooster => '雞';

  @override
  String get zodiacDog => '狗';

  @override
  String get zodiacPig => '豬';

  @override
  String get tideTitle => '潮汐';

  @override
  String get tideDisclaimer => '僅為天文引潮力，非港口潮汐表。水位請參考氣象署公布之潮汐預報。';

  @override
  String get tideSectionNow => '此刻';

  @override
  String get tidePhase => '週期';

  @override
  String get tideSpring => '大潮';

  @override
  String get tideNeap => '小潮';

  @override
  String get tideMiddling => '中潮';

  @override
  String get tideLunarDistanceFactor => '月球引力';

  @override
  String get tideEquilibrium => '平衡潮高';

  @override
  String get tideMetres => '公尺';

  @override
  String get tidePerigeanSpring => '下次近地點大潮';

  @override
  String get tideSectionTurningPoints => '轉折點';

  @override
  String get tideHigh => '高';

  @override
  String get tideLow => '低';

  @override
  String get skyChartTitle => '星圖';

  @override
  String get skyChartNorth => '北';

  @override
  String get skyChartEast => '東';

  @override
  String get skyChartSouth => '南';

  @override
  String get skyChartWest => '西';

  @override
  String tonightElementAge(int days) {
    return '軌道資料 $days 天前';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leap$month 月 $day 日';
  }

  @override
  String get tonightNoShowers => '目前無流星雨';

  @override
  String get tonightNoPasses => '48 小時內無可見過境';

  @override
  String get tonightSatellitesUnavailable => '無法讀取軌道資料';

  @override
  String get tonightNoTargets => '無足夠高度的目標';

  @override
  String get skyChartUnavailable => '無法讀取星表';

  @override
  String get permissionSettingsTitle => '請到系統設定開啟';

  @override
  String get permissionSettingsHint => '返回 App 後會自動重新檢查。';

  @override
  String get permissionOpenSettings => '前往設定';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」已被拒絕，系統不會再詢問。請到設定中開啟。';
  }

  @override
  String get permissionGuideNotification => '請到系統設定中開啟通知權限。';

  @override
  String get permissionGuideForegroundLocation => '請到系統設定中開啟精確位置權限。';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '請在「$option」中改為「允許所有時間」。';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      '請到系統設定中允許背景執行,避免收到通知時被系統暫停。';

  @override
  String get permissionGuideUnusedPause => '若應用程式被標記為「未使用」,請在系統設定中改為「允許」。';

  @override
  String get permissionGuideUnusedFreeSpace => '若應用程式因暫存空間不足被暫停,請清除暫存後重新開啟。';

  @override
  String get permissionGuideUnusedRevoke => '若應用程式權限被撤銷,請在系統設定中重新授予。';

  @override
  String get permissionGuideUnusedPlayProtect =>
      '若被 Play 保護機制暫停,請到 Google Play 中檢查應用程式狀態。';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '請到「$vendor」的省電設定中,將本應用程式設為「不限制」。';
  }

  @override
  String get permissionLiveActivities => '即時動態';

  @override
  String get permissionLiveActivitiesDesc =>
      '強震即時警報發布期間，在鎖定畫面與動態島持續顯示最新資訊。關閉時仍會照常收到通知。';

  @override
  String get permissionGuideLiveActivities =>
      'iOS 無法直接開到這個開關。接下來會開啟「設定」中的 DPIP 頁面，請在其中開啟「即時動態」。';

  @override
  String get permissionTurnOff => '關閉';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '強震即時警報發布期間，在狀態列與通知欄持續顯示倒數與最新資訊。關閉時仍會照常收到通知。';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS 無法直接開到這個開關。接下來會開啟「設定」中的 DPIP 頁面，請在其中關閉「即時動態」。';

  @override
  String get permissionGuideLiveUpdate =>
      '請在接下來開啟的系統設定頁面中，允許 DPIP 顯示 Live Update。';

  @override
  String get permissionGuideLiveUpdateOff =>
      '請在接下來開啟的系統設定頁面中，關閉 DPIP 的 Live Update。';

  @override
  String get permissionSwitchOnTitle => '請到系統設定開啟';

  @override
  String get permissionSwitchOffTitle => '請到系統設定關閉';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」只能在系統設定中開啟。';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」只能在系統設定中關閉，關閉後仍會照常收到通知。';
  }

  @override
  String get notifyLivePresentationOn => '已開啟，點一下前往系統設定關閉';

  @override
  String get notifyLivePresentationOff => '已關閉，點一下前往系統設定開啟';

  @override
  String get permissionStillRequired => '仍然需要此權限,請到設定中開啟。';

  @override
  String get permissionVerifyManually => '請手動確認此權限已在系統設定中開啟。';

  @override
  String get permissionBackgroundLocationOption => '「允許所有時間」';

  @override
  String get displayTextSize => '文字大小';

  @override
  String get displayTextSizeDesc => '只影響 App 介面，地圖上的文字大小不變。';

  @override
  String get displayTextWeight => '文字粗細';

  @override
  String get displayTextWeightDesc => '較粗的文字通常更容易閱讀。';

  @override
  String get displayContrast => '對比度';

  @override
  String get displayContrastDesc => '對比越高，文字與背景的差異越明顯。';

  @override
  String get displayColorVision => '色覺調整';

  @override
  String get displayColorVisionDesc => '整個 App 的顏色都會重新調整，地圖也一併改變。';

  @override
  String get displayColorVisionNone => '標準色彩';

  @override
  String get displayColorVisionProtan => '紅色弱';

  @override
  String get displayColorVisionDeutan => '綠色弱';

  @override
  String get displayColorVisionTritan => '藍黃色弱';

  @override
  String get displayPreviewSample => '地震報告範例';

  @override
  String get displayScaleSmall => '小';

  @override
  String get displayScaleDefault => '標準';

  @override
  String get displayScaleLarge => '大';

  @override
  String get displayScaleHuge => '特大';

  @override
  String get displayWeightNormal => '標準';

  @override
  String get displayWeightMedium => '中等';

  @override
  String get displayWeightBold => '粗體';

  @override
  String get displayContrastStandard => '標準';

  @override
  String get displayContrastMedium => '中等';

  @override
  String get displayContrastHigh => '高';

  @override
  String get meshtasticDirect => '直連';

  @override
  String meshtasticHopsAway(int n) {
    return '$n 跳';
  }

  @override
  String get meshtasticStatRelayShare => '為他人轉發';

  @override
  String get meshtasticStatRelayShareHint => '佔本機發送量的比例';

  @override
  String get meshtasticStatRelayValue => '轉發成功率';

  @override
  String get meshtasticStatRelaySolePath => '經常是唯一路徑 — 網路依賴此節點';

  @override
  String get meshtasticStatRelayRedundant => '其他節點也覆蓋同樣路徑';

  @override
  String get meshtasticStatRedundancy => '重複接收';

  @override
  String get meshtasticStatThinEdge => '備援路徑少 — 一個中繼失效就可能斷線';

  @override
  String get meshtasticStatWellCovered => '有多條路徑可達';

  @override
  String get meshtasticStatErrorRate => '接收錯誤率';

  @override
  String get meshtasticStatErrorRateHint => '空中時間不變卻升高 = 干擾';

  @override
  String get meshtasticTraceRoute => '追蹤路由';

  @override
  String get meshtasticTracing => '追蹤中…';

  @override
  String get meshtasticTraceUnreadable => '無法解讀的回覆';

  @override
  String get meshtasticTraceOffline => '未連線至電台';

  @override
  String get meshtasticTraceCooldown => '電台限制每 30 秒一次';

  @override
  String get meshtasticTraceNoReply => '沒有回應 — 超出範圍或金鑰不同';

  @override
  String get meshtasticTraceDirect => '直達 — 中間無中繼';

  @override
  String meshtasticTraceHops(int n) {
    return '$n 跳';
  }

  @override
  String get moreDumpDiagnostics => '傾印除錯資訊及日誌';

  @override
  String get moreDumpDiagnosticsHint => '上傳後複製連結';

  @override
  String get dumpIncludeSensitive => '包含精確位置';

  @override
  String get dumpIncludeSensitiveHint => '包含日誌與背景定位中的座標；未勾選時會以 null 取代';

  @override
  String get dumpUpload => '上傳';

  @override
  String get dumpUploaded => '已上傳';

  @override
  String get dumpLinkCopied => '連結已複製到剪貼簿';

  @override
  String get dumpCopyAgain => '再複製一次';

  @override
  String get dumpUploadFailed => '上傳失敗，請稍後再試';

  @override
  String get rainScaleSection => '色階間距';

  @override
  String get rainScaleFine => '小間距';

  @override
  String get rainScaleCoarse => '大間距';

  @override
  String get notifyTestTitle => '測試通知';

  @override
  String get notifyTestIntro => '點一下就會實際發送該則警報。重大警報會以最大音量播放，並穿透靜音與勿擾模式。';

  @override
  String get notifyTestCriticalDenied => '這台裝置未允許「重要警告」，重大警報在靜音時同樣不會發出聲音。';

  @override
  String get notifyTestPermissionOff => '通知已關閉，測試不會有任何反應。';

  @override
  String get notifyTestBehaviourOverrides => '會穿透靜音與勿擾模式';

  @override
  String get notifyTestBehaviourAlerts => '有聲音並跳出橫幅，但手機靜音時不會響';

  @override
  String get notifyTestBehaviourSounds => '有聲音、不跳出橫幅，手機靜音時不會響';

  @override
  String get notifyTestBehaviourSilent => '無聲，只出現在通知中心';

  @override
  String get notifyTestFailed => '無法發送測試通知。';

  @override
  String get notifyTestLiveActivityIos => '即時動態';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      '點一下播放約 30 秒的測試地震，等卡片出現後再到鎖定畫面或動態島查看；震央會標示「（測試）」。';

  @override
  String get notifyTestLiveActivityBackground =>
      'App 在背景時無法開始新的即時動態，請在 App 內等卡片都出現後再離開。';

  @override
  String get notifyTestLiveUpdateHint =>
      '點一下播放約 30 秒的測試地震，到狀態列或通知欄查看；震央會標示「（測試）」。';

  @override
  String get notifyTestScenarioCwaReports => '氣象署地震速報';

  @override
  String get notifyTestScenarioCwaUpgrade => '氣象署升級為緊急地震速報';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM 精度提升';

  @override
  String get notifyTestScenarioTremLocalOverride => 'TREM 所在地以即時資料估算';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM 無震源參數推定';

  @override
  String get notifyTestScenarioTremFinal => 'TREM 強震到最終報';

  @override
  String get notifyTestScenarioTremCancel => 'TREM 取消報';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM 同時兩個地震';

  @override
  String get moreBugReports => '已回報的錯誤';

  @override
  String get bugTrackerEmpty => '還沒有已回報的錯誤';

  @override
  String get bugTrackerReplies => '回覆';

  @override
  String get bugTrackerGoToDiscord => '找不到你的問題？快前往 Discord 回報！';

  @override
  String get bugTrackerNoMatch => '沒有符合所選標籤的錯誤回報';

  @override
  String get bugTrackerDeveloper => '開發人員';

  @override
  String get bugTrackerCannotDisplay => '無法顯示此內容，請在 Discord 上查看';

  @override
  String get bugTrackerJoinDiscussion => '至 Discord 參與討論';

  @override
  String get bugTrackerSortLast => '最後討論';

  @override
  String get bugTrackerSortMostDiscussed => '最多討論';

  @override
  String get bugTrackerStaff => '工作人員';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return '所在地預估震度，$intensity。';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return '預估最大震度，$intensity。';
  }

  @override
  String get eewSpokenAnnouncementTitle => '朗讀預估震度';

  @override
  String get eewSpokenAnnouncementDescription => '開啟強震監視器時，先以語音朗讀預估震度，再播放警示音。';

  @override
  String get mapOverlaySectionData => '資料圖層';

  @override
  String get radarLightningOverlay => '顯示閃電';

  @override
  String get radarLightningOverlayHint => '顯示與畫面回波同時間的落雷';

  @override
  String get radarLightningOverlaySubtitle => '在目前的雷達回波上疊加同一時間的閃電落雷。';

  @override
  String get radarWindOverlay => '顯示風向';

  @override
  String get radarWindOverlayHint => '顯示與畫面回波同時間的測站風向';

  @override
  String get radarWindOverlaySubtitle => '在目前的雷達回波上疊加同一時間的測站風向與風速。';

  @override
  String get moreSectionAccessibility => '無障礙';

  @override
  String get eewSpokenAnnouncementOn => '開啟';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '先以語音朗讀預估震度，再播放警示音——警示音會因此延後一句話的長度。';

  @override
  String get eewSpokenAnnouncementOff => '關閉';

  @override
  String get mapLayerTsunami => '海嘯警報';

  @override
  String get tsunamiCurrent => '目前';

  @override
  String get tsunamiHistory => '歷史';

  @override
  String get tsunamiLegendEpicenter => '地震震央';

  @override
  String get tsunamiEarthquake => '地震資訊';

  @override
  String get tsunamiPredictions => '預估海嘯到達時間及波高';

  @override
  String get tsunamiObservations => '各地觀測到的海嘯';

  @override
  String get tsunamiBandOver3m => '超過 3 公尺';

  @override
  String get tsunamiBand1To3m => '1～3 公尺';

  @override
  String get tsunamiBand30cmTo1m => '0.3～1 公尺';

  @override
  String get tsunamiBandUnder30cm => '小於 0.3 公尺';

  @override
  String get tsunamiEmpty => '目前沒有海嘯警報';

  @override
  String get tsunamiEvent => '事件';

  @override
  String get tsunamiHistoryEmpty => '沒有歷史海嘯事件';

  @override
  String get tsunamiNoCurrent => '最近 7 天沒有海嘯警報事件';

  @override
  String tsunamiReportNumber(int n) {
    return '第 $n 報';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm 公分';
  }

  @override
  String get mapLayerLocationTrack => '軌跡';

  @override
  String get mapLayerLocationTrackSubtitle => '這支手機去過的地方，只存在本機';

  @override
  String get locationTrackRangeToday => '今天';

  @override
  String get locationTrackRangeDay => '單日';

  @override
  String get locationTrackRangeWeek => '7 天';

  @override
  String get locationTrackRangeMonth => '30 天';

  @override
  String get locationTrackRangeAll => '全部';

  @override
  String locationTrackRangePoints(String count) {
    return '$count 個點';
  }

  @override
  String get locationTrackRangeEmpty => '這段期間沒有紀錄';

  @override
  String get locationTrackLocalOnly =>
      '只存在這支手機上，不會上傳。解除安裝 App 或清除 App 資料後就會消失。';

  @override
  String get locationTrackEmpty => '還沒有軌跡';

  @override
  String get locationTrackEmptyBody => '允許背景位置後，這支手機會自動記錄移動軌跡。';

  @override
  String get locationTrackStorage => '儲存空間';

  @override
  String locationTrackStored(String count, String size) {
    return '已儲存 $count 個點 · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return '最早一點：$date';
  }

  @override
  String locationTrackLatest(String time) {
    return '最新一點：$time';
  }

  @override
  String get locationTrackCapacity =>
      '最多保留 50 MB，約可存 300 萬個點以上；以一般每天 100–300 個點估算，大約是數十年的紀錄。存滿後會先刪除最舊的點。';

  @override
  String locationTrackGapNote(int hours) {
    return '相隔超過 $hours 小時的點不會連線。';
  }

  @override
  String get locationTrackClear => '清除軌跡';

  @override
  String get locationTrackClearConfirm => '這支手機上記錄的所有軌跡都會刪除，而且無法復原。';

  @override
  String get locationTrackCleared => '已清除軌跡';

  @override
  String get locationTrackLegendNewer => '較新';

  @override
  String get locationTrackLegendOlder => '較舊';

  @override
  String get locationTrackLegendLatest => '最新位置';

  @override
  String get locationTrackLegendStay => '停留地點';

  @override
  String get locationTrackTimelineSection => '時間軸';

  @override
  String get locationTrackMetricDistance => '移動距離';

  @override
  String get locationTrackMetricPlaces => '停留地點';

  @override
  String get locationTrackMetricMoving => '移動時間';

  @override
  String get locationTrackStayLabel => '停留地點';

  @override
  String locationTrackStayDuration(String duration) {
    return '停留 $duration';
  }

  @override
  String get locationTrackTripWalking => '步行';

  @override
  String get locationTrackTripCycling => '騎乘';

  @override
  String get locationTrackTripDriving => '移動';

  @override
  String get locationTrackPrevDay => '前一天';

  @override
  String get locationTrackNextDay => '後一天';

  @override
  String get locationTrackPickDate => '選擇日期';

  @override
  String get locationTrackRecenter => '顯示全部軌跡';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours 小時';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get locationTrackDurationUnderMinute => '不到 1 分鐘';

  @override
  String get locationTrackDayEmptyAction => '查看最近 7 天';

  @override
  String get locationTrackMoreActions => '更多選項';

  @override
  String get locationTrackExportCsvGz => '匯出軌跡 (.csv.gz)';

  @override
  String get locationTrackImportMerge => '匯入並合併軌跡';

  @override
  String get locationTrackExportFailed => '匯出軌跡失敗';

  @override
  String locationTrackImportMerged(String added, String total) {
    return '已合併 $added 個新點（共 $total 個點）';
  }

  @override
  String get locationTrackImportEmpty => '檔案中沒有有效的軌跡資料';

  @override
  String get locationTrackImportFailed => '匯入軌跡失敗';

  @override
  String get eewCancelled => '已取消';

  @override
  String get eewCancelledNotice => '發布單位已取消此速報';

  @override
  String get eewFeedDown => '地震速報連線中斷，重新連線中…';

  @override
  String get notifyPresetSection => '快速設定';

  @override
  String get notifyPresetRecommended => '建議';

  @override
  String get notifyPresetRecommendedDescription =>
      '所在地的地震、天氣與防災警訊，以及海嘯消息與公告；略過與震度速報重複的地震報告';

  @override
  String get notifyPresetAll => '全部';

  @override
  String get notifyPresetAllDescription => '每個頻道都接收全部，包含全台各地的地震';

  @override
  String get notifyPresetEmergencyOnly => '僅緊急';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '只在攸關安全時通知：所在地震度 4 以上的地震速報、所在地的天氣與防災警訊，以及海嘯警報';

  @override
  String get notifyPresetCustom => '自訂';

  @override
  String get notifyPresetCustomDescription => '在下方逐項調整各頻道';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '套用「$preset」？';
  }

  @override
  String get notifyPresetConfirmBody => '下方每個頻道都會改成這個組合，取代你逐項調整的設定。';

  @override
  String get notifyPresetApply => '套用';

  @override
  String get notifyPresetApplying => '正在套用…';

  @override
  String get onboardingNotifyTitle => '通知偏好';

  @override
  String get onboardingNotifyBody => '先選一個起點，之後隨時可以在「通知設定」中逐項調整。每個選項都會保留地震速報。';

  @override
  String get onboardingNotifySkip => '略過，之後再設定';

  @override
  String get seismometerTitle => '地震儀';

  @override
  String get seismometerIntensity => '計測震度';

  @override
  String seismometerCalibrating(int seconds) {
    return '校正中，請保持手機靜止（$seconds 秒）';
  }

  @override
  String seismometerBuffering(int percent) {
    return '累積資料中 $percent%';
  }

  @override
  String get seismometerMeasuring => '量測中';

  @override
  String get seismometerUnavailable => '這台裝置沒有可用的加速度計';

  @override
  String get seismometerSessionMax => '最大震度';

  @override
  String get seismometerAcceleration => '加速度';

  @override
  String get seismometerPeakAcceleration => '最大加速度';

  @override
  String get seismometerSampleRate => '取樣率';

  @override
  String get seismometerReset => '重設';

  @override
  String get seismometerDisclaimer =>
      '請將手機平放在穩固的平面上。手機感測器精度有限，量測結果僅供參考，不代表中央氣象署發布的震度。';

  @override
  String get seismometerAlgorithm => '依 ES-Net 的 JMA 計測震度演算法計算';

  @override
  String get waveformLayerSubtitle => '測站最近 5 分鐘的即時波形與頻譜';

  @override
  String get waveformBand => '垂直向速度，1–10 Hz 濾波';

  @override
  String waveformBehind(int seconds) {
    return '延遲 $seconds 秒';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': '與那國島',
      'ISG': '石垣島',
      'JMJ2': '宮古島',
      'JOW': '沖繩',
      'HKPS': '香港',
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
  String get waveformMore => '用 QuakeNeko 查看更多';

  @override
  String get waveformTrace => '波形';

  @override
  String get waveformSpectrogram => '頻譜圖';

  @override
  String get waveformQuiet => '弱';

  @override
  String get waveformStrong => '強';

  @override
  String get waveformUsual => '平時';

  @override
  String get waveformDotEmpty => '無資料';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$station$plot，最近 5 分鐘';
  }

  @override
  String waveformNewest(String time) {
    return '最新資料 $time';
  }

  @override
  String get waveformNoData => '這個測站目前沒有傳送資料';

  @override
  String get waveformNoStations => '目前沒有測站在傳送資料';

  @override
  String get waveformDisclaimer => '這是儀器資料，僅供參考，不是官方的地震報告或警報。';

  @override
  String get trendRainPastHour => '過去 1 小時雨量';

  @override
  String get trendRainHourLastReading => '截至該小時最後一筆的 1 小時雨量';

  @override
  String get experimentalCategorySound => '音效';

  @override
  String get experimentalCategoryGraphics => '圖形';

  @override
  String get experimentalCategoryTools => '工具';

  @override
  String get experimentalSeismometer => '地震儀';

  @override
  String get experimentalSeismometerSubtitle => '在資料分頁顯示地震儀';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa 離線通訊（開發中）';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic 還在開發中';

  @override
  String get experimentalMeshtasticWarningBody =>
      '這是尚未完善的功能，可能出現問題或無法使用。開啟後會在「更多」出現 Mesh 入口，地圖也會多一個 Mesh 圖層。';

  @override
  String get experimentalMeshtasticWarningConfirm => '仍要開啟';

  @override
  String get aiChatTitle => 'AI 助理';

  @override
  String get aiChatNew => '新對話';

  @override
  String get aiChatAbout => '說明';

  @override
  String get aiChatInputHint => '問問地震、天氣或颱風…';

  @override
  String get aiChatSend => '傳送';

  @override
  String get aiChatStop => '停止';

  @override
  String get aiChatDisclaimer => 'AI 可能出錯，緊急時請以官方警報為準。';

  @override
  String get aiChatEmptyTitle => '想知道什麼？';

  @override
  String get aiChatSuggestionQuakes => '最近有地震嗎？';

  @override
  String get aiChatSuggestionRain => '我這裡今天會下雨嗎？';

  @override
  String get aiChatSuggestionTyphoon => '現在有颱風嗎？';

  @override
  String get aiChatSuggestionAlerts => '目前有哪些災害警報？';

  @override
  String get aiChatThinking => '思考中…';

  @override
  String get aiChatWaiting => '等待回應…';

  @override
  String get aiChatStopped => '已停止';

  @override
  String get aiChatOpenSettings => '開啟設定';

  @override
  String get aiChatCopied => '已複製';

  @override
  String get aiChatSetupTitle => '還沒設定 AI 服務';

  @override
  String get aiChatSetupBody => '填入你自己的 AI 服務網址、金鑰和模型就可以開始。';

  @override
  String get aiChatSetupAction => '前往設定';

  @override
  String get aiIntroTitle => 'AI 助理';

  @override
  String get aiIntroBody => '問問最近的地震、明天的天氣或颱風動態。AI 會先即時查詢 DPIP 的資料，再用你的語言回答。';

  @override
  String get aiIntroOwnKeyTitle => '使用你自己的 AI 服務';

  @override
  String get aiIntroOwnKeyBody =>
      '填入任何相容 OpenAI 格式、支援工具呼叫的 AI 服務網址和金鑰，例如 OpenAI、Google Gemini、Anthropic、OpenRouter。用量和費用由你的 AI 服務計算。';

  @override
  String get aiIntroLocalTitle => '金鑰只存在這支手機，對話不會儲存';

  @override
  String get aiIntroLocalBody =>
      'API 金鑰存在系統的金鑰庫（iOS 鑰匙圈、Android Keystore），不會上傳到 ExpTech，也不會隨備份還原到其他手機。對話不會被儲存，關掉 App 就會消失。';

  @override
  String get aiIntroDataTitle => '資料怎麼傳送';

  @override
  String get aiIntroDataBody =>
      '你的問題會從手機直接送到你設定的 AI 服務，不經過 ExpTech。AI 需要資料時，App 會向 DPIP 的公開資料伺服器查詢，只送出查詢條件（例如地區代碼或日期），不含金鑰和對話。為了知道「我這裡」是哪裡，你在 App 裡的所在地和收藏的鄉鎮（只有名稱和代碼）會一起告訴 AI。';

  @override
  String get aiIntroCautionTitle => 'AI 可能出錯';

  @override
  String get aiIntroCautionBody =>
      'AI 的回答僅供參考。可能有危險時，請先保護自己，並以中央氣象署和政府的官方警報與指示為準。';

  @override
  String get aiIntroMcpTitle => '自己動手做';

  @override
  String get aiIntroMcpBody =>
      'DPIP 的資料也開放成 MCP 伺服器，唯讀、不需要金鑰。可以接到 Claude、ChatGPT 或其他支援 MCP 的工具，做出你自己的應用。';

  @override
  String get aiIntroStart => '開始設定';

  @override
  String get aiMcpTitle => 'DPIP MCP 伺服器';

  @override
  String get aiMcpBody => '支援 Streamable HTTP 的 MCP 用戶端都可以直接使用這個網址。';

  @override
  String get aiMcpCopyUrl => '複製網址';

  @override
  String get aiMcpCopyConfig => '複製設定範例';

  @override
  String get aiMcpCopied => '已複製';

  @override
  String get aiSettingsTitle => 'AI 設定';

  @override
  String get aiSettingsService => 'AI 服務';

  @override
  String get aiSettingsServiceBody =>
      '任何相容 OpenAI 格式（/chat/completions）並支援工具呼叫的服務都可以。點選下方的服務會自動填入網址。';

  @override
  String get aiSettingsBaseUrl => 'API 網址';

  @override
  String get aiSettingsBaseUrlHelper => 'API 的根網址，通常以 /v1 結尾。';

  @override
  String get aiSettingsUrlEmpty => '請輸入網址';

  @override
  String get aiSettingsUrlInvalid => '這不是有效的網址';

  @override
  String get aiSettingsUrlInsecure =>
      '請使用 https://。只有連到這支手機本身（localhost）才可以用 http://。';

  @override
  String get aiSettingsApiKey => 'API 金鑰';

  @override
  String get aiSettingsApiKeyHelper => '只存在這支手機的系統金鑰庫。不需要金鑰的服務可以留空。';

  @override
  String get aiSettingsApiKeySaved => '已儲存金鑰。留空會保留原本的金鑰；更換服務網址後會刪除。';

  @override
  String get aiSettingsShowKey => '顯示金鑰';

  @override
  String get aiSettingsHideKey => '隱藏金鑰';

  @override
  String get aiSettingsRemoveKey => '刪除已儲存的金鑰';

  @override
  String get aiSettingsKeyRemoved => '已刪除金鑰';

  @override
  String get aiSettingsModel => '模型';

  @override
  String get aiSettingsModelHelper =>
      '需要支援工具呼叫（function calling）的模型。點右邊的按鈕可以取得服務的模型清單。';

  @override
  String get aiSettingsModelEmpty => '請輸入或選擇模型';

  @override
  String get aiSettingsFetchModels => '取得模型清單';

  @override
  String get aiSettingsFilterModels => '搜尋模型';

  @override
  String get aiSettingsNoModels => '這個服務沒有列出任何模型，請直接輸入名稱。';

  @override
  String get aiSettingsSave => '儲存';

  @override
  String get aiSettingsSaved => '已儲存';

  @override
  String get aiSettingsSaveFailed => '無法儲存設定，請再試一次。';

  @override
  String get aiSettingsPrivacy => '隱私';

  @override
  String get aiSettingsPrivacyBody =>
      '金鑰只存在這支手機的系統金鑰庫，不會上傳到 ExpTech。對話只在手機和你的 AI 服務之間傳送，不會被儲存。AI 查資料時，只有查詢條件會送到 DPIP 的資料伺服器。';

  @override
  String get aiSettingsForget => '清除所有 AI 設定';

  @override
  String get aiSettingsForgetTitle => '清除 AI 設定？';

  @override
  String get aiSettingsForgetBody => '會從這支手機刪除網址、模型和金鑰。';

  @override
  String get aiSettingsForgetConfirm => '清除';

  @override
  String get aiSettingsForgotten => '已清除 AI 設定';

  @override
  String get aiToolEarthquake => '地震資料';

  @override
  String get aiToolWeather => '天氣資料';

  @override
  String get aiToolTyphoon => '颱風資料';

  @override
  String get aiToolTsunami => '海嘯資料';

  @override
  String get aiToolNotices => '災害通知';

  @override
  String get aiToolPlaces => '地點';

  @override
  String get aiToolTimeline => '資料時間';

  @override
  String get aiToolOther => '資料';

  @override
  String aiToolRunning(String subject) {
    return '正在查詢$subject…';
  }

  @override
  String aiToolDone(String subject) {
    return '已查詢$subject';
  }

  @override
  String aiToolFailed(String subject) {
    return '$subject查詢失敗';
  }

  @override
  String get aiErrorUnauthorized => 'API 金鑰無效、過期，或沒有使用這個模型的權限。';

  @override
  String get aiErrorNotFound => '找不到 API 或模型，請檢查網址和模型名稱。';

  @override
  String get aiErrorRateLimited => '已達到 AI 服務的速率限制或額度上限，請稍後再試或檢查方案。';

  @override
  String get aiErrorRejected => 'AI 服務拒絕了這個請求，選擇的模型可能不支援工具呼叫。';

  @override
  String get aiErrorServer => 'AI 服務暫時出錯，請稍後再試。';

  @override
  String get aiErrorNetwork => '無法連上 AI 服務，請檢查網路。';

  @override
  String get aiErrorTimeout => 'AI 服務太久沒有回應。';

  @override
  String get aiErrorBadResponse => '無法辨識 AI 服務的回應，這個網址可能不是相容 OpenAI 格式的 API。';

  @override
  String get aiErrorToolsUnavailable => '暫時無法連上 DPIP 資料伺服器，請稍後再試。';

  @override
  String get aiErrorTooManySteps => 'AI 查了太多次資料還沒有結論，請把問題問得更具體。';

  @override
  String aiErrorServiceSaid(String detail) {
    return '服務的訊息：$detail';
  }

  @override
  String get locationModeTitle => '所在地與通知區域';

  @override
  String get locationModeAuto => '自動（GPS 定位）';

  @override
  String get locationModeAutoSubtitle => '依手機的位置決定所在地與通知區域，移動時自動更新。建議使用。';

  @override
  String get locationModeManual => '手動指定鄉鎮';

  @override
  String get locationModeManualSubtitle => '固定使用你選的鄉鎮，並停用 GPS。';

  @override
  String locationModeManualSummary(String place) {
    return '手動：$place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '目前為手動設定。所在地與所有通知都固定在$place，GPS 已停用；你不在這裡時，可能收不到所在地的緊急警報。';
  }

  @override
  String get locationModeSwitchToAuto => '切回自動（GPS）';

  @override
  String get locationModeChangeTown => '變更鄉鎮';

  @override
  String get locationModeWarningTitle => '除非必要，請勿手動設定';

  @override
  String get locationModeWarningGpsOff => 'GPS 會停用，所在地不再隨你移動';

  @override
  String get locationModeWarningFixedTown => '地震速報、海嘯、警特報等所有通知，都只依你選的鄉鎮發送';

  @override
  String get locationModeWarningMayMiss => '不在這個鄉鎮時，可能收不到所在地的緊急警報';

  @override
  String get locationModeWarningHint => '除非手機無法定位，否則請保持自動。';

  @override
  String get locationModeWarningAcknowledge => '我了解手動設定可能讓我收不到所在地的緊急警報';

  @override
  String get locationModeWarningContinue => '仍要手動設定';

  @override
  String get locationModeKeepAuto => '保持自動';

  @override
  String get locationModePickTownTitle => '選擇鄉鎮';

  @override
  String get locationModeSwitchedToAuto => '已切回自動，改用 GPS 定位';

  @override
  String get homeManualLocationHint => '所在地為手動設定，點此可切回自動';

  @override
  String locationModeWarningDismiss(int days) {
    return '關閉，$days 天後再提醒';
  }

  @override
  String get locationModeManualBadge => '所在地為手動設定';

  @override
  String get eventHazardEarthquake => '地震';

  @override
  String get eventHazardTsunami => '海嘯';

  @override
  String get eventHazardWind => '強風';

  @override
  String get eventHazardHeavyRain => '豪大雨';

  @override
  String get eventHazardFlood => '淹水';

  @override
  String get eventHazardRiverRise => '河川水位';

  @override
  String get eventHazardDamRelease => '水庫放流';

  @override
  String get eventHazardSwell => '大浪';

  @override
  String get eventHazardDebrisFlow => '土石流';

  @override
  String get eventHazardLandslideDam => '堰塞湖';

  @override
  String get eventHazardThunderstorm => '雷雨';

  @override
  String get eventHazardFog => '濃霧';

  @override
  String get eventHazardRoadClosure => '道路封閉';

  @override
  String get eventHazardAnnouncement => '公告';

  @override
  String get eventHazardClosure => '停班停課';

  @override
  String get eventHazardOther => '其他';

  @override
  String get eventStatusCancelled => '已撤銷';

  @override
  String get eventStatusOpenEnded => '結束時間未定';

  @override
  String get eventStatusActive => '進行中';

  @override
  String get eventStatusEnded => '已結束';

  @override
  String eventReportSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get eventReportKindIssue => '發布';

  @override
  String get eventReportKindUpdate => '更新';

  @override
  String get eventReportKindCorrect => '已更正';

  @override
  String get eventReportKindCancel => '撤銷';

  @override
  String get eventReportKindUnknown => '未知';

  @override
  String get eventDetailTitle => '事件詳情';

  @override
  String get eventDetailReports => '歷次報告';

  @override
  String eventDetailEnds(String time) {
    return '結束時間：$time';
  }

  @override
  String get eventDetailEndsUndetermined => '未定';

  @override
  String get eventDetailShowOriginal => '顯示原文';

  @override
  String get eventDetailShowTranslation => '顯示翻譯';

  @override
  String eventDetailShowAll(int count) {
    return '顯示全部（$count）';
  }

  @override
  String get eventDetailShowLess => '收合';

  @override
  String get eventDetailEewLatest => '最新推估';

  @override
  String get eventDetailIntensityByArea => '各地震度';

  @override
  String get eventDetailMissingStations => '未回傳的測站';

  @override
  String get eventDetailTsunamiByArea => '各地區預估';

  @override
  String get eventDetailTsunamiObserved => '實際觀測';

  @override
  String get eventDetailAffectedAreas => '影響地區';

  @override
  String get eventDetailStations => '測站';

  @override
  String get eventFactMagnitude => '規模';

  @override
  String get eventFactDepth => '深度';

  @override
  String get eventFactMaxIntensity => '最大震度';

  @override
  String get eventFactEpicenter => '震央';

  @override
  String get eventFactOriginTime => '發震時間';

  @override
  String get eventFactSerial => '報數';

  @override
  String get eventFactWaveHeight => '浪高';

  @override
  String get eventFactArrivalTime => '到達時間';

  @override
  String get eventFactRainfall => '時雨量';

  @override
  String get eventFactWindSpeed => '風速';

  @override
  String get eventFactGust => '陣風';

  @override
  String get eventFactVisibility => '能見度';

  @override
  String get eventFactWaterLevel => '水位';

  @override
  String get eventFactWarningLevel => '警戒水位';

  @override
  String get eventFactLightningStrikes => '雷擊次數';

  @override
  String get eventFactRoad => '道路';

  @override
  String get eventFactLocation => '地點';

  @override
  String get eventFactStation => '測站';

  @override
  String get eventUntranslatedTag => '尚未翻譯';

  @override
  String get eventUntranslatedNotice => '這則還沒有翻譯成你使用的語言，先顯示中文原文。';

  @override
  String get liveUpdateChannelName => '地震速報即時動態';

  @override
  String get liveUpdateChannelDescription => '在狀態列持續顯示最新一報與震波抵達倒數，不會發出聲音。';

  @override
  String get liveUpdateKindWarning => '緊急地震速報';

  @override
  String get liveUpdateKindForecast => '地震速報';

  @override
  String get liveUpdateKindCancelled => '取消報';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial(最終)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial(取消)';
  }

  @override
  String get liveUpdateSourceCwa => '氣象署';

  @override
  String get liveUpdatePrecisionUsable => '精度可用';

  @override
  String get liveUpdatePrecisionLow => '精度低';

  @override
  String get liveUpdatePrecisionAssumed => '假定震源';

  @override
  String get liveUpdateNoSourceParameters => '無震源參數推定';

  @override
  String get liveUpdateLocalRealtime => '所在地・即時';

  @override
  String get liveUpdateMaxEstimate => '最大預估';

  @override
  String get liveUpdateArrived => '抵達';

  @override
  String get liveUpdateCancelledChip => '取消';

  @override
  String get liveUpdateNotProvided => '未提供';

  @override
  String get liveUpdateNoteCancelled => '剛剛的緊急地震速報已被取消';

  @override
  String get liveUpdateNoteFinal => '請注意今後的資訊。';

  @override
  String get liveUpdateNoteSevere => '緊急地震速報的特別警報，請注意自身安全。';

  @override
  String get liveUpdateNoteFirstAlert => '緊急地震速報已發布，請警惕強烈震動。';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '因檢測到較大的加速度，故預估震度 $intensity。';
  }

  @override
  String get liveUpdateNoteDirect => '根據即時數據，直接估算的預估震度。';

  @override
  String get liveUpdateNoteLowPrecision => '僅使用了有限數量的觀測點，地震震央的精度可能較低。';

  @override
  String get liveUpdateDisclaimer => '最終結果應以氣象署發布之內容為準';

  @override
  String get liveUpdateIntensityLevelSuffix => '級';

  @override
  String get liveUpdateIntensityLowerSuffix => '弱';

  @override
  String get liveUpdateIntensityUpperSuffix => '強';

  @override
  String get liveUpdateArrivalLabel => '抵達';

  @override
  String get notifyVolumeSection => '音量';

  @override
  String get notifyVolumeExplain =>
      '鬧鐘音量在手機靜音或震動時通常仍會響；通知音量跟著手機的通知音量，靜音或震動時不會響。';

  @override
  String get notifyVolumeChoiceAlarm => '鬧鐘音量';

  @override
  String get notifyVolumeChoiceNotification => '通知音量';

  @override
  String get notifyVolumeChoiceByLevel => '依警報等級';

  @override
  String get notifyVolumeChoiceByLevelDetail => '重大警報用鬧鐘音量，其他用通知音量';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume（預設）';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => '露點';

  @override
  String get homeDetailRainChance => '降雨機率';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '最高 $pop% · 平均濕度 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '降雨高峰 $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return '最強風 $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return '體感 $min°–$max°';
  }

  @override
  String get homeDetailElevation => '海拔';

  @override
  String homeDetailBeaufort(String level) {
    return '$level 級';
  }

  @override
  String get moreSectionAccount => '帳號';

  @override
  String get accountTitle => 'ExpTech 帳號';

  @override
  String get accountSignedOut => '未登入';

  @override
  String get accountOptional => '登入是選用的。地震速報、天氣和通知不需要帳號也能使用。';

  @override
  String get accountSignIn => '登入或註冊';

  @override
  String get accountSigningIn => '登入中…';

  @override
  String get accountSignInHint => '會開啟瀏覽器。輸入信箱和收到的驗證碼即可，不需要密碼。第一次登入會建立帳號。';

  @override
  String accountUserId(String id) {
    return '使用者 ID $id';
  }

  @override
  String get accountManage => '管理帳號';

  @override
  String get accountDelete => '刪除帳號';

  @override
  String get accountDeleteHint => '會開啟網頁，在那裡完成刪除。';

  @override
  String get accountSignOut => '登出';

  @override
  String get accountSignOutTitle => '要登出 ExpTech 帳號嗎？';

  @override
  String get accountSignOutBody => '會從這支手機移除登入資訊，並撤銷這支手機的存取權。';

  @override
  String get accountSignOutNotRevoked =>
      '已從這支手機登出，但連不上伺服器，無法撤銷存取權。你可以到帳號管理頁刪除名為「DPIP」的 Token。';

  @override
  String get accountErrorNetwork => '連不上登入伺服器，請檢查網路後再試一次。';

  @override
  String get accountErrorServer => '登入伺服器發生問題，請稍後再試。';

  @override
  String get accountErrorRejected => '登入沒有完成，請再試一次。';

  @override
  String get accountErrorTooManyTokens =>
      '這個帳號的 API Token 數量已達上限。請到帳號管理頁刪除不用的 Token，再登入一次。';

  @override
  String get accountErrorNoBrowser => '無法開啟瀏覽器。';

  @override
  String get accountErrorStorage => '這支手機無法安全儲存登入資訊，所以沒有登入。';

  @override
  String get accountErrorExpired => '登入已失效，請重新登入。';

  @override
  String get mapEventNoArea => '這則事件沒有可標示的範圍';

  @override
  String get mapEventAreaFailed => '無法載入事件範圍';

  @override
  String yearReviewTitle(int year) {
    return '你的 $year 年度回顧';
  }

  @override
  String get yearReviewBannerSubtitle => '看看這一年你在 DPIP 留下的足跡';

  @override
  String get yearReviewClose => '關閉';

  @override
  String yearReviewIntroHeadline(int year) {
    return '你的 $year 年度回顧';
  }

  @override
  String get yearReviewIntroBody => '這一年，DPIP 陪你掌握每一次地震與天氣變化。';

  @override
  String get yearReviewTapHint => '輕觸畫面繼續';

  @override
  String get yearReviewPrivacyNote => '本地資料不會上傳到伺服器。';

  @override
  String get yearReviewUsageTitle => '使用回顧';

  @override
  String get yearReviewUsageEmpty => '還沒有使用紀錄，明年見。';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return '從 $date 開始記錄，明年見。';
  }

  @override
  String get yearReviewUsageOpens => '開啟次數';

  @override
  String get yearReviewUsageActiveDays => '使用天數';

  @override
  String get yearReviewUsageMinutes => '使用時間';

  @override
  String get yearReviewUsageBusiestHour => '最常開啟的時段';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => '最常瀏覽';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分鐘',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => '走過的地方';

  @override
  String get yearReviewTrackEmpty => '開啟背景定位後才會記錄足跡';

  @override
  String get yearReviewTrackKmLabel => '移動距離（公里）';

  @override
  String yearReviewTrackLoop(String laps) {
    return '相當於環島 $laps 圈';
  }

  @override
  String get yearReviewTrackPlaces => '造訪地點';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => '定位點';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => '最常出門的月份';

  @override
  String yearReviewTrackMonth(int month) {
    return '$month 月';
  }

  @override
  String get yearReviewTrackNorth => '最北';

  @override
  String get yearReviewTrackSouth => '最南';

  @override
  String get yearReviewTrackEast => '最東';

  @override
  String get yearReviewTrackWest => '最西';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => '有感地震';

  @override
  String get yearReviewQuakesEmpty => '設定所在地後即可查看';

  @override
  String get yearReviewQuakesFelt => '震度 1 以上的次數';

  @override
  String get yearReviewQuakesNone => '這一年沒有感地震紀錄';

  @override
  String get yearReviewQuakesMaxIntensity => '最大震度';

  @override
  String get yearReviewQuakesStrongest => '最強的一次';

  @override
  String get yearReviewQuakesMagnitudeLabel => '規模';

  @override
  String yearReviewQuakesCity(String city) {
    return '以 $city 計算';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return '你的 $year 與 DPIP';
  }

  @override
  String get yearReviewSummaryOpens => '開啟次數';

  @override
  String get yearReviewSummaryDistance => '移動距離';

  @override
  String get yearReviewSummaryQuakes => '有感地震';

  @override
  String get yearReviewSummaryNoData => '尚無資料';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km 公里';
  }

  @override
  String get yearReviewShare => '分享';

  @override
  String get yearReviewShareFailed => '分享失敗，請再試一次';

  @override
  String yearReviewShareSubject(int year) {
    return '我的 $year 年度回顧';
  }

  @override
  String get yearReviewPlacesTitle => '待過的地方';

  @override
  String get yearReviewPlacesTowns => '去過的鄉鎮市區';

  @override
  String get yearReviewPlacesTopTitle => '待最久的地方';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours 小時';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town（$city）';
  }

  @override
  String get yearReviewPlacesOvernight => '最常過夜';

  @override
  String get yearReviewPlacesEmpty => '開啟背景定位後才會記錄去過的地方';

  @override
  String get yearReviewWeatherTitle => '所在地的天氣';

  @override
  String get yearReviewWeatherHottest => '最熱';

  @override
  String get yearReviewWeatherColdest => '最冷';

  @override
  String get yearReviewWeatherWettest => '最大時雨量（mm）';

  @override
  String get yearReviewWeatherDays => '記錄天數';

  @override
  String get yearReviewWeatherEmpty => '還沒有天氣紀錄';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return '從 $date 開始記錄，明年見';
  }

  @override
  String get yearReviewQuakeMonthsTitle => '每月有感地震';

  @override
  String get yearReviewQuakeMonthsByMonth => '各月次數';

  @override
  String get yearReviewQuakeDistribution => '震度分布';

  @override
  String get yearReviewQuakeLatest => '最近一次';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => '選擇分享圖';

  @override
  String get yearReviewPictureSummary => '總覽';

  @override
  String get yearReviewPictureUsage => '使用時間';

  @override
  String get yearReviewPicturePlaces => '去過的地方';

  @override
  String get yearReviewPictureTrack => '移動軌跡';

  @override
  String yearReviewPictureTrackNote(int month) {
    return '這張圖會畫出你 $month 月走過的大致路線（精度約 1 公里），看到的人可能猜得出你常去的地方。';
  }

  @override
  String get yearReviewPictureFailed => '無法產生分享圖，請重試。';

  @override
  String get yearReviewPictureSummaryCaption => '一張圖看完這一年';

  @override
  String get yearReviewPictureUsageCaption => '你都在幾點打開 DPIP';

  @override
  String get yearReviewPicturePlacesCaption => '在地圖上點亮去過的鄉鎮市區';

  @override
  String get yearReviewTaiwanQuakesTitle => '台灣這一年的地震';

  @override
  String get yearReviewTaiwanQuakesCount => '規模 4.0 以上的地震';

  @override
  String get yearReviewTaiwanQuakesLegend => '縣市顏色是最大震度，✕ 是震央，越大震度越強';

  @override
  String get yearReviewTaiwanQuakesByMonth => '各月規模 4.0 以上的地震';

  @override
  String get yearReviewTaiwanQuakesEmpty => '無法取得全國地震資料';

  @override
  String get yearReviewTaiwanQuakesNone => '這一年沒有規模 4.0 以上的地震';
}
