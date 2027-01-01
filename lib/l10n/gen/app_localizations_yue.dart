// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Yue Chinese Cantonese (`yue`).
class AppLocalizationsYue extends AppLocalizations {
  AppLocalizationsYue([String locale = 'yue']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '北緯 $lat 度';
  }

  @override
  String get onboardingSkipBody =>
      '未授權定位同通知,DPIP 將冇辦法即時通知你所在地嘅地震同災害。你仍可稍後喺設定中開啟。';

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
      'Android 會暫停你長期未開啟嘅 App 並撤銷佢哋嘅權限，噉會令災害警報冇辦法送到你所在地。';

  @override
  String get onboardingPermBackgroundExec => '背景執行';

  @override
  String get onboardingPermBackgroundExecDesc => '關閉時，App 唔會被喚醒回報你嘅位置。';

  @override
  String get onboardingPermVendorPower => '手機廠商省電設定';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand 會停止你最近冇開過嘅 App 嘅背景作業。App 冇辦法偵測或變更，請手動允許。';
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
  String get mapTerrainReliefHint => '喺底圖上顯示立體地形陰影';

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
  String get permissionsBody => 'DPIP 需要呢些權限才能即時通知你。收唔到警報時，通常就係其中一項尚未開啟。';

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
  String get updateAvailableStoreBody => '商店有新嘅更新可以下載。';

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
  String get updateNow => '即刻更新';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '由 $from 更新到 $to';
  }

  @override
  String get changelogShowSnapshots => '顯示測試版';

  @override
  String get changelogTitle => '更新日誌';

  @override
  String get reportFilterOrderDesc => '降序';

  @override
  String get meshtasticExcludeMqttSubtitle => '經網際網路橋接、並非無線電聽到嘅節點';

  @override
  String get reportFilterIntensityInfoTitle => '震度新制同舊制';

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
  String get eewNone => '而家冇地震速報';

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
  String get moreLinkOpenFailed => '冇辦法開啟連結';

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
  String get mapLayerStyleBdTooltip => 'Dvorak BD 曲線——熱帶氣旋強度分析嘅階梯灰階';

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
  String get reportListEmpty => '而家冇地震報告';

  @override
  String get reportListEnd => '已到最後一頁';

  @override
  String get mapLayerSatelliteTruecolor => 'ひまわり 真彩色';

  @override
  String get typhoonOverlaySectionExtra => '覆蓋層';

  @override
  String get eewSWave => '震波';

  @override
  String get meshtasticBusyTitle => '另一個 App 正在使用呢台裝置';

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
  String get mapTimelineNow => '而家';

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
      'DPIP 致力於提供即時防災資訊，冇廣告或其他營利模式。你嘅支援能幫助我哋維持伺服器運作並持續開發。';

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
  String get feedReplaying => '重播緊';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '顯示';

  @override
  String get rainInterval3d => '3 日';

  @override
  String get defaultMapLayerSubtitle => '開啟地圖分頁時顯示此圖層，底部導覽列圖示同文字會一併更新。';

  @override
  String get aedDescription => '備註';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '雷達回波（對齊颱風報文時間）';

  @override
  String get onboardingPermLocationDesc => '依你所在位置推送本地警報。';

  @override
  String get mapLayerSatelliteB16 => 'ひまわり 二氧化碳(B16)';

  @override
  String get homeActiveEventsEmpty => '而家冇生效中嘅事件';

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
  String get onboardingPermNotifyDesc => '在地震、天氣同災害發生時,即時傳遞警報通知。';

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
  String get weatherRankingEmpty => '而家冇可排序嘅觀測';

  @override
  String get notifySectionOther => '其他';

  @override
  String get weatherRankingCurrent => '而家';

  @override
  String get weatherRankingLatest => '最新';

  @override
  String get weatherRankingPickTime => '選擇資料時間';

  @override
  String get weatherRankingRainMissingAt => '呢個時間冇雨量資料';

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
  String get meshtasticNoDevices => '找唔到 Meshtastic 裝置';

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
  String get dpmYes => '係';

  @override
  String get meshtasticNoHistory => '歷史紀錄還唔夠';

  @override
  String get reportDetailLocalIntensityUnavailable => '冇震度訊息';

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
  String get replayEewWaiting => '目前重播時間未有速報資料';

  @override
  String get replayEewRetrying => '速報資料載入失敗，正在重試';

  @override
  String get replayEewUnavailable => '速報資料暫時未能取得';

  @override
  String get replayEewNone => '今次重播未偵測到速報資料';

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
      'DPIP 係同你並肩嘅防災夥伴,整合強震即時警報、地震報告、天氣同各類災害資訊,喺關鍵時刻即時通知你。\n\n• 地震:強震即時警報、震度速報同地震報告\n• 天氣:雷暴即時訊息、天氣警告及特報\n• 海嘯同防災資訊\n\n接下來,我哋會請你閱讀服務條款,並授權幾項讓 DPIP 能即時守護你嘅權限。';

  @override
  String get shelterCapacityLabel => '收容人數';

  @override
  String get reportShareTitle => '地震分享圖片';

  @override
  String get reportSharePreview => '地震分享圖預覽';

  @override
  String get reportSharePreviewUpdating => '地震分享圖預覽更新緊';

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
  String get reportDetailImageSaveSettingsRequired => '請喺設定允許取用相片，再試儲存。';

  @override
  String get reportDetailImageSaveRestricted => '裝置限制咗相片存取權限。';

  @override
  String get reportDetailImageSaveUnavailable => '呢部裝置唔支援儲存到相簿。';

  @override
  String get reportShareInstagram => 'Instagram 限時動態';

  @override
  String get reportShareInstagramAccessibility => '分享到 Instagram 限時動態';

  @override
  String get reportShareInstagramUnavailable => '呢部裝置暫時用唔到 Instagram 限時動態。';

  @override
  String get reportShareInstagramOpened => '已開啟 Instagram。請喺限時動態編輯器確認圖片。';

  @override
  String get reportShareInstagramLaunchFailed => '開唔到 Instagram 限時動態，請再試。';

  @override
  String get reportShareOtherMethods => '其他分享方式';

  @override
  String get reportShareExporting => '匯出緊圖片';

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
  String get reportShareUnsupportedLanguage => '地震分享圖片暫時只支援台灣繁體中文。';

  @override
  String get reportShareUnsupportedReport => '呢份地震報告缺少可以核實嘅資料，整唔到分享圖片。';

  @override
  String get reportShareRendererUnavailable => '呢個版本載入唔到製作地震分享圖片嘅原生程式庫。';

  @override
  String get reportShareRendererIncompatible => '原生函式庫唔支援呢個格式。';

  @override
  String get reportShareCoverageTitle => '超出地圖支援範圍';

  @override
  String get reportShareCoverageMessage =>
      '呢份地震報告嘅地圖範圍超出目前支援區域，你仍然可以用資訊卡分享地震資訊。';

  @override
  String get reportShareSwitchToInformationCard => '切換至 4:5 資訊卡';

  @override
  String get reportShareTimeout => '製作分享圖片逾時，請再試。';

  @override
  String get reportShareRenderFailed => '整唔到地震分享圖片，請再試。';

  @override
  String get reportShareExportFailed => '開唔到系統分享，請再試。';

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
  String get mapRecenterTaiwanSubtitle => '每次入地圖都拉返成個台灣';

  @override
  String get eewSourceSettings => '地震速報來源';

  @override
  String get eewSourceSubtitle => '選擇要顯示哪些機構發布嘅地震速報。';

  @override
  String get eewSourceAll => '所有來源';

  @override
  String get eewSourceAllDescription => '顯示所有機構發布嘅地震速報。';

  @override
  String get eewSourceCwaOnly => '僅中央氣象署';

  @override
  String get eewSourceCwaOnlyDescription => '只顯示中央氣象署發布嘅地震速報。';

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
  String get morePartnersNote => '依合作時間先後排列。感謝呢些個人同公司對防災嘅貢獻，佢哋讓 DPIP 成為可能。';

  @override
  String get morePartnerGeoscience => '巨科資訊有限公司';

  @override
  String get morePartnerTwds => '台灣數位串流有限公司';

  @override
  String get morePartnerThinktron => '興創知能股份有限公司';

  @override
  String get morePartnerJimsun => '阿良的嵌入式系統技術學習區';

  @override
  String get reportFilterIntensityInfoLegacyBody => '震度僅 0–7，冇 5弱／5強／6弱／6強。';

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
  String get radarTownOutlineHint => '較細嘅分區';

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
  String get windForecastTownOutlineHint => '更細嘅網格';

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
  String get onboardingPermBackgroundDesc => '選擇「一律允許」,關閉 App 都能推送本地警報。';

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
  String get changelogCurrentVersion => '而家版本';

  @override
  String get typhoonLabelPressure => '中心氣壓';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '放大時顯示預測點詳細卡片';

  @override
  String get aedOpenRemark => '開放時間備註';

  @override
  String get onboardingPermsBody => '為咗喺災害發生嘅第一時間通知你,請授權以下權限。你隨時可以喺系統設定中更改。';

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
  String get commonEmpty => '冇資料';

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
  String get reportDetailImageSavePermissionDenied => '要相簿權限先可以儲存圖片';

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
  String get meshtasticChannelFailed => '冇辦法設定 DPIP 頻道';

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
  String get dpmSheetEmpty => '點選地圖上嘅標記查看詳情';

  @override
  String get onboardingSkipLeave => '仍要略過';

  @override
  String get aedPlaceDesc => '放置位置講明';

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
  String get monitorSpectrogramHint => '有地震？用頻譜圖睇吓';

  @override
  String get monitorWaiting => '等待資料…';

  @override
  String get typhoonOverlayForecastCallouts => '預測點資訊';

  @override
  String get reportDetailEpicenter => '震央座標';

  @override
  String get meshtasticVoltage => '電壓';

  @override
  String get mapLayerMeshtasticSubtitle => '電台聽到過嘅 LoRa 網狀網路節點';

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
  String get homeViewOnMap => '前往地圖查看';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '舊制（2020 以前）';

  @override
  String get typhoonLabelSpeed => '過去移動時速';

  @override
  String mapAppOpenFailed(String app) {
    return '冇辦法開啟 $app';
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
  String get changelogBodyEmpty => '此版本冇講明。';

  @override
  String get changelogOpenOnGitHub => '喺 GitHub 查看';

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
  String get homeForecastEmpty => '而家冇預報資料';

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
  String get onboardingPermCriticalDesc => '讓危及生命嘅強震即時警報,即使喺靜音或勿擾模式下都能發出聲響。';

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
  String get sponsorRestoreUnavailable => '冇辦法連線至商店，請稍後再試';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '尚未新增常用地區';

  @override
  String get onboardingPermBatteryDesc => '允許 DPIP 喺背景持續運作,避免警報延遲或漏收。';

  @override
  String get mapNavDisaster => '防災';

  @override
  String get radarScanRangeSubtitle => '標示四座雷達實際觀測到嘅範圍。';

  @override
  String get aedHoursSunday => '週日開放時間';

  @override
  String get reportDetailOriginTime => '發震時間';

  @override
  String get trendNoData => '冇趨勢資料';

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
  String get changelogEmpty => '而家冇更新日誌';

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
  String get commonFetchFailed => '冇辦法獲取資料,請稍後重試';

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
  String get locationBannerPermission => '尚未授權定位,冇辦法針對你嘅所在地推送警報。';

  @override
  String get typhoonOverlayWeatherNoneTooltip => '唔疊雷達或紅外線';

  @override
  String get radarCountyOutlineHint => '畫喺回波上面';

  @override
  String get windForecastCountyOutlineHint => '繪製喺風場上面';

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
  String get mapAppCallFailed => '此裝置冇辦法撥打電話';

  @override
  String get reportFilterAny => '唔限';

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
      other: '再點 $count 下，就會喺「實驗性功能」顯示隱藏選項',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '已經喺「實驗性功能」顯示隱藏選項';

  @override
  String get experimentalUnlockAlready => '「實驗性功能」已經顯示咗隱藏選項';

  @override
  String get onboardingTermsBody =>
      '使用 DPIP 前,請詳閱以下注意事項:\n\n• 任何資訊應以中央氣象署發布嘅內容為準。\n\n• 根據網絡狀態、伺服器狀態、應用程式狀態、上游資料來源狀態等,有收唔到資訊嘅可能性,我哋會盡力避免此類情況,但唔保證一定唔會發生。\n\n• 強烈搖晃有機會早過通知到達用戶所在地。\n\n• 地震速報係快速計算嘅結果,可能存在較大誤差,應該理解並謹慎使用。\n\n• 任何唔受官方認可嘅行為均有可能承擔法律風險,請務必遵守相關規範。\n\n此外,為提供本地化警報,本服務會喺前景及背景收集並上傳你嘅概略位置同裝置推送識別碼,僅用嚟決定應向你推送嘅警報。\n\n㩒下方「同意並繼續」就表示你已閱讀、理解並同意上述事項。';

  @override
  String get reportFilterTitle => '篩選';

  @override
  String get onboardingPermCritical => '重大通知';

  @override
  String get onboardingPermUrgentAndroid => '勿擾模式下嘅重大通知';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '按需要選擇可喺勿擾模式期間發出嘅重大通知。靜音、音量同目前模式仍然會影響聲音。';

  @override
  String get permissionGuideUrgentAndroid => '請喺頻道設定選擇係咪允許呢個通知打斷勿擾模式，再返到 DPIP。';

  @override
  String get urgentNotificationBypassesDnd => '勿擾模式期間仍允許通知';

  @override
  String get urgentNotificationFollowsDnd => '跟隨勿擾模式';

  @override
  String trendCumulativeTotal(String total) {
    return '累計 $total mm';
  }

  @override
  String get languageName => '粵語';

  @override
  String get reportListEmptyFiltered => '冇符合條件嘅地震報告';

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
  String get reportDetailLocalIntensity => '所在地嘅震度';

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
  String get meshtasticSendHint => '要廣播嘅訊息';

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
  String get restroomGradePoor => '唔合格';

  @override
  String get restroomCategoryTourist => '觀光地區及風景區';

  @override
  String get locationBannerServiceOff => '定位服務已關閉,冇辦法針對你嘅所在地推送警報。';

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
  String get notifyBannerDisabled => '通知已關閉,將收唔到災害警報。';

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
      '請先喺另一個 Meshtastic App 中斷線。兩個 App 同時連同一台裝置會互相搶走訊息，導致部分訊息遺失。';

  @override
  String get meshtasticChannelNoSlot => '冇可用嘅頻道空位 — 請先喺裝置上空出一個';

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
  String get moreVersionNotesHighlightsSubtitle => '呢個版本做咗哪些改變';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train 重點整理';
  }

  @override
  String get releaseHighlightsTabNormal => '做咗哪些改變';

  @override
  String get releaseHighlightsTabAdvanced => '深入技術';

  @override
  String get releaseHighlightsEmpty => '而家冇內容。';

  @override
  String get releaseHighlightsPrev => '上一頁';

  @override
  String get releaseHighlightsNext => '下一頁';

  @override
  String get releaseHighlightsDone => '完成';

  @override
  String get releaseHighlightsSeeNotes => '查看完整更新日誌';

  @override
  String get moreVersionNotesEmpty => '找唔到而家版本嘅更新日誌';

  @override
  String get reportNotFound => '搵唔到呢份地震報告';

  @override
  String get moreVersionSnapshot => '測試版';

  @override
  String get mapLayerSatelliteTransparentNoData => '無資料(陸地) = 透明';

  @override
  String get restroomCategoryGovernment => '民眾洽公場所';

  @override
  String get typhoonLegendCurrent => '而家中心';

  @override
  String get aedAddress => '地址';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => '測試版';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '震度為 0–4、5弱、5強、6弱、6強、7。篩選滑桿依新制；列表中較早嘅地震會以舊制標示顯示。';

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
      '通知會按 GPS 或手動設定嘅所在地發送，常用地區只供睇資訊，唔會影響通知發送。手動設定嘅所在地請同實際位置保持一致，以免錯過當地通知。';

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
      '要將呢台裝置切換為 TW 地區嗎？裝置會重新啟動並短暫斷線，上面嘅其他頻道都會一齊改變。';

  @override
  String get dataEarthquakeSubtitle => '地震報告';

  @override
  String get typhoonNoActive => '而家無颱風';

  @override
  String get mapLayerSatelliteB11 => 'ひまわり 二氧化硫/雲相(B11)';

  @override
  String get navEvents => '事件';

  @override
  String get onboardingTermsTitle => '服務條款';

  @override
  String get mapOsmOverlay => '詳細地圖';

  @override
  String get mapOsmOverlayHint => '顯示更完整嘅道路、建物同地名';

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
  String get mapOsmSectionNatural => '地表同自然';

  @override
  String get mapOsmSectionRoadsAndBuildings => '道路同建物';

  @override
  String get mapOsmSectionLabelsAndPlaces => '地名同標示';

  @override
  String get mapTownLabels => '鄉鎮名稱';

  @override
  String get mapSettingsPanel => '地圖設定面板';

  @override
  String get notifySetFailed => '設定失敗,請稍後再試。';

  @override
  String get meshtasticDisconnect => '斷線';

  @override
  String get meshtasticUndecoded => '冇辦法解密';

  @override
  String get notifyAnnouncement => '公告';

  @override
  String get onboardingIntroTitle => '歡迎使用 DPIP';

  @override
  String get regionCurrentUnavailable => '目前所在地唔喺服務範圍內';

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
  String get moonNow => '而家';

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
  String get sunSet => '日冇';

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
  String get tonightNeverDark => '整夜唔全暗';

  @override
  String get tonightDarkWindow => '暗窗';

  @override
  String get tonightMoonAllNight => '月亮整夜喺天上';

  @override
  String get tonightDarkTotal => '總暗時';

  @override
  String get tonightMoonlight => '月光';

  @override
  String get tonightSectionShowers => '流星雨';

  @override
  String get tonightRadiantDown => '輻射點唔升起';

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
  String get deepSkyIrregularGalaxy => '唔規則星系';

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
  String get tideDisclaimer => '僅為天文引潮力，非港口潮汐表。水位請參考氣象署公布嘅潮汐預報。';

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
  String get tonightNoShowers => '而家無流星雨';

  @override
  String get tonightNoPasses => '48 小時內無可見過境';

  @override
  String get tonightSatellitesUnavailable => '冇辦法讀取軌道資料';

  @override
  String get tonightNoTargets => '無足夠高度嘅目標';

  @override
  String get skyChartUnavailable => '冇辦法讀取星表';

  @override
  String get permissionSettingsTitle => '請到系統設定開啟';

  @override
  String get permissionSettingsHint => '返回 App 後會自動重新檢查。';

  @override
  String get permissionOpenSettings => '前往設定';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」已被拒絕，系統唔會再詢問。請到設定中開啟。';
  }

  @override
  String get permissionGuideNotification => '請到系統設定中開啟通知權限。';

  @override
  String get permissionGuideForegroundLocation => '請到系統設定中開啟精確位置權限。';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '請喺「$option」中改為「允許所有時間」。';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      '請到系統設定中允許背景執行,避免收到通知時被系統暫停。';

  @override
  String get permissionGuideUnusedPause => '若應用程式被標記為「未使用」,請喺系統設定中改為「允許」。';

  @override
  String get permissionGuideUnusedFreeSpace => '若應用程式因暫存空間唔夠被暫停,請清除暫存後重新開啟。';

  @override
  String get permissionGuideUnusedRevoke => '若應用程式權限被撤銷,請喺系統設定中重新授予。';

  @override
  String get permissionGuideUnusedPlayProtect =>
      '若被 Play 保護機制暫停,請到 Google Play 中檢查應用程式狀態。';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '請到「$vendor」嘅省電設定中,將本應用程式設為「唔限制」。';
  }

  @override
  String get permissionLiveActivities => '即時動態';

  @override
  String get permissionLiveActivitiesDesc =>
      '強震即時警報發布期間，喺鎖定畫面同動態島持續顯示最新資訊。關閉咗都會照常收到通知。';

  @override
  String get permissionGuideLiveActivities =>
      'iOS 冇辦法直接開到呢個開關。跟住會開啟「設定」入面 DPIP 嘅頁面，請喺度開啟「即時動態」。';

  @override
  String get permissionTurnOff => '關閉';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '強震即時警報發布期間，喺狀態列同通知欄持續顯示倒數同最新資訊。關閉咗都會照常收到通知。';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS 冇辦法直接開到呢個開關。跟住會開啟「設定」入面 DPIP 嘅頁面，請喺度關閉「即時動態」。';

  @override
  String get permissionGuideLiveUpdate =>
      '請喺跟住開啟嘅系統設定頁面，允許 DPIP 顯示 Live Update。';

  @override
  String get permissionGuideLiveUpdateOff =>
      '請喺跟住開啟嘅系統設定頁面，關閉 DPIP 嘅 Live Update。';

  @override
  String get permissionSwitchOnTitle => '請到系統設定開啟';

  @override
  String get permissionSwitchOffTitle => '請到系統設定關閉';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」只可以喺系統設定入面開啟。';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」只可以喺系統設定入面關閉，關閉咗都會照常收到通知。';
  }

  @override
  String get notifyLivePresentationOn => '已開啟，撳一下去系統設定關閉';

  @override
  String get notifyLivePresentationOff => '已關閉，撳一下去系統設定開啟';

  @override
  String get permissionStillRequired => '仍然需要此權限,請到設定中開啟。';

  @override
  String get permissionVerifyManually => '請手動確認此權限已喺系統設定中開啟。';

  @override
  String get permissionBackgroundLocationOption => '「允許所有時間」';

  @override
  String get displayTextSize => '文字大小';

  @override
  String get displayTextSizeDesc => '只調整 App 介面嘅文字，地圖上嘅文字維持原本大小。';

  @override
  String get displayTextWeight => '文字粗細';

  @override
  String get displayTextWeightDesc => '文字較粗時可能更容易閱讀。';

  @override
  String get displayContrast => '對比度';

  @override
  String get displayContrastDesc => '對比越高，文字同背景越分明。';

  @override
  String get displayColorVision => '色覺調整';

  @override
  String get displayColorVisionDesc => '整個 App 嘅顏色都會一併調整，包括地圖。';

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
  String get meshtasticStatRelayShareHint => '佔本機發送量嘅比例';

  @override
  String get meshtasticStatRelayValue => '轉發成功率';

  @override
  String get meshtasticStatRelaySolePath => '經常係唯一路徑 — 網絡依賴此節點';

  @override
  String get meshtasticStatRelayRedundant => '其他節點都覆蓋同樣路徑';

  @override
  String get meshtasticStatRedundancy => '重複接收';

  @override
  String get meshtasticStatThinEdge => '備援路徑少 — 一個中繼失效就可能斷線';

  @override
  String get meshtasticStatWellCovered => '有多條路徑可達';

  @override
  String get meshtasticStatErrorRate => '接收錯誤率';

  @override
  String get meshtasticStatErrorRateHint => '空中時間唔變卻升高 = 干擾';

  @override
  String get meshtasticTraceRoute => '追蹤路由';

  @override
  String get meshtasticTracing => '追蹤中…';

  @override
  String get meshtasticTraceUnreadable => '冇辦法解讀嘅回覆';

  @override
  String get meshtasticTraceOffline => '未連線至電台';

  @override
  String get meshtasticTraceCooldown => '電台限制每 30 秒一次';

  @override
  String get meshtasticTraceNoReply => '冇回應 — 超出範圍或金鑰唔同';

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
  String get dumpIncludeSensitiveHint => '包含日誌同背景定位入面嘅座標；唔勾選就會以 null 取代';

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
  String get notifyTestIntro => '撳一下就會真係發送嗰則警報。重大警報會用最大音量播放，仲會穿透靜音同勿擾模式。';

  @override
  String get notifyTestCriticalDenied => '呢部裝置未允許「重要警告」，重大警報喺靜音時一樣唔會出聲。';

  @override
  String get notifyTestPermissionOff => '通知已關閉，測試唔會有任何反應。';

  @override
  String get notifyTestBehaviourOverrides => '會穿透靜音同勿擾模式';

  @override
  String get notifyTestBehaviourAlerts => '有聲音仲會彈橫幅，但手機靜音時唔會響';

  @override
  String get notifyTestBehaviourSounds => '有聲音、唔會彈橫幅，手機靜音時唔會響';

  @override
  String get notifyTestBehaviourSilent => '無聲，只會出現喺通知中心';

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
  String get moreBugReports => '已回報嘅錯誤';

  @override
  String get bugTrackerEmpty => '仲未有已回報嘅錯誤';

  @override
  String get bugTrackerReplies => '回覆';

  @override
  String get bugTrackerGoToDiscord => '搵唔到你嘅問題？快啲去 Discord 回報！';

  @override
  String get bugTrackerNoMatch => '冇符合所選標籤嘅錯誤回報';

  @override
  String get bugTrackerDeveloper => '開發人員';

  @override
  String get bugTrackerCannotDisplay => '無法顯示呢個內容，請去 Discord 查看';

  @override
  String get bugTrackerJoinDiscussion => '去 Discord 一齊傾';

  @override
  String get bugTrackerSortLast => '最後傾偈';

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
  String get eewSpokenAnnouncementDescription => '開咗強震監視器嘅時候，會先讀出預估震度，之後先播警示音。';

  @override
  String get mapOverlaySectionData => '資料圖層';

  @override
  String get radarLightningOverlay => '顯示閃電';

  @override
  String get radarLightningOverlayHint => '顯示同畫面回波同一時間嘅落雷';

  @override
  String get radarLightningOverlaySubtitle => '喺而家嘅雷達回波上面疊加同一時間嘅閃電落雷。';

  @override
  String get radarWindOverlay => '顯示風向';

  @override
  String get radarWindOverlayHint => '顯示同畫面回波同一時間嘅測站風向';

  @override
  String get radarWindOverlaySubtitle => '喺而家嘅雷達回波上面疊加同一時間嘅測站風向同風速。';

  @override
  String get moreSectionAccessibility => '無障礙';

  @override
  String get eewSpokenAnnouncementOn => '開啟';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '會先讀出預估震度，之後先播警示音——即係警示音會遲咗一句嘢咁耐。';

  @override
  String get eewSpokenAnnouncementOff => '關閉';

  @override
  String get mapLayerTsunami => '海嘯警報';

  @override
  String get tsunamiCurrent => '而家';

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
  String get tsunamiEvent => '海嘯';

  @override
  String get tsunamiHistoryEmpty => '冇歷史海嘯事件';

  @override
  String get tsunamiNoCurrent => '最近 7 天冇海嘯警報事件';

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
  String get mapLayerLocationTrackSubtitle => '呢部手機去過嘅地方，只存喺本機';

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
  String get locationTrackRangeEmpty => '呢段期間冇紀錄';

  @override
  String get locationTrackLocalOnly =>
      '只會存喺呢部手機，唔會上載。解除安裝 App 或者清除 App 資料之後就會消失。';

  @override
  String get locationTrackEmpty => '仲未有軌跡';

  @override
  String get locationTrackEmptyBody => '允許背景位置之後，呢部手機會自動記錄移動軌跡。';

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
      '最多保留 50 MB，大約可以存 300 萬個點以上；以一般每日 100–300 個點估算，大約係幾十年嘅紀錄。存滿之後會先刪除最舊嘅點。';

  @override
  String locationTrackGapNote(int hours) {
    return '相隔超過 $hours 個鐘嘅點唔會連線。';
  }

  @override
  String get locationTrackClear => '清除軌跡';

  @override
  String get locationTrackClearConfirm => '呢部手機記錄嘅所有軌跡都會刪除，而且無法復原。';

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
  String get locationTrackMetricDistance => '行咗幾遠';

  @override
  String get locationTrackMetricPlaces => '停留地點';

  @override
  String get locationTrackMetricMoving => '移動時間';

  @override
  String get locationTrackStayLabel => '停留地點';

  @override
  String locationTrackStayDuration(String duration) {
    return '停留咗 $duration';
  }

  @override
  String get locationTrackTripWalking => '行路';

  @override
  String get locationTrackTripCycling => '踩單車';

  @override
  String get locationTrackTripDriving => '移動';

  @override
  String get locationTrackPrevDay => '前一日';

  @override
  String get locationTrackNextDay => '後一日';

  @override
  String get locationTrackPickDate => '揀日期';

  @override
  String get locationTrackRecenter => '睇晒全部軌跡';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours 個鐘 $minutes 分';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours 個鐘';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get locationTrackDurationUnderMinute => '唔夠 1 分鐘';

  @override
  String get locationTrackDayEmptyAction => '睇最近 7 日';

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
  String get locationTrackImportEmpty => '檔案入面搵唔到有效嘅軌跡資料';

  @override
  String get locationTrackImportFailed => '匯入軌跡失敗';

  @override
  String get eewCancelled => '已取消';

  @override
  String get eewCancelledNotice => '發布單位已取消呢個速報';

  @override
  String get eewFeedDown => '地震速報連接中斷，重新連接緊…';

  @override
  String get notifyPresetSection => '快速設定';

  @override
  String get notifyPresetRecommended => '建議';

  @override
  String get notifyPresetRecommendedDescription =>
      '所在地嘅地震、天氣同防災警訊，加埋海嘯消息同公告；唔包同震度速報重複嘅地震報告';

  @override
  String get notifyPresetAll => '全部';

  @override
  String get notifyPresetAllDescription => '每個頻道都收晒全部，包括全台各地嘅地震';

  @override
  String get notifyPresetEmergencyOnly => '只限緊急';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '淨係關乎安全先通知你：所在地震度 4 或以上嘅地震速報、所在地嘅天氣同防災警訊，同埋海嘯警報';

  @override
  String get notifyPresetCustom => '自訂';

  @override
  String get notifyPresetCustomDescription => '喺下面逐項調整各個頻道';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '套用「$preset」？';
  }

  @override
  String get notifyPresetConfirmBody => '下面每個頻道都會改成呢個組合，取代你逐項調整過嘅設定。';

  @override
  String get notifyPresetApply => '套用';

  @override
  String get notifyPresetApplying => '套用緊…';

  @override
  String get onboardingNotifyTitle => '通知偏好';

  @override
  String get onboardingNotifyBody => '揀一個起點先，之後隨時可以喺「通知設定」逐項調整。每個選項都會保留地震速報。';

  @override
  String get onboardingNotifySkip => '跳過，遲啲先設定';

  @override
  String get seismometerTitle => '地震儀';

  @override
  String get seismometerIntensity => '計測震度';

  @override
  String seismometerCalibrating(int seconds) {
    return '校正緊，請保持手機唔好郁（$seconds 秒）';
  }

  @override
  String seismometerBuffering(int percent) {
    return '累積緊資料 $percent%';
  }

  @override
  String get seismometerMeasuring => '量測緊';

  @override
  String get seismometerUnavailable => '呢部裝置冇可用嘅加速度計';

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
      '請將手機平放喺穩固嘅平面上面。手機感測器精度有限，量測結果只供參考，唔代表中央氣象署發布嘅震度。';

  @override
  String get seismometerAlgorithm => '用 ES-Net 嗰套 JMA 計測震度演算法計';

  @override
  String get waveformLayerSubtitle => '測站最近 5 分鐘嘅即時波形同頻譜';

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
  String get waveformMore => '用 QuakeNeko 睇更多';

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
  String get waveformDotEmpty => '冇資料';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$station$plot，最近 5 分鐘';
  }

  @override
  String waveformNewest(String time) {
    return '最新資料 $time';
  }

  @override
  String get waveformNoData => '呢個測站而家冇傳送資料';

  @override
  String get waveformNoStations => '而家冇測站傳送緊資料';

  @override
  String get waveformDisclaimer => '呢啲係儀器資料，只供參考，唔係官方嘅地震報告或者警報。';

  @override
  String get trendRainPastHour => '過去 1 個鐘雨量';

  @override
  String get trendRainHourLastReading => '截至呢個鐘最後一筆嘅 1 個鐘雨量';

  @override
  String get experimentalCategorySound => '音效';

  @override
  String get experimentalCategoryGraphics => '圖形';

  @override
  String get experimentalCategoryTools => '工具';

  @override
  String get experimentalSeismometer => '地震儀';

  @override
  String get experimentalSeismometerSubtitle => '喺資料分頁顯示地震儀';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa 離線通訊（開發中）';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic 仲喺開發緊';

  @override
  String get experimentalMeshtasticWarningBody =>
      '呢個功能仲未完善，可能會有問題或者用唔到。開咗之後「更多」會出現 Mesh 入口，地圖亦會多一個 Mesh 圖層。';

  @override
  String get experimentalMeshtasticWarningConfirm => '照開';

  @override
  String get aiChatTitle => 'AI 助理';

  @override
  String get aiChatNew => '新對話';

  @override
  String get aiChatAbout => '說明';

  @override
  String get aiChatInputHint => '問下地震、天氣或者颱風…';

  @override
  String get aiChatSend => '傳送';

  @override
  String get aiChatStop => '停止';

  @override
  String get aiChatDisclaimer => 'AI 有機會出錯，緊急時請以官方警報為準。';

  @override
  String get aiChatEmptyTitle => '想知啲乜？';

  @override
  String get aiChatSuggestionQuakes => '最近有冇地震？';

  @override
  String get aiChatSuggestionRain => '我呢度今日會唔會落雨？';

  @override
  String get aiChatSuggestionTyphoon => '而家有冇颱風？';

  @override
  String get aiChatSuggestionAlerts => '而家有咩災害警報？';

  @override
  String get aiChatThinking => '諗緊…';

  @override
  String get aiChatWaiting => '等緊回覆…';

  @override
  String get aiChatStopped => '已停止';

  @override
  String get aiChatOpenSettings => '開啟設定';

  @override
  String get aiChatCopied => '已複製';

  @override
  String get aiChatSetupTitle => '未設定 AI 服務';

  @override
  String get aiChatSetupBody => '填入你自己嘅 AI 服務網址、金鑰同模型就可以開始。';

  @override
  String get aiChatSetupAction => '去設定';

  @override
  String get aiIntroTitle => 'AI 助理';

  @override
  String get aiIntroBody => '問下最近嘅地震、聽日嘅天氣或者颱風動向。AI 會先即時查 DPIP 嘅資料，再用你嘅語言答你。';

  @override
  String get aiIntroOwnKeyTitle => '用你自己嘅 AI 服務';

  @override
  String get aiIntroOwnKeyBody =>
      '填入任何兼容 OpenAI 格式、支援工具呼叫嘅 AI 服務網址同金鑰，例如 OpenAI、Google Gemini、Anthropic、OpenRouter。用量同費用由你嘅 AI 服務計。';

  @override
  String get aiIntroLocalTitle => '金鑰只會存喺呢部手機，對話唔會儲存';

  @override
  String get aiIntroLocalBody =>
      'API 金鑰存喺系統嘅金鑰庫（iOS 鑰匙圈、Android Keystore），唔會上載去 ExpTech，亦唔會跟備份還原去第二部手機。對話唔會儲存，閂咗 App 就會消失。';

  @override
  String get aiIntroDataTitle => '資料點樣傳送';

  @override
  String get aiIntroDataBody =>
      '你嘅問題會由手機直接傳去你設定嘅 AI 服務，唔經 ExpTech。AI 要資料嗰陣，App 會向 DPIP 嘅公開資料伺服器查，只會傳查詢條件（例如地區代碼或者日期），唔包金鑰同對話。為咗知道「我呢度」係邊度，你喺 App 入面嘅所在地同收藏嘅鄉鎮（只有名稱同代碼）會一齊話俾 AI 知。';

  @override
  String get aiIntroCautionTitle => 'AI 有機會出錯';

  @override
  String get aiIntroCautionBody =>
      'AI 嘅答案只供參考。有機會有危險嗰陣，請先保護自己，並以中央氣象署同政府嘅官方警報同指示為準。';

  @override
  String get aiIntroMcpTitle => '自己整';

  @override
  String get aiIntroMcpBody =>
      'DPIP 嘅資料亦都以 MCP 伺服器形式開放，唯讀、唔使金鑰。可以駁去 Claude、ChatGPT 或者其他支援 MCP 嘅工具，整你自己嘅應用。';

  @override
  String get aiIntroStart => '開始設定';

  @override
  String get aiMcpTitle => 'DPIP MCP 伺服器';

  @override
  String get aiMcpBody => '支援 Streamable HTTP 嘅 MCP 用戶端都可以直接用呢個網址。';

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
      '任何兼容 OpenAI 格式（/chat/completions）同支援工具呼叫嘅服務都得。㩒下面嘅服務會自動填入網址。';

  @override
  String get aiSettingsBaseUrl => 'API 網址';

  @override
  String get aiSettingsBaseUrlHelper => 'API 嘅根網址，通常以 /v1 結尾。';

  @override
  String get aiSettingsUrlEmpty => '請輸入網址';

  @override
  String get aiSettingsUrlInvalid => '呢個唔係有效嘅網址';

  @override
  String get aiSettingsUrlInsecure =>
      '請用 https://。只有駁去呢部手機本身（localhost）先可以用 http://。';

  @override
  String get aiSettingsApiKey => 'API 金鑰';

  @override
  String get aiSettingsApiKeyHelper => '只會存喺呢部手機嘅系統金鑰庫。唔使金鑰嘅服務可以留空。';

  @override
  String get aiSettingsApiKeySaved => '已經儲存咗金鑰。留空會保留原本嘅金鑰；換咗服務網址就會刪除。';

  @override
  String get aiSettingsShowKey => '顯示金鑰';

  @override
  String get aiSettingsHideKey => '隱藏金鑰';

  @override
  String get aiSettingsRemoveKey => '刪除已儲存嘅金鑰';

  @override
  String get aiSettingsKeyRemoved => '已刪除金鑰';

  @override
  String get aiSettingsModel => '模型';

  @override
  String get aiSettingsModelHelper =>
      '要支援工具呼叫（function calling）嘅模型。㩒右邊個掣可以攞服務嘅模型清單。';

  @override
  String get aiSettingsModelEmpty => '請輸入或者揀模型';

  @override
  String get aiSettingsFetchModels => '攞模型清單';

  @override
  String get aiSettingsFilterModels => '搵模型';

  @override
  String get aiSettingsNoModels => '呢個服務冇列出任何模型，請直接輸入名稱。';

  @override
  String get aiSettingsSave => '儲存';

  @override
  String get aiSettingsSaved => '已儲存';

  @override
  String get aiSettingsSaveFailed => '儲存唔到設定，請再試一次。';

  @override
  String get aiSettingsPrivacy => '私隱';

  @override
  String get aiSettingsPrivacyBody =>
      '金鑰只會存喺呢部手機嘅系統金鑰庫，唔會上載去 ExpTech。對話只會喺手機同你嘅 AI 服務之間傳送，唔會儲存。AI 查資料嗰陣，只有查詢條件會傳去 DPIP 嘅資料伺服器。';

  @override
  String get aiSettingsForget => '清除所有 AI 設定';

  @override
  String get aiSettingsForgetTitle => '清除 AI 設定？';

  @override
  String get aiSettingsForgetBody => '會由呢部手機刪除網址、模型同金鑰。';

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
    return '查緊$subject…';
  }

  @override
  String aiToolDone(String subject) {
    return '查咗$subject';
  }

  @override
  String aiToolFailed(String subject) {
    return '查唔到$subject';
  }

  @override
  String get aiErrorUnauthorized => 'API 金鑰無效、過咗期，或者冇用呢個模型嘅權限。';

  @override
  String get aiErrorNotFound => '搵唔到 API 或者模型，請檢查網址同模型名稱。';

  @override
  String get aiErrorRateLimited => '已經到咗 AI 服務嘅速率限制或者額度上限，請遲啲再試或者檢查計劃。';

  @override
  String get aiErrorRejected => 'AI 服務拒絕咗呢個請求，揀咗嘅模型可能唔支援工具呼叫。';

  @override
  String get aiErrorServer => 'AI 服務暫時出錯，請遲啲再試。';

  @override
  String get aiErrorNetwork => '連唔到 AI 服務，請檢查網絡。';

  @override
  String get aiErrorTimeout => 'AI 服務太耐冇回應。';

  @override
  String get aiErrorBadResponse => '認唔到 AI 服務嘅回應，呢個網址可能唔係兼容 OpenAI 格式嘅 API。';

  @override
  String get aiErrorToolsUnavailable => '暫時連唔到 DPIP 資料伺服器，請遲啲再試。';

  @override
  String get aiErrorTooManySteps => 'AI 查咗太多次資料都未有結論，請問得具體啲。';

  @override
  String aiErrorServiceSaid(String detail) {
    return '服務嘅訊息：$detail';
  }

  @override
  String get locationModeTitle => '所在地同通知區域';

  @override
  String get locationModeAuto => '自動（GPS 定位）';

  @override
  String get locationModeAutoSubtitle => '跟手機位置決定所在地同通知區域，郁動嗰陣會自動更新。建議用呢個。';

  @override
  String get locationModeManual => '手動指定鄉鎮';

  @override
  String get locationModeManualSubtitle => '固定用你揀嘅鄉鎮，並且停用 GPS。';

  @override
  String locationModeManualSummary(String place) {
    return '手動：$place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '而家係手動設定。所在地同所有通知都固定喺$place，GPS 已經停用；你唔喺呢度嘅時候，可能收唔到所在地嘅緊急警報。';
  }

  @override
  String get locationModeSwitchToAuto => '切返自動（GPS）';

  @override
  String get locationModeChangeTown => '改鄉鎮';

  @override
  String get locationModeWarningTitle => '除非必要，唔好手動設定';

  @override
  String get locationModeWarningGpsOff => 'GPS 會停用，所在地唔會再跟住你移動';

  @override
  String get locationModeWarningFixedTown => '地震速報、海嘯、警報同特報等所有通知，都只會跟你揀嘅鄉鎮發出';

  @override
  String get locationModeWarningMayMiss => '唔喺呢個鄉鎮嘅時候，可能收唔到所在地嘅緊急警報';

  @override
  String get locationModeWarningHint => '除非部手機定唔到位，否則請保持自動。';

  @override
  String get locationModeWarningAcknowledge => '我明白手動設定可能令我收唔到所在地嘅緊急警報';

  @override
  String get locationModeWarningContinue => '都係要手動設定';

  @override
  String get locationModeKeepAuto => '保持自動';

  @override
  String get locationModePickTownTitle => '揀鄉鎮';

  @override
  String get locationModeSwitchedToAuto => '已經切返自動，改用 GPS 定位';

  @override
  String get homeManualLocationHint => '所在地係手動設定，撳呢度可以切返自動';

  @override
  String locationModeWarningDismiss(int days) {
    return '關閉，$days 日後再提醒';
  }

  @override
  String get locationModeManualBadge => '所在地係手動設定';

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
  String get eventHazardRiverRise => '河水水位';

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
  String get eventHazardRoadClosure => '封路';

  @override
  String get eventHazardAnnouncement => '公告';

  @override
  String get eventHazardClosure => '停工停課';

  @override
  String get eventHazardOther => '其他';

  @override
  String get eventStatusCancelled => '已取消';

  @override
  String get eventStatusOpenEnded => '未定幾時完';

  @override
  String get eventStatusActive => '生效緊';

  @override
  String get eventStatusEnded => '已經完咗';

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
  String get eventReportKindUnknown => '唔知';

  @override
  String get eventDetailTitle => '事件詳情';

  @override
  String get eventDetailReports => '全部報告';

  @override
  String eventDetailEnds(String time) {
    return '幾時完：$time';
  }

  @override
  String get eventDetailEndsUndetermined => '未定';

  @override
  String get eventDetailShowOriginal => '睇原文';

  @override
  String get eventDetailShowTranslation => '睇翻譯';

  @override
  String eventDetailShowAll(int count) {
    return '睇晒全部（$count）';
  }

  @override
  String get eventDetailShowLess => '收埋';

  @override
  String get eventDetailEewLatest => '最新推算';

  @override
  String get eventDetailIntensityByArea => '各區震度';

  @override
  String get eventDetailMissingStations => '冇回傳嘅測站';

  @override
  String get eventDetailTsunamiByArea => '各區預測';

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
  String get eventUntranslatedTag => '未翻譯';

  @override
  String get eventUntranslatedNotice => '呢則仲未翻譯做你用緊嘅語言，暫時顯示中文原文。';

  @override
  String get liveUpdateChannelName => '地震速報即時動態';

  @override
  String get liveUpdateChannelDescription => '喺狀態列持續顯示最新一報同震波抵達倒數，唔會響。';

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
  String get liveUpdateNoteCancelled => '啱啱嘅緊急地震速報已經取消咗';

  @override
  String get liveUpdateNoteFinal => '請留意之後嘅資訊。';

  @override
  String get liveUpdateNoteSevere => '緊急地震速報嘅特別警報，請注意自身安全。';

  @override
  String get liveUpdateNoteFirstAlert => '緊急地震速報已經發布，請提防強烈震動。';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '因為偵測到較大嘅加速度，所以預估震度 $intensity。';
  }

  @override
  String get liveUpdateNoteDirect => '根據即時數據直接估算嘅預估震度。';

  @override
  String get liveUpdateNoteLowPrecision => '只用咗有限數量嘅觀測點，地震震央嘅精度可能較低。';

  @override
  String get liveUpdateDisclaimer => '最終結果應以氣象署發布嘅內容為準';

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
      '鬧鐘音量喺手機靜音或者震動嗰陣通常都仲會響；通知音量跟手機嘅通知音量，靜音或者震動嗰陣唔會響。';

  @override
  String get notifyVolumeChoiceAlarm => '鬧鐘音量';

  @override
  String get notifyVolumeChoiceNotification => '通知音量';

  @override
  String get notifyVolumeChoiceByLevel => '按警報等級';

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
  String get homeDetailRainChance => '落雨機率';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '最高 $pop% · 平均濕度 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '落雨高峰 $time';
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
  String get accountOptional => '登入係自願嘅。地震速報、天氣同通知唔使帳戶都用得。';

  @override
  String get accountSignIn => '登入或註冊';

  @override
  String get accountSigningIn => '登入緊…';

  @override
  String get accountSignInHint => '會打開瀏覽器。輸入電郵地址同收到嘅驗證碼就得，唔使密碼。第一次登入會建立帳戶。';

  @override
  String accountUserId(String id) {
    return '用戶 ID $id';
  }

  @override
  String get accountManage => '管理帳戶';

  @override
  String get accountDelete => '刪除帳戶';

  @override
  String get accountDeleteHint => '會開網頁，喺嗰度完成刪除。';

  @override
  String get accountSignOut => '登出';

  @override
  String get accountSignOutTitle => '要登出 ExpTech 帳戶嗎？';

  @override
  String get accountSignOutBody => '會喺呢部手機移除登入資料，並撤銷呢部手機嘅存取權。';

  @override
  String get accountSignOutNotRevoked =>
      '已經喺呢部手機登出，但連唔到伺服器，撤銷唔到存取權。你可以去帳戶管理頁刪除叫「DPIP」嘅 Token。';

  @override
  String get accountErrorNetwork => '連唔到登入伺服器，請檢查網絡再試一次。';

  @override
  String get accountErrorServer => '登入伺服器有問題，請稍後再試。';

  @override
  String get accountErrorRejected => '登入未完成，請再試一次。';

  @override
  String get accountErrorTooManyTokens =>
      '呢個帳戶嘅 API Token 數量已經到上限。請去帳戶管理頁刪除唔用嘅 Token，再登入一次。';

  @override
  String get accountErrorNoBrowser => '打唔開瀏覽器。';

  @override
  String get accountErrorStorage => '呢部手機儲存唔到登入資料（安全儲存失敗），所以未登入。';

  @override
  String get accountErrorExpired => '登入已經失效，請重新登入。';

  @override
  String get mapEventNoArea => '呢則事件冇可標示嘅範圍';

  @override
  String get mapEventAreaFailed => '載入唔到事件範圍';

  @override
  String yearReviewTitle(int year) {
    return '你嘅 $year 年度回顧';
  }

  @override
  String get yearReviewBannerSubtitle => '睇吓呢一年你同 DPIP 一齊行過嘅路';

  @override
  String get yearReviewClose => '閂';

  @override
  String yearReviewIntroHeadline(int year) {
    return '你嘅 $year 年度回顧';
  }

  @override
  String get yearReviewIntroBody => '呢一年，DPIP 陪住你睇實每次地震同天氣變化。';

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
  String get yearReviewUsageTopScreen => '最常睇嘅畫面';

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
  String get yearReviewQuakesEmpty => '設定所在地之後就可以睇';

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
  String get yearReviewPlacesTopTitle => '待最耐嘅地方';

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
  String get yearReviewWeatherWettest => '最大時雨量（mm）';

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
    return '呢張圖會畫出你 $month 月行過嘅大概路線（準確到約 1 公里），睇到嘅人可能估到你成日去邊。';
  }

  @override
  String get yearReviewPictureFailed => '整唔到分享圖，請再試一次。';

  @override
  String get yearReviewPictureSummaryCaption => '一張圖睇晒成年';

  @override
  String get yearReviewPictureUsageCaption => '你通常幾點開 DPIP';

  @override
  String get yearReviewPicturePlacesCaption => '喺地圖點亮去過嘅鄉鎮市區';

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
