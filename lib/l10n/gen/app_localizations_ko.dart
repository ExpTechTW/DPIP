// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '$lat°N';
  }

  @override
  String get onboardingSkipBody =>
      '위치 및 알림 권한이 없으면 DPIP가 주변의 지진과 재난을 실시간으로 알려드릴 수 없습니다. 나중에 설정에서 권한을 허용할 수 있습니다.';

  @override
  String get rainInterval24h => '24시간';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return '$minutes분 후에 강한 비가 그칠 것으로 예상돼요';
  }

  @override
  String get mapTimelineObserved => '관측';

  @override
  String get mapTimelineScrubPaused =>
      '너무 빠르게 이동하여 프레임 업데이트가 일시 중지되었습니다. 속도를 늦추면 다시 시작됩니다.';

  @override
  String get regionSelectTitle => '지역 선택';

  @override
  String get skyTimeNoon => '정오';

  @override
  String get radarCountyOutlineSubtitle => '레이더 에코 아래에서도 경계가 보이도록 합니다.';

  @override
  String get mapLayerSatelliteB03 => '히마와리 가시 적색(B03)';

  @override
  String get reportFilterIntensity => '진도';

  @override
  String get mapLayerLightning => '번개';

  @override
  String get restroomTypeMale => '남자 화장실';

  @override
  String get meshtasticLastReceived => '마지막 수신';

  @override
  String get reportDetailSortByCounty => '지역순 정렬';

  @override
  String get onboardingPermUnusedApp => '앱 활성 상태 유지';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android는 한동안 열지 않은 앱을 일시 중지하고 권한을 해제합니다. 그러면 재난 경보가 현재 위치로 전달되지 않습니다.';

  @override
  String get onboardingPermBackgroundExec => '백그라운드 실행';

  @override
  String get onboardingPermBackgroundExecDesc =>
      '꺼져 있으면 위치를 보고하기 위해 앱이 깨어나지 않습니다.';

  @override
  String get onboardingPermVendorPower => '제조사 배터리 설정';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand은(는) 최근에 열지 않은 앱의 백그라운드 작업을 중지합니다. 앱에서 감지하거나 변경할 수 없으므로 직접 허용해 주세요.';
  }

  @override
  String get homeRainTrendScattered => '약한 비가 올 수 있어요';

  @override
  String get meshtasticUptime => '가동 시간';

  @override
  String get weatherRankingTempExtremes => '기온 극값';

  @override
  String get themeLight => '라이트';

  @override
  String get mapTerrainReliefHint => '기본 지도에 지형 음영 표시';

  @override
  String get meshtasticEmptyMessage => '(빈 메시지)';

  @override
  String get moreSectionRegion => '지역';

  @override
  String get mapLayerSatellite => '히마와리 적외(B13)';

  @override
  String get aedHoursSaturday => '토요일 운영시간';

  @override
  String get moonPhaseNew => '신월';

  @override
  String get notifySectionEew => '지진 조기경보';

  @override
  String get mapResetNorth => '북쪽으로 되돌리기';

  @override
  String get rainInterval2d => '2일';

  @override
  String get mapTownLabelsHint => '확대하면 읍면동 이름 표시';

  @override
  String get commonCancel => '취소';

  @override
  String get notifyOptTsunamiWarning => '지진해일 경보만';

  @override
  String get mapLayerSatelliteBtdFog => '히마와리 야간 안개';

  @override
  String get moreSectionAdvanced => '고급';

  @override
  String get moreSectionMesh => '메시 네트워크';

  @override
  String get weatherRankingExtremeRange => '일교차';

  @override
  String get permissionsTitle => '권한 확인';

  @override
  String get permissionsAttention => '권한을 확인해야 합니다';

  @override
  String get permissionsBody =>
      'DPIP가 제때 알리려면 이 권한들이 필요합니다. 알림이 오지 않는 이유는 대개 이 중 하나가 꺼져 있기 때문입니다.';

  @override
  String get notifySettingsMenu => '알림 설정';

  @override
  String mapAppDefault(String app) {
    return '$app (기본)';
  }

  @override
  String get trendRange24h => '24시간';

  @override
  String get mapLayerStyleJmaTooltip => '그레이스케일 바탕에 −40 °C 이하를 채색, 운정 고도 강조';

  @override
  String get mapLayerRain => '강수량';

  @override
  String get mapLayerQpesums => '1시간 강수 예보';

  @override
  String get mapOverlaySectionMap => '지도';

  @override
  String get mapTerrainRelief => '지형 입체감';

  @override
  String get mapLegendCollapse => '범례 숨기기';

  @override
  String get updateAvailableTitle => '새 버전';

  @override
  String updateAvailableBody(String version) {
    return '버전 $version 이(가) 나왔습니다.';
  }

  @override
  String get updateAvailableStoreBody => '스토어에서 새 업데이트를 사용할 수 있습니다.';

  @override
  String get updateSkip => '이번은 건너뛰기';

  @override
  String get updateViewChangelog => '변경 내용 보기';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play 스토어';

  @override
  String get updateDownload => '다운로드';

  @override
  String get updateNow => '지금 업데이트';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '$from에서 $to(으)로';
  }

  @override
  String get changelogShowSnapshots => '스냅샷 표시';

  @override
  String get changelogTitle => '변경 로그';

  @override
  String get reportFilterOrderDesc => '내림차순';

  @override
  String get meshtasticExcludeMqttSubtitle => '인터넷으로 연결된 노드(무선으로는 수신되지 않음)';

  @override
  String get reportFilterIntensityInfoTitle => '진도 신제·구제';

  @override
  String get mapLayerTyphoon => '태풍';

  @override
  String get radarOverlayMenuTooltip => '레이더 레이어 옵션';

  @override
  String get meshtasticNodes => '노드';

  @override
  String get meshtasticSend => '보내기';

  @override
  String get typhoonOverlayStormL7Tooltip => '레벨 7 바람장 + 평균 반경(보라색)';

  @override
  String get aedType => '유형';

  @override
  String get termsOfService => '서비스 약관';

  @override
  String get typhoonLegendCircle25 => '폭풍권 (10급)';

  @override
  String get sponsorTitle => 'DPIP 후원하기';

  @override
  String get mapNavSatellite => '위성';

  @override
  String homeRainTrendUpdated(String time) {
    return '업데이트 $time';
  }

  @override
  String get onboardingNext => '다음';

  @override
  String get weatherRankingMergeTown => '향진';

  @override
  String get mapLayerMonitor => '실시간 지진 모니터';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP 공식 Threads';

  @override
  String get moreInstagram => 'DPIP 공식 Instagram';

  @override
  String get moreFacebook => 'DPIP 공식 Facebook 페이지';

  @override
  String get sponsorSubscriptions => '구독';

  @override
  String typhoonValueLon(String lon) {
    return '$lon°E';
  }

  @override
  String get skyTime => '하늘 시각';

  @override
  String get weatherModeCloudy => '구름 많음';

  @override
  String get skyTimeDusk => '땅거미';

  @override
  String get meshtasticFirmware => '펌웨어';

  @override
  String get reportFilterDateEndNote => '종료일: 당일 24:00（타이베이）';

  @override
  String get reportFilterSortMagnitude => '규모';

  @override
  String get meshtasticSilent => '무음';

  @override
  String get mapLayerCategoryEarthquake => '지진과 쓰나미';

  @override
  String get mapLayerSatelliteB12 => '히마와리 오존(B12)';

  @override
  String get restroomCategoryOther => '기타';

  @override
  String homeForecastHighLow(String high, String low) {
    return '최고 $high°C · 최저 $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => '설정 열기';

  @override
  String get mapLegendExpand => '범례';

  @override
  String get monitorIntensityRanking => '지역별 진도 순위';

  @override
  String get eewNone => '현재 지진 조기경보가 없습니다';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => '지진해일 주의보 및 경보';

  @override
  String get meshtasticLayerOptions => '노드 옵션';

  @override
  String get onboardingAgreeContinue => '동의하고 계속';

  @override
  String get commonRetry => '다시 시도';

  @override
  String get meshtasticNodeId => '노드 ID';

  @override
  String reportDetailNumbered(String number) {
    return '번호 $number 유의미 유감지진';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => '평균 반경 포함';

  @override
  String get disasterMapOverlayRestroomTooltip => '공중화장실 표시';

  @override
  String get weatherRankingTitle => '관측 순위';

  @override
  String get homeRainTrendHeavySustained => '앞으로 1시간 동안 강한 비가 이어질 거예요';

  @override
  String get notifySectionTsunami => '지진해일';

  @override
  String get restroomCategoryPark => '공원';

  @override
  String get moreLinkOpenFailed => '링크를 열 수 없습니다';

  @override
  String get themeDark => '다크';

  @override
  String get sponsorRestore => '구매 복원';

  @override
  String get meshtasticChannelWorking => 'DPIP 채널 설정 중…';

  @override
  String get meshtasticRegionSwitch => 'TW 지역으로 전환';

  @override
  String get meshtasticTraffic => '트래픽';

  @override
  String get mapLayerStyleBdTooltip => 'Dvorak BD 커브——열대저기압 강도 분석용 계단 그레이스케일';

  @override
  String get disasterMapOverlayAedTooltip => 'AED 위치 표시';

  @override
  String get mapLayerHumidity => '습도';

  @override
  String get mapLayerSatelliteTransparentNight => '야간 = 투명,배경 지도 표시';

  @override
  String get meshtasticScanning => '스캔 중…';

  @override
  String regionSelectFull(int max) {
    return '최대 $max개 지역까지 저장할 수 있습니다';
  }

  @override
  String get meshtasticNewMessages => '새 메시지';

  @override
  String get meshtasticBatteryHistory => '배터리 기록';

  @override
  String get meshtasticStatAvg => '평균';

  @override
  String get meshtasticStatPeak => '최고';

  @override
  String get meshtasticStatDrain => '소모';

  @override
  String get meshtasticStatEta => '예상 지속';

  @override
  String get meshtasticStatFull => '완충까지';

  @override
  String get meshtasticStatTrend => '추세';

  @override
  String get meshtasticStatCharging => '충전 중';

  @override
  String get meshtasticStatStable => '안정';

  @override
  String get meshtasticNodesTotal => '알려짐';

  @override
  String get meshtasticNodesOnline => '온라인';

  @override
  String get meshtasticRx => '수신';

  @override
  String get meshtasticTx => '송신';

  @override
  String get meshtasticNodesHistory => '노드 수 기록';

  @override
  String get meshtasticTrafficHistory => '트래픽 기록';

  @override
  String meshtasticEtaHours(int n) {
    return '약 $n시간';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '약 $n일';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'ExpTech 공식 웹사이트';

  @override
  String get navMore => '더보기';

  @override
  String get meshtasticDpipChannel => 'DPIP 채널';

  @override
  String get disasterMapOverlaySectionLayers => '레이어';

  @override
  String get mapLayerSatelliteB05 => '히마와리 근적외(B05)';

  @override
  String get typhoonLabelNe => 'NE';

  @override
  String get meshtasticCopied => '메시지를 복사했습니다';

  @override
  String get reportListEmpty => '지진 보고서가 없습니다';

  @override
  String get reportListEnd => '마지막입니다';

  @override
  String get mapLayerSatelliteTruecolor => '히마와리 트루컬러';

  @override
  String get typhoonOverlaySectionExtra => '오버레이';

  @override
  String get eewSWave => 'S파';

  @override
  String get meshtasticBusyTitle => '다른 앱이 이 무전기를 사용 중입니다';

  @override
  String get restroomCategoryCultural => '문화·여가 시설';

  @override
  String get typhoonLabelWind => '중심 부근 최대 지속 풍속';

  @override
  String get radarGlobalOutlineHint => '각국 국경선';

  @override
  String get notifyEvacuation => '재난 정보';

  @override
  String get typhoonLegendCircle15 => '강풍권 (7급)';

  @override
  String get dataSectionAstronomy => '천문';

  @override
  String get homeRainTrendLightSustained => '앞으로 1시간 동안 약한 비가 이어질 거예요';

  @override
  String get commonError => '문제가 발생했습니다';

  @override
  String get moonPhaseWaningCrescent => '그믐달';

  @override
  String get meshtasticPower => '전원';

  @override
  String get mapTimelineNow => '현재';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => '보고서 페이지';

  @override
  String get trendRange7d => '7일';

  @override
  String typhoonWarningAreas(String areas) {
    return '대상 지역: $areas';
  }

  @override
  String get rainIntervalSection => '집계 시간';

  @override
  String get notifyTitle => '알림';

  @override
  String get meshtasticTxPower => 'TX 전력';

  @override
  String get restroomCategoryLabel => '구분';

  @override
  String get sponsorRestoring => '구매를 복원하는 중…';

  @override
  String get sponsorIntro =>
      'DPIP는 실시간 재난 예방 정보를 제공하는 데 전념하며, 광고나 다른 수익 모델이 없습니다. 여러분의 후원은 서버 운영과 지속적인 개발에 도움이 됩니다.';

  @override
  String get typhoonLabelStormAvg => '보퍼트 10 풍속 평균 반경';

  @override
  String get restroomCategoryCommercial => '상업·영업 시설';

  @override
  String get aedRegion => '지역';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return '$minutes분 후에 비가 그칠 것으로 예상돼요';
  }

  @override
  String get reportDetailInfo => '상세 정보';

  @override
  String get mapNavWind => '풍향';

  @override
  String get windForecastOverlayMenuTooltip => '바람 예보 레이어 옵션';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute분';
  }

  @override
  String get rainInterval6h => '6시간';

  @override
  String get restroomTypeUnspecified => '미설정';

  @override
  String get typhoonOverlayProbabilityHint => '예상 이동 경로를 숨깁니다';

  @override
  String get mapLayerSatelliteGlobalOutline => '국경선';

  @override
  String get mapNavTemperature => '온도';

  @override
  String get typhoonLegendForecastPoint => '예보 지점';

  @override
  String get reportListYesterday => '어제';

  @override
  String get moreSectionLinks => '링크';

  @override
  String get feedOffline => '연결이 끊어졌습니다';

  @override
  String freshnessSavedCopy(String age) {
    return '연결할 수 없음 · $age 전 데이터 표시 중';
  }

  @override
  String get freshnessSavedCopyUnknownAge => '연결할 수 없음 · 저장된 데이터 표시 중';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count분',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count시간',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count일',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => '재생 중';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '표시';

  @override
  String get rainInterval3d => '3일';

  @override
  String get defaultMapLayerSubtitle =>
      '지도 탭을 열 때 표시할 레이어입니다. 하단 탐색 아이콘과 라벨도 함께 바뀝니다.';

  @override
  String get aedDescription => '비고';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '태풍 정보 시간과 가장 가까운 레이더 에코';

  @override
  String get onboardingPermLocationDesc => '현재 위치에 맞춰 경보를 전달합니다.';

  @override
  String get mapLayerSatelliteB16 => '히마와리 이산화탄소(B16)';

  @override
  String get homeActiveEventsEmpty => '발효 중인 이벤트가 없습니다';

  @override
  String get typhoonLabelPosition => '중심 위치';

  @override
  String get weatherRankingBy => '정렬';

  @override
  String get typhoonIntensityMild => '약한 태풍';

  @override
  String get windForecastGlobalOutlineHint => '각국 국경선';

  @override
  String get rainInterval1h => '1시간';

  @override
  String get eewLocalIntensity => '현재 위치 예상';

  @override
  String get mapLayerRadar => '레이더 합성 에코';

  @override
  String get restroomCategoryReligious => '종교·의례 시설';

  @override
  String get meshtasticRole => '역할';

  @override
  String get mapLayerSatelliteCloudCloudy => '구름';

  @override
  String get skyTimeSunrise => '일출';

  @override
  String get meshtasticJumpToLatest => '최신으로 이동';

  @override
  String get meshtasticNoMessages => '아직 메시지가 없습니다';

  @override
  String get onboardingPermNotifyDesc => '지진, 날씨, 재해가 발생하는 즉시 경보를 전달합니다.';

  @override
  String get radarTownOutline => '읍·면·동 경계';

  @override
  String get mapLayerStyleSection => '색상 스타일';

  @override
  String get disasterMapOverlayMenuTooltip => '방재 지도 레이어';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => '최근 수신됨';

  @override
  String get typhoonLabelSw => 'SW';

  @override
  String typhoonForecastLead(String hours) {
    return 'Forecast +$hours h';
  }

  @override
  String get changelogTypeStable => '정식';

  @override
  String get mapLayerSatelliteTransparentClear => '맑음 = 투명,배경 지도 표시';

  @override
  String get mapOverlaySectionReference => '참조 레이어';

  @override
  String get mapLayerSatelliteB02 => '히마와리 가시 녹색(B02)';

  @override
  String get weatherRankingEmpty => '정렬할 관측이 없습니다';

  @override
  String get notifySectionOther => '기타';

  @override
  String get weatherRankingCurrent => '현재';

  @override
  String get weatherRankingLatest => '최신';

  @override
  String get weatherRankingPickTime => '자료 시각 선택';

  @override
  String get weatherRankingRainMissingAt => '이 시각의 강수 자료가 없습니다';

  @override
  String weatherRankingMeta(String time, int count) {
    return '자료 시각: $time\n관측점 $count';
  }

  @override
  String get onboardingTermsAgree => '서비스 약관을 읽었으며 이에 동의합니다';

  @override
  String get mapLayerSatelliteTransparentNoVegetation => '< 0.1 = 투명(식생 없음)';

  @override
  String get notifyOptLocalIntensity4 => '현재 위치 진도 4 이상';

  @override
  String get eewArrived => '도달';

  @override
  String get meshtasticNoDevices => 'Meshtastic 기기를 찾을 수 없습니다';

  @override
  String get mapLayerCategoryLife => '생활';

  @override
  String get reportFilterSortIntensity => '진도';

  @override
  String get meshtasticStateDisconnected => '연결 해제됨';

  @override
  String get typhoonIntensityIntense => '강한 태풍';

  @override
  String get mapLayerOrderTitle => '레이어 순서';

  @override
  String get mapLayerShow => '레이어 표시';

  @override
  String get mapLayerHide => '레이어 숨기기';

  @override
  String get mapLayerShowAll => '전체 표시';

  @override
  String get mapLayerHideAll => '전체 숨기기';

  @override
  String get dpmYes => '예';

  @override
  String get meshtasticNoHistory => '아직 기록이 부족합니다';

  @override
  String get reportDetailLocalIntensityUnavailable => '진도 정보 없음';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => '깊이';

  @override
  String get onboardingScrollHint => '계속하려면 아래로 스크롤하세요';

  @override
  String get mapNavQpesums => '예보';

  @override
  String get notifyAdvisory => '기상 특보';

  @override
  String get reportFilterReset => '초기화';

  @override
  String get mapLayerSatelliteMndwi => '히마와리 MNDWI';

  @override
  String get typhoonOverlaySectionStorm => '폭풍 바람';

  @override
  String get moonPhaseFull => '보름달';

  @override
  String meshtasticBinaryPayload(String size) {
    return '바이너리 데이터 · $size';
  }

  @override
  String get moonPhaseWaningGibbous => '하현망월';

  @override
  String get replayEewWaiting => '이 시점의 속보가 아직 없습니다';

  @override
  String get replayEewRetrying => '속보 데이터를 불러오지 못했습니다. 다시 시도 중';

  @override
  String get replayEewUnavailable => '속보 데이터를 일시적으로 가져올 수 없습니다';

  @override
  String get replayEewNone => '이 재생에서 속보를 찾지 못했습니다';

  @override
  String get replayEewNoneDetail => '이벤트의 시작·중간·끝을 샘플링했습니다';

  @override
  String get reportFilterIntensityInfoModernTitle => '신제(2020년 이후)';

  @override
  String typhoonDataTime(String time) {
    return '자료 시간\n$time';
  }

  @override
  String get restroomTypeAccessible => '장애인 화장실';

  @override
  String get moreSectionAbout => '정보';

  @override
  String get meshtasticSelectDevice => '무전기 선택';

  @override
  String get onboardingIntroBody =>
      'DPIP는 여러분과 함께하는 방재 파트너입니다. 지진 조기경보, 지진 보고, 날씨, 각종 재해 정보를 통합하여 중요한 순간에 실시간으로 알려드립니다.\n\n• 지진: 지진 조기경보, 진도 속보, 상세 지진 보고\n• 날씨: 뇌우 실시간 메시지, 기상 특보\n• 지진해일 및 재난 정보\n\n다음으로, 서비스 약관을 확인하고 DPIP가 실시간으로 여러분을 보호할 수 있도록 몇 가지 권한을 허용해 주시기 바랍니다.';

  @override
  String get shelterCapacityLabel => '수용 인원';

  @override
  String get reportShareTitle => '지진 공유 이미지';

  @override
  String get reportSharePreview => '지진 이미지 미리보기';

  @override
  String get reportSharePreviewUpdating => '이미지 미리보기 업데이트 중';

  @override
  String get reportShareFormat => '형식';

  @override
  String get reportShareStoryFormat => '스토리';

  @override
  String get reportSharePostFormat => 'SNS 게시물';

  @override
  String get reportShareLandscapeFormat => '가로 이미지';

  @override
  String get reportShareMapMode => '지도';

  @override
  String get reportShareTheme => '화면 모드';

  @override
  String get reportShareFollowApp => '앱 설정 따르기';

  @override
  String get reportShareNoMap => '지도 없음';

  @override
  String get reportShareCluster => '군집';

  @override
  String get reportShareStations => '관측소';

  @override
  String get reportShareTowns => '읍면';

  @override
  String get reportDetailImageSaveSettingsRequired =>
      '설정에서 사진 접근을 허용한 뒤 다시 저장해 주세요.';

  @override
  String get reportDetailImageSaveRestricted => '이 기기에서는 사진 접근이 제한되어 있습니다.';

  @override
  String get reportDetailImageSaveUnavailable => '이 기기에서는 사진에 저장할 수 없습니다.';

  @override
  String get reportShareInstagram => 'Instagram 스토리';

  @override
  String get reportShareInstagramAccessibility => 'Instagram 스토리에 공유';

  @override
  String get reportShareInstagramUnavailable =>
      '이 기기에서는 현재 Instagram 스토리를 사용할 수 없습니다.';

  @override
  String get reportShareInstagramOpened =>
      'Instagram을 열었습니다. 스토리 편집기에서 이미지를 확인하세요.';

  @override
  String get reportShareInstagramLaunchFailed =>
      'Instagram 스토리를 열 수 없습니다. 다시 시도해 주세요.';

  @override
  String get reportShareOtherMethods => '다른 공유 방법';

  @override
  String get reportShareExporting => '이미지 내보내는 중';

  @override
  String get reportShareSend => '공유';

  @override
  String get reportShareCopy => '복사';

  @override
  String get reportShareSave => '저장';

  @override
  String get reportShareCopied => '이미지를 복사했습니다';

  @override
  String get reportShareCopyFailed => '이미지를 복사할 수 없습니다';

  @override
  String get reportShareUnsupportedLanguage =>
      '지진 공유 이미지는 현재 중국어 번체(대만)만 지원합니다.';

  @override
  String get reportShareUnsupportedReport =>
      '확인된 데이터가 부족하여 이 지진 보고서의 공유 이미지를 만들 수 없습니다.';

  @override
  String get reportShareRendererUnavailable =>
      '이 버전에서는 네이티브 이미지 라이브러리를 불러올 수 없습니다.';

  @override
  String get reportShareRendererIncompatible => '네이티브 렌더러에서 이 형식을 지원하지 않습니다.';

  @override
  String get reportShareCoverageTitle => '지도 지원 범위 밖';

  @override
  String get reportShareCoverageMessage =>
      '이 지진 보고서의 지도 범위는 현재 지원 영역을 벗어납니다. 정보 카드로 지진 정보를 공유할 수 있습니다.';

  @override
  String get reportShareSwitchToInformationCard => '4:5 정보 카드로 전환';

  @override
  String get reportShareTimeout => '이미지를 만드는 시간이 초과되었습니다. 다시 시도해 주세요.';

  @override
  String get reportShareRenderFailed => '지진 공유 이미지를 만들 수 없습니다. 다시 시도해 주세요.';

  @override
  String get reportShareExportFailed => '시스템 공유 화면을 열 수 없습니다. 다시 시도해 주세요.';

  @override
  String get reportDetailImage => '지진 보고서 이미지';

  @override
  String get reportDetailIntensityMap => '등진도선도';

  @override
  String get reportDetailPgaMap => '최대 지반 가속도 지도';

  @override
  String get reportDetailPgvMap => '최대 지반 속도 지도';

  @override
  String get reportDetailIntensityMapUnavailable => '등진도선도가 아직 제공되지 않았습니다';

  @override
  String get reportDetailPgaMapUnavailable => '최대 지반 가속도 지도가 아직 제공되지 않았습니다';

  @override
  String get reportDetailPgvMapUnavailable => '최대 지반 속도 지도가 아직 제공되지 않았습니다';

  @override
  String get reportDetailImageLoadFailed => '이미지를 불러오지 못했습니다. 다시 시도해 주세요.';

  @override
  String get reportDetailImageRetry => '다시 시도';

  @override
  String get meshtasticStateConfiguring => '구성 중…';

  @override
  String get typhoonLabelGaleAvg => '보퍼트 7 풍속 평균 반경';

  @override
  String get onboardingPermNotify => '알림';

  @override
  String get meshtasticClearMessages => '메시지 지우기';

  @override
  String get meshtasticNotifyMessages => '새 메시지 알림';

  @override
  String get defaultMapLayerSettings => '지도 기본 레이어';

  @override
  String get mapRecenterTaiwanTitle => '대만 중앙 맞춤';

  @override
  String get mapRecenterTaiwanSubtitle => '지도를 열 때마다 대만 전체를 다시 보여 줍니다';

  @override
  String get eewSourceSettings => '지진 조기경보 출처';

  @override
  String get eewSourceSubtitle => '표시할 지진 조기경보 발표 기관을 선택하세요.';

  @override
  String get eewSourceAll => '모든 출처';

  @override
  String get eewSourceAllDescription => '모든 발표 기관의 지진 조기경보를 표시합니다.';

  @override
  String get eewSourceCwaOnly => '중앙기상서만';

  @override
  String get eewSourceCwaOnlyDescription =>
      '대만 중앙기상서(CWA)가 발표한 지진 조기경보만 표시합니다.';

  @override
  String get moreSectionNotify => '알림';

  @override
  String get notifyUnavailable => '푸시 알림이 아직 준비되지 않았습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get mapLayerOrderReset => '기본 순서로 재설정';

  @override
  String get weatherRankingMergeCounty => '현시';

  @override
  String get moreSectionApp => '앱 다운로드';

  @override
  String get moreSectionBeta => '테스트 버전';

  @override
  String get moreAndroidBeta => 'Android 테스트 버전';

  @override
  String get moreTestFlight => 'iOS 테스트 버전 (TestFlight)';

  @override
  String get moreSectionPartners => '파트너';

  @override
  String get morePartnersNote =>
      '파트너십 순서대로 표시됩니다. 재난 예방에 기여한 개인과 기업에 감사드립니다. 그들의 기여 더봉에 DPIP가 가능했습니다.';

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
      '진도는 0–7만 있으며 5약/5강/6약/6강 구분이 없습니다.';

  @override
  String get mapLayerSatelliteSst => '히마와리 해수면 온도';

  @override
  String get qpesumsOverlayMenuTooltip => '정량 강수 예보 레이어 옵션';

  @override
  String get mapTimelineFuture => '미래';

  @override
  String get typhoonLegendCircleAvg => '평균 반경';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth km';
  }

  @override
  String get typhoonLabelSe => 'SE';

  @override
  String get radarTownOutlineHint => '더 세밀한 구획';

  @override
  String eewCountdown(int seconds) {
    return '$seconds초';
  }

  @override
  String get typhoonLabelGust => '최대 돌풍';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => '이용약관';

  @override
  String get restroomTypeGenderNeutral => '성중립 화장실';

  @override
  String get notifyThunderstorm => '뇌우 알림';

  @override
  String get skyTimeGolden => '골든아워';

  @override
  String get moonAge => '월령';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => '지역을 선택하면 예보를 볼 수 있습니다';

  @override
  String get mapLayers => '레이어';

  @override
  String get mapImmersive => '몰입형 지도';

  @override
  String get mapImmersiveExit => '몰입 모드 종료';

  @override
  String get meshtasticHardware => '하드웨어';

  @override
  String get languageSettings => '언어';

  @override
  String get language => '언어';

  @override
  String homeForecastFeelsLike(String temp) {
    return '체감 $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => '정보 시간에 맞춤';

  @override
  String get skyTimeDawn => '여명';

  @override
  String get skyTimeAfternoon => '오후';

  @override
  String get meshtasticLastHeard => '마지막 수신';

  @override
  String get typhoonWarningTitle => '태풍 경보';

  @override
  String get moreSourceCode => '소스 코드';

  @override
  String get mapLayerCategoryWeather => '기상 관측';

  @override
  String get mapLayerSatelliteB09 => '히마와리 중층 수증기(B09)';

  @override
  String get windForecastTownOutlineHint => '더 촘촘한 망';

  @override
  String get mapLayerSatelliteCloudmask => '히마와리 구름 마스크';

  @override
  String get mapAppCopyCoordinates => '좌표 복사';

  @override
  String get reportFilterIntensityInfoIntro =>
      '기상서는 2020년 1월 1일(타이베이 시간)부터 신제 진도를 사용합니다.';

  @override
  String get mapNavEarthquake => '지진';

  @override
  String get restroomGradeAverage => '보통';

  @override
  String get mapLayerSatelliteBtdCo2 => '히마와리 권운/운고';

  @override
  String get onboardingPermBackgroundDesc =>
      '“항상 허용”을 선택하면 앱이 종료된 상태에서도 위치 맞춤 경보를 받을 수 있습니다.';

  @override
  String get mapTimelineForecast => '예보';

  @override
  String get restroomTypeLabel => '유형';

  @override
  String get navEarthquake => '지진';

  @override
  String get typhoonOverlayStormL10Tooltip => '레벨 10 바람장 + 평균 반경(노란색)';

  @override
  String get moonPhaseWaxingGibbous => '상현망월';

  @override
  String get reportDetailTitle => '지진 보고서';

  @override
  String get moreTremReport => 'TREM 탐지 보고';

  @override
  String weatherDataTime(String station, String time) {
    return '$station · 데이터 시간 $time';
  }

  @override
  String get meshtasticNoNodes => '아직 노드가 감지되지 않았습니다';

  @override
  String get meshtasticViaMqtt => 'MQTT 경유(인터넷)';

  @override
  String get radarCountyOutline => '시·군 경계';

  @override
  String get commonClose => '닫기';

  @override
  String get restroomGradeLabel => '등급';

  @override
  String get rainIntervalNow => '오늘';

  @override
  String get changelogCurrentVersion => '현재';

  @override
  String get typhoonLabelPressure => '중심 기압';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '확대 시 예상 지점 상세 카드 표시';

  @override
  String get aedOpenRemark => '운영시간 비고';

  @override
  String get onboardingPermsBody =>
      '재해가 발생하는 즉시 알려드릴 수 있도록 다음 권한을 허용해 주세요. 시스템 설정에서 언제든지 변경할 수 있습니다.';

  @override
  String get typhoonOverlaySectionWeather => '날씨 배경';

  @override
  String get notifyOptWeatherLocal => '현재 위치만';

  @override
  String get mapNavRain => '강우';

  @override
  String get moonDays => '일';

  @override
  String mapLegendUnit(String unit) {
    return '단위: $unit';
  }

  @override
  String get weatherModeClear => '맑음';

  @override
  String get meshtasticRadio => '무전기';

  @override
  String get commonEmpty => '표시할 내용이 없습니다';

  @override
  String get mapLayerSatelliteB01 => '히마와리 가시 청색(B01)';

  @override
  String get meshtasticExternalPower => '외부 전원';

  @override
  String get moonPhaseLastQuarter => '하현';

  @override
  String get reportFilterOrderAsc => '오름차순';

  @override
  String get reportFilterApply => '적용';

  @override
  String get reportDetailImageUnavailable => '보고서 이미지가 아직 없습니다';

  @override
  String get reportDetailImageSave => '이미지 저장';

  @override
  String get reportDetailImageSaved => '사진에 저장했습니다';

  @override
  String get reportDetailImageSaveFailed => '이미지를 저장하지 못했습니다';

  @override
  String get reportDetailImageSavePermissionDenied => '사진 접근을 허용하면 저장할 수 있습니다';

  @override
  String get reportDetailReplay => '다시 보기';

  @override
  String get mapLayerRestroom => '공중화장실';

  @override
  String get restroomCategoryWelfare => '사회복지 기관·집회 시설';

  @override
  String get restroomGradeExcellent => '최우수';

  @override
  String get meshtasticLastSent => '마지막 전송';

  @override
  String get meshtasticName => '이름';

  @override
  String get meshtasticScan => '스캔';

  @override
  String get mapLayerCategoryForecast => '수치 예보';

  @override
  String get meshtasticChannelFailed => 'DPIP 채널을 설정하지 못했습니다';

  @override
  String get themeSystem => '시스템';

  @override
  String get mapLayerSatelliteNdvi => '히마와리 NDVI';

  @override
  String get typhoonLegendForecast => '예보 경로';

  @override
  String typhoonValueHpa(String n) {
    return '$n hPa';
  }

  @override
  String get weatherPrecipitation => '강수량';

  @override
  String get moonNextFullMoon => '다음 보름달';

  @override
  String get dpmSheetEmpty => '지도에서 마커를 눌러 상세 보기';

  @override
  String get onboardingSkipLeave => '그래도 건너뛰기';

  @override
  String get aedPlaceDesc => '설치 위치';

  @override
  String get onboardingSkipTitle => '권한이 허용되지 않았습니다';

  @override
  String get restroomTypeFamily => '가족 화장실';

  @override
  String typhoonValueKm(String n) {
    return '$n km';
  }

  @override
  String get onboardingPermBattery => '배터리 최적화 제외';

  @override
  String get typhoonLabelNw => 'NW';

  @override
  String get moonPhaseWaxingCrescent => '초승달';

  @override
  String get restroomCategoryLeisure => '휴양·오락 시설';

  @override
  String get mapLayerTemperature => '기온';

  @override
  String get aedCategory => '분류';

  @override
  String get meshtasticChannels => '채널';

  @override
  String get monitorSpectrogramHint => '지진인가요? 스펙트로그램으로 확인';

  @override
  String get monitorWaiting => '데이터 대기 중…';

  @override
  String get typhoonOverlayForecastCallouts => '예상 도구 설명';

  @override
  String get reportDetailEpicenter => '진앙 좌표';

  @override
  String get meshtasticVoltage => '전압';

  @override
  String get mapLayerMeshtasticSubtitle => '무전기로 들은 LoRa 메시 노드';

  @override
  String get mapLayerWind => '바람';

  @override
  String get reportDetailMagnitude => '지진 규모';

  @override
  String get reportDetailAreaIntensity => '지역별 진도';

  @override
  String get rainInterval12h => '12시간';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => '강진 감시기';

  @override
  String get onboardingStart => '시작하기';

  @override
  String sponsorPerMonth(String price) {
    return '$price / 월';
  }

  @override
  String get mapLayerPressure => '기압';

  @override
  String get mapLayerSatelliteB04 => '히마와리 근적외(B04)';

  @override
  String get mapLayerSatelliteTransparentZero => '차이 0 = 투명(신호 없음)';

  @override
  String get shelterIndoorLabel => '실내 수용';

  @override
  String get notifyOptOff => '끄기';

  @override
  String get reportFilterSortTime => '시간';

  @override
  String get mapLayerSatelliteCloudProbablyClear => '아마 맑음';

  @override
  String get weatherModeThunderstorm => '뇌우';

  @override
  String get homeViewOnMap => '지도에서 보기';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '구제(2020년 이전)';

  @override
  String get typhoonLabelSpeed => '이동 속도';

  @override
  String mapAppOpenFailed(String app) {
    return '$app을(를) 열 수 없습니다';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB 합성(JMA 레시피)';

  @override
  String get meshtasticReceived => '수신';

  @override
  String get weatherRankingExtremeLow => '오늘 최저';

  @override
  String get mapLayerSatelliteB10 => '히마와리 하층 수증기(B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => '아마 구름';

  @override
  String get mapLayerSatelliteTransparentNoWater => '≤ 0 = 투명(수역 없음)';

  @override
  String get shelterCategoryLabel => '적용 재해';

  @override
  String get meshtasticStateConnecting => '연결 중…';

  @override
  String get moonTitle => '달';

  @override
  String get weatherRankingGust => '돌풍';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => '서버 상태';

  @override
  String get notifySectionWeather => '날씨';

  @override
  String get meshtasticPreset => '모뎀 프리셋';

  @override
  String get dataSectionSeismic => '지진';

  @override
  String get changelogBodyEmpty => '이 릴리스에 대한 설명이 없습니다.';

  @override
  String get changelogOpenOnGitHub => 'GitHub에서 보기';

  @override
  String get radarGlobalOutline => '국경';

  @override
  String get notifyEew => '긴급 지진 경보';

  @override
  String get regionNationwide => '전국';

  @override
  String get regionCurrent => '현재 위치';

  @override
  String get meshtasticNotConnected => '무전기에 연결되지 않음';

  @override
  String get weatherModeSnow => '눈';

  @override
  String get mapLayerMeshtastic => 'Meshtastic 노드';

  @override
  String get moreDeveloper => '디버그 정보';

  @override
  String get mapLayerSatelliteB14 => '히마와리 장파 적외(B14)';

  @override
  String get meshtasticChannelUse => '채널 사용률';

  @override
  String get mapNavLightning => '번개';

  @override
  String get homeForecastEmpty => '예보 데이터가 없습니다';

  @override
  String get sponsorOneTime => '일회성 후원';

  @override
  String get mapLayerSatelliteBtdSplit => '히마와리 스플릿 윈도우';

  @override
  String get onboardingPermBackground => '백그라운드 위치';

  @override
  String get aedEmergencyPhone => '비상 연락처';

  @override
  String get dpmOpenInMaps => '지도에서 열기';

  @override
  String get meshtasticNotifyNodes => '새 노드 알림';

  @override
  String get onboardingPermCriticalDesc =>
      '생명을 위협하는 지진 경보가 무음 모드나 방해 금지 모드에서도 소리를 낼 수 있도록 합니다.';

  @override
  String get mapLayerSatelliteTransparentWarm => '맑음(고온부) = 투명,배경 지도 표시';

  @override
  String get meshtasticSent => '전송됨';

  @override
  String get homeForecastTitle => '24시간 예보';

  @override
  String get typhoonLegendWarningAreas => '경보 지역';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '$count개 숨김';
  }

  @override
  String get notifyOptLocalIntensity1 => '현재 위치 진도 1 이상';

  @override
  String get mapTimelinePast => '과거';

  @override
  String get restroomTypeFemale => '여자 화장실';

  @override
  String get reportListToday => '오늘';

  @override
  String get meshtasticTapNode => '노드를 탭하여 자세히 보기';

  @override
  String get commonLoading => '불러오는 중…';

  @override
  String get typhoonIntensityModerate => '중간 강도 태풍';

  @override
  String get mapLayerSatelliteAsh => '히마와리 화산재';

  @override
  String get rainInterval3h => '3시간';

  @override
  String get mapLayerCategorySatellite => '위성';

  @override
  String get meshtasticChannelReady => 'DPIP 채널 준비 완료';

  @override
  String get mapLayerSatelliteNightmicrophysics => '히마와리 야간 미세물리';

  @override
  String get typhoonIntensityTd => '열대 저기압';

  @override
  String get reportFilterDate => '날짜';

  @override
  String get sponsorRestoreUnavailable => '스토어에 연결할 수 없습니다. 나중에 다시 시도해 주세요.';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '저장된 지역이 없습니다';

  @override
  String get onboardingPermBatteryDesc =>
      'DPIP가 백그라운드에서 계속 실행되어 경보가 지연되거나 누락되지 않도록 허용합니다.';

  @override
  String get mapNavDisaster => '방재';

  @override
  String get radarScanRangeSubtitle => '레이더 4기가 실제로 관측하는 범위를 표시합니다.';

  @override
  String get aedHoursSunday => '일요일 운영시간';

  @override
  String get reportDetailOriginTime => '발생 시각';

  @override
  String get trendNoData => '추세 데이터 없음';

  @override
  String get onboardingPermLocation => '위치';

  @override
  String get moreDiscord => 'Discord 커뮤니티';

  @override
  String get mapNavPressure => '기압';

  @override
  String get mapLayerSatelliteB13 => '히마와리 적외(B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => '아직 릴리스 노트가 없습니다';

  @override
  String get reportFilterDateStartNote => '시작일: 당일 00:00（타이베이）';

  @override
  String get eewTitle => '지진 조기경보';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '$count/$max 선택됨';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => '히마와리 이산화황/구름상';

  @override
  String get meshtasticStateError => '오류';

  @override
  String get weatherModeOvercast => '흐림';

  @override
  String get reportDetailDepth => '진원 깊이';

  @override
  String get typhoonOverlayWarningTooltip => '태풍 경보 지역 강조';

  @override
  String get reportFilterDatePick => '날짜 선택';

  @override
  String get onboardingSkipStay => '돌아가기';

  @override
  String get commonFetchFailed => '데이터를 불러오지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get shelterOutdoorLabel => '실외 수용';

  @override
  String get meshtasticStateConnected => '연결됨';

  @override
  String get mapNavRadar => '레이더';

  @override
  String get mapLayerSatelliteCloudClear => '맑음';

  @override
  String eewSummary(String magnitude, String depth) {
    return '규모 $magnitude · 깊이 $depth km';
  }

  @override
  String get locationBannerPermission => '위치 권한이 꺼져 있어 지역 맞춤 경보를 받을 수 없습니다.';

  @override
  String get typhoonOverlayWeatherNoneTooltip => '레이더 또는 적외선 배경 없음';

  @override
  String get radarCountyOutlineHint => '에코 위에 표시';

  @override
  String get windForecastCountyOutlineHint => '바람장 위에 표시';

  @override
  String get homeRainTrendTitle => '향후 1시간 강수';

  @override
  String get moonPhaseFirstQuarter => '상현';

  @override
  String get mapLayerCategoryTyphoon => '태풍';

  @override
  String get meshtasticUtilization => '에어타임(24시간)';

  @override
  String get restroomTypeMixed => '남녀 공용 화장실';

  @override
  String get restroomGradeGood => '우수';

  @override
  String get notifyTsunami => '지진해일 정보';

  @override
  String get navData => '자료';

  @override
  String get mapLayerSatelliteBtdWvirw => '히마와리 오버슈팅 탑';

  @override
  String get meshtasticReadingAge => '측정 시각';

  @override
  String get mapAppCallFailed => '이 기기에서는 전화를 걸 수 없습니다';

  @override
  String get reportFilterAny => '전체';

  @override
  String get weatherRankingMergeTo => '병합';

  @override
  String get notifyIntensity => '진도 속보';

  @override
  String get rainIntervalMenu => '누적 구간';

  @override
  String get reportDetailLocalFelt => '국지적 유감지진';

  @override
  String get meshtasticDevice => '기기';

  @override
  String get onboardingGrant => '허용';

  @override
  String get weatherModeRain => '비';

  @override
  String get shelterVulnerableOkLabel => '취약계층 수용 가능';

  @override
  String get stationSheetEmpty => '관측소를 눌러 관측값 보기';

  @override
  String get typhoonLegendProbability => '내습 확률';

  @override
  String get reportFilterMagnitude => '규모';

  @override
  String get skyTimeMorning => '오전';

  @override
  String get experimentalFeatures => '실험적 기능';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count번 더 탭하면 \'실험적 기능\'에 숨겨진 옵션이 표시됩니다',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '이제 \'실험적 기능\'에 숨겨진 옵션이 표시됩니다';

  @override
  String get experimentalUnlockAlready => '\'실험적 기능\'에 숨겨진 옵션이 이미 표시되어 있습니다';

  @override
  String get onboardingTermsBody =>
      'DPIP를 사용하기 전에 다음 유의 사항을 반드시 읽어 주세요:\n\n• 모든 정보는 중앙기상청(CWA)에서 발표한 내용을 기준으로 합니다.\n\n• 네트워크, 서버, 애플리케이션, 상위 데이터 출처의 상태에 따라 정보를 받지 못할 수 있습니다. 이러한 상황을 방지하기 위해 최선을 다하고 있으나, 절대 발생하지 않는다고 보장할 수는 없습니다.\n\n• 강한 흔들림이 알림보다 먼저 귀하의 위치에 도달할 수 있습니다.\n\n• 지진 조기경보는 빠르게 계산된 결과로 상당한 오차가 있을 수 있으므로, 이를 이해하고 신중하게 사용하시기 바랍니다.\n\n• 당국이 승인하지 않은 모든 행위는 법적 위험을 수반할 수 있으니, 관련 규정을 반드시 준수해 주세요.\n\n또한 지역 맞춤형 경보를 제공하기 위해, 본 서비스는 귀하에게 어떤 경보를 보낼지 결정하기 위한 목적으로만 포그라운드 및 백그라운드에서 귀하의 대략적인 위치와 푸시 식별자를 수집하여 업로드합니다.\n\n하단의 “동의하고 계속”을 누르면 위 사항을 읽고 이해했으며 이에 동의함을 확인하는 것입니다.';

  @override
  String get reportFilterTitle => '필터';

  @override
  String get onboardingPermCritical => '중요 알림';

  @override
  String get onboardingPermUrgentAndroid => '방해 금지 모드의 중요 알림';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '각 중요 알림 채널을 확인하여 Android가 방해 금지 모드에서도 허용하도록 설정하세요. 무음, 음량 및 현재 모드 설정은 계속 적용됩니다.';

  @override
  String get permissionGuideUrgentAndroid =>
      '채널 설정에서 이 알림이 방해 금지 모드를 중단할 수 있는지 선택한 후 DPIP로 돌아오세요.';

  @override
  String get urgentNotificationBypassesDnd => '방해 금지 모드에서도 허용';

  @override
  String get urgentNotificationFollowsDnd => '방해 금지 모드 따름';

  @override
  String trendCumulativeTotal(String total) {
    return '누적 $total mm';
  }

  @override
  String get languageName => '한국어';

  @override
  String get reportListEmptyFiltered => '조건에 맞는 지진 보고서가 없습니다';

  @override
  String get meshtasticExcludeMqtt => 'MQTT 노드 숨기기';

  @override
  String get mapNavTyphoon => '태풍';

  @override
  String get weatherModeSand => '황사';

  @override
  String get notifyReport => '지진 보고';

  @override
  String get mapAppCoordinatesCopied => '좌표가 복사되었습니다';

  @override
  String get skyTimeNight => '밤';

  @override
  String get sponsorRecommended => '추천';

  @override
  String get mapLayerSatelliteB15 => '히마와리 장파 적외(B15)';

  @override
  String get weatherRankingWind => '풍속';

  @override
  String get feedStale => '데이터가 오래되었을 수 있습니다';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · 풍력 $level';
  }

  @override
  String get navHome => '홈';

  @override
  String get meshtasticRegionLabel => '지역';

  @override
  String get mapLayerSatelliteCloudtop => '히마와리 운정 온도';

  @override
  String get moonTimelineCaption => '위상';

  @override
  String get openSourceLicenses => '오픈소스 라이선스';

  @override
  String get reportFilterSortDepth => '깊이';

  @override
  String mapTimelineDataTime(String time) {
    return '데이터 시간 $time';
  }

  @override
  String get mapTimelineSemanticsLabel => '타임라인';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time, $date';
  }

  @override
  String get radarScanRange => '스캔 범위 표시';

  @override
  String get meshtasticHopLimit => '홉 제한';

  @override
  String get weatherRankingExtremeHigh => '오늘 최고';

  @override
  String get sponsorPrivacy => '개인정보 처리방침';

  @override
  String get reportDetailLocalIntensity => '내 위치의 진도';

  @override
  String get mapLayerSatelliteNaturalcolor => '히마와리 내추럴컬러';

  @override
  String get meshtasticAirtime => '에어타임(TX)';

  @override
  String shelterCapacityValue(int n) {
    return '$n 명';
  }

  @override
  String lightningLegendCc(int minutes) {
    return '구름 사이 · $minutes분 이내';
  }

  @override
  String get meshtasticSendHint => '브로드캐스트할 메시지';

  @override
  String monitorDelay(String value) {
    return '지연 $value ms';
  }

  @override
  String get dpmNo => '아니요';

  @override
  String get mapLayerSatelliteB08 => '히마와리 상층 수증기(B08)';

  @override
  String get meshtasticReconnecting => '다시 연결 중…';

  @override
  String get radarTownOutlineSubtitle => '레이더 에코 아래에서도 읍·면·동 경계가 보이도록 합니다.';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip => '태풍 정보 시간과 가장 가까운 적외선';

  @override
  String get radarScanRangeHint => '범위 밖 공백은 미관측';

  @override
  String typhoonPickerTd(String no) {
    return '열대 저기압 TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => '히마와리 수증기';

  @override
  String get regionAddButton => '지역 추가';

  @override
  String get regionSearchHint => '시·도 또는 읍·면·동 검색';

  @override
  String get regionSearchEmpty => '일치하는 지역이 없습니다';

  @override
  String get regionSearchTownHint => '읍·면·동 검색';

  @override
  String get regionSearchTownEmpty => '일치하는 읍·면·동이 없습니다';

  @override
  String get regionSearchTownsHeader => '읍·면·동';

  @override
  String get displaySettings => '화면';

  @override
  String get restroomGradePoor => '불합격';

  @override
  String get restroomCategoryTourist => '관광 지역·경치 구역';

  @override
  String get locationBannerServiceOff => '위치 서비스가 꺼져 있어 지역 맞춤 경보를 받을 수 없습니다.';

  @override
  String get mapLayerStyleTooltip => '색상 스타일';

  @override
  String lightningLegendCg(int minutes) {
    return '대지로 · $minutes분 이내';
  }

  @override
  String get skyTimeAuto => '자동';

  @override
  String get appLogs => '앱 로그';

  @override
  String get feedConnecting => '연결 중…';

  @override
  String get notifyBannerDisabled => '알림이 꺼져 있어 재난 경보를 받을 수 없습니다.';

  @override
  String get weatherHumidity => '습도';

  @override
  String typhoonValueMs(String n) {
    return '$n m/s';
  }

  @override
  String homeForecastHumidity(String value) {
    return '습도 $value%';
  }

  @override
  String get meshtasticBusyBody =>
      '먼저 다른 Meshtastic 앱에서 무전기를 연결 해제하세요. 무전기 하나를 두 앱이 함께 쓰면 서로의 메시지를 가로채 일부가 유실됩니다.';

  @override
  String get meshtasticChannelNoSlot => '빈 채널 슬롯이 없습니다 — 무전기에서 하나를 비우세요';

  @override
  String get restroomCategoryTransport => '교통';

  @override
  String get meshtasticBattery => '배터리';

  @override
  String get meshtasticDistance => '거리';

  @override
  String get meshtasticSnrTrend => '신호 추이 (SNR)';

  @override
  String get meshtasticBatteryTrend => '배터리 추이';

  @override
  String get typhoonOverlayMenuTooltip => '태풍 오버레이 옵션';

  @override
  String get mapLayerSatelliteBtdOzone => '히마와리 대류권계면';

  @override
  String meshtasticRegionMismatch(String region) {
    return '무전기 지역은 $region입니다 — DPIP는 TW가 필요합니다';
  }

  @override
  String get notifySectionEarthquake => '지진';

  @override
  String get mapLayerDisasterMap => '방재 지도';

  @override
  String get weatherModeFog => '안개';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => '기상청 적외 영상 관례：온도가 낮을수록 흰색';

  @override
  String get moreAnnouncements => '공지사항';

  @override
  String get moreTagline => '재해 정보 통합 플랫폼';

  @override
  String get moreVersionStable => '정식 버전';

  @override
  String get moreVersionNotes => '이번 업데이트';

  @override
  String get moreVersionNotesHighlightsSubtitle => '이번 버전의 변경 사항';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train 주요 내용';
  }

  @override
  String get releaseHighlightsTabNormal => '변경된 점';

  @override
  String get releaseHighlightsTabAdvanced => '기술 세부';

  @override
  String get releaseHighlightsEmpty => '아직 내용이 없습니다.';

  @override
  String get releaseHighlightsPrev => '이전';

  @override
  String get releaseHighlightsNext => '다음';

  @override
  String get releaseHighlightsDone => '완료';

  @override
  String get releaseHighlightsSeeNotes => '전체 릴리스 노트';

  @override
  String get moreVersionNotesEmpty => '이 빌드의 업데이트 내역을 찾을 수 없습니다';

  @override
  String get reportNotFound => '해당 지진 보고서를 찾을 수 없습니다';

  @override
  String get moreVersionSnapshot => '테스트 버전';

  @override
  String get mapLayerSatelliteTransparentNoData => '데이터 없음(육지) = 투명';

  @override
  String get restroomCategoryGovernment => '민원 업무 시설';

  @override
  String get typhoonLegendCurrent => '현재 중심';

  @override
  String get aedAddress => '주소';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => '베타';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '진도는 0–4, 5약, 5강, 6약, 6강, 7입니다. 필터는 신제를 따르며, 이전 지진은 목록에서 구제 표기로 표시됩니다.';

  @override
  String get typhoonOverlayWeatherNone => '없음';

  @override
  String get mapLayerStyleGray => '그레이스케일（JMA）';

  @override
  String get weatherModeAuto => '자동';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto ($mode)';
  }

  @override
  String get typhoonLabelProbCircle => '70% 확률 원';

  @override
  String get notifyOptAll => '전체 수신';

  @override
  String get displayTheme => '테마';

  @override
  String get mapLayerSatelliteB07 => '히마와리 단파 적외(B07)';

  @override
  String get typhoonLabelDirection => '이동 방향';

  @override
  String get regionManageTitle => '저장한 지역';

  @override
  String get regionSaveNote =>
      '알림은 GPS 또는 수동으로 설정한 현재 위치를 기준으로 발송됩니다. 저장한 지역은 정보 확인용이며 알림 발송에 영향을 주지 않습니다. 현지 알림을 놓치지 않도록 수동 위치를 실제 위치와 일치시켜 주세요.';

  @override
  String get typhoonLegendCone => '예보 원추';

  @override
  String get moreCwaEew => '중앙기상청(CWA) 지진 조기경보';

  @override
  String get onboardingPermsTitle => '권한 허용';

  @override
  String get mapLayerStyleJma => '운정 강조（JMA）';

  @override
  String get rainInterval10m => '10분';

  @override
  String get meshtasticConnectAnyway => '그래도 연결';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => '히마와리 근적외(B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance =>
      '낮은 반사율/야간 = 투명,배경 지도 표시';

  @override
  String chartHourLabel(int hour) {
    return '$hour시';
  }

  @override
  String get mapLayerShelter => '대피소';

  @override
  String get typhoonOverlayProbabilityTooltip => '강타 확률 표시(예상 이동 경로 숨김)';

  @override
  String get mapLayerSatelliteNdwi => '히마와리 NDWI';

  @override
  String get disasterMapOverlayShelterTooltip => '대피소 표시';

  @override
  String get mapNavHumidity => '습도';

  @override
  String get reportDetailSortByIntensity => '진도순 정렬';

  @override
  String get homeRainTrendNoData => '데이터 없음';

  @override
  String get mapLayerCategoryRadar => '레이더';

  @override
  String get meshtasticShortName => '짧은 이름';

  @override
  String get mapLayerSatelliteAirmass => '히마와리 에어매스';

  @override
  String get dataSectionWeather => '기상';

  @override
  String get aedHoursWeekday => '평일 운영시간';

  @override
  String get homeActiveEventsTitle => '발효 중 이벤트';

  @override
  String get faq => '자주 묻는 질문';

  @override
  String eewSerial(int serial) {
    return '제 $serial 보';
  }

  @override
  String get reportFilterSort => '정렬';

  @override
  String get meshtasticRegionConfirm =>
      '이 무전기를 TW 지역으로 전환할까요? 잠시 재시작되고 연결이 끊기며, 다른 모든 채널도 이동합니다.';

  @override
  String get dataEarthquakeSubtitle => '지진 보고서';

  @override
  String get typhoonNoActive => '활성 태풍 없음';

  @override
  String get mapLayerSatelliteB11 => '히마와리 이산화황/구름상(B11)';

  @override
  String get navEvents => '이벤트';

  @override
  String get onboardingTermsTitle => '서비스 약관';

  @override
  String get mapOsmOverlay => '상세 지도';

  @override
  String get mapOsmOverlayHint => '도로, 건물 및 지명을 더 자세히 표시';

  @override
  String get mapOsmDetails => '상세 지도 레이어';

  @override
  String get moreDataSources => '데이터 출처';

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
    return '$enabled / $total개 레이어 사용 중';
  }

  @override
  String get mapOsmSurface => '지표면';

  @override
  String get mapOsmParks => '공원';

  @override
  String get mapOsmLandUse => '토지 이용';

  @override
  String get mapOsmAirportAreas => '공항 지역';

  @override
  String get mapOsmWater => '수역';

  @override
  String get mapOsmRivers => '하천';

  @override
  String get mapOsmBoundaries => '경계';

  @override
  String get mapOsmBuildings => '건물';

  @override
  String get mapOsmRoads => '도로';

  @override
  String get mapOsmRoadNames => '도로명';

  @override
  String get mapOsmWaterNames => '수역 이름';

  @override
  String get mapOsmPeaks => '봉우리';

  @override
  String get mapOsmAirportNames => '공항 이름';

  @override
  String get mapOsmPlaceNames => '지명';

  @override
  String get mapOsmPoi => '관심 지점';

  @override
  String get mapOsmHouseNumbers => '건물 번호';

  @override
  String get mapOsmRestoreAll => '모두 복원';

  @override
  String get mapOsmSectionNatural => '자연 지형';

  @override
  String get mapOsmSectionRoadsAndBuildings => '도로 및 건물';

  @override
  String get mapOsmSectionLabelsAndPlaces => '레이블 및 장소';

  @override
  String get mapTownLabels => '읍면동 이름';

  @override
  String get mapSettingsPanel => '지도 설정 패널';

  @override
  String get notifySetFailed => '설정을 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get meshtasticDisconnect => '연결 해제';

  @override
  String get meshtasticUndecoded => '복호화되지 않음';

  @override
  String get notifyAnnouncement => '공지사항';

  @override
  String get onboardingIntroTitle => 'DPIP에 오신 것을 환영합니다';

  @override
  String get regionCurrentUnavailable => '현재 위치가 서비스 지역 밖입니다';

  @override
  String get languageSystem => '시스템 기본값';

  @override
  String get skyTimeSunset => '일몰';

  @override
  String get mapLayerSatelliteDust => '히마와리 황사';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => '수정';

  @override
  String get weatherDynamicState => '날씨 애니메이션';

  @override
  String get moonNow => '지금';

  @override
  String get moonSectionAppearance => '겉모습';

  @override
  String get moonSectionRiseSet => '월출·월몰';

  @override
  String get moonSectionUpcoming => '다음 위상';

  @override
  String get moonSectionCalendar => '달력';

  @override
  String get moonDistance => '거리';

  @override
  String get moonKilometres => 'km';

  @override
  String get moonApparentSize => '시직경';

  @override
  String get moonRise => '월출';

  @override
  String get moonSet => '월몰';

  @override
  String get moonNextNewMoon => '다음 삭';

  @override
  String get moonAlwaysUp => '종일 지평선 위';

  @override
  String get moonNoEvent => '해당 없음';

  @override
  String get sunTitle => '태양';

  @override
  String get sunSectionDaylight => '일조';

  @override
  String get sunSectionTwilight => '박명';

  @override
  String get sunSectionLight => '빛';

  @override
  String get sunSectionSundial => '해시계';

  @override
  String get sunSectionTerms => '절기';

  @override
  String get sunRise => '일출';

  @override
  String get sunSet => '일몰';

  @override
  String get sunNoon => '남중';

  @override
  String get sunDayLength => '낮 길이';

  @override
  String get sunTwilightCivil => '시민';

  @override
  String get sunTwilightNautical => '항해';

  @override
  String get sunTwilightAstronomical => '천문';

  @override
  String get sunGoldenHourMorning => '아침 골든아워';

  @override
  String get sunGoldenHourEvening => '저녁 골든아워';

  @override
  String get sunBlueHour => '블루아워';

  @override
  String get sunEquationOfTime => '균시차';

  @override
  String get sunMinutes => '분';

  @override
  String get solarTermNext => '다음 절기';

  @override
  String get planetsTitle => '행성';

  @override
  String get planetsSectionTonight => '현재';

  @override
  String get planetUp => '지평선 위';

  @override
  String get planetDown => '지평선 아래';

  @override
  String get planetInGlare => '태양에 근접';

  @override
  String get planetMagnitude => '등급';

  @override
  String get planetElongation => '이각';

  @override
  String get planetSky => '시간대';

  @override
  String get planetEvening => '초저녁';

  @override
  String get planetMorning => '새벽';

  @override
  String get planetDistance => '거리';

  @override
  String get planetAu => 'au';

  @override
  String get planetAltitude => '고도';

  @override
  String get planetMercury => '수성';

  @override
  String get planetVenus => '금성';

  @override
  String get planetMars => '화성';

  @override
  String get planetJupiter => '목성';

  @override
  String get planetSaturn => '토성';

  @override
  String get planetUranus => '천왕성';

  @override
  String get planetNeptune => '해왕성';

  @override
  String get solarTermVernalEquinox => '춘분';

  @override
  String get solarTermPureBrightness => '청명';

  @override
  String get solarTermGrainRain => '곡우';

  @override
  String get solarTermStartOfSummer => '입하';

  @override
  String get solarTermGrainFull => '소만';

  @override
  String get solarTermGrainInEar => '망종';

  @override
  String get solarTermSummerSolstice => '하지';

  @override
  String get solarTermMinorHeat => '소서';

  @override
  String get solarTermMajorHeat => '대서';

  @override
  String get solarTermStartOfAutumn => '입추';

  @override
  String get solarTermEndOfHeat => '처서';

  @override
  String get solarTermWhiteDew => '백로';

  @override
  String get solarTermAutumnalEquinox => '추분';

  @override
  String get solarTermColdDew => '한로';

  @override
  String get solarTermFrostDescent => '상강';

  @override
  String get solarTermStartOfWinter => '입동';

  @override
  String get solarTermMinorSnow => '소설';

  @override
  String get solarTermMajorSnow => '대설';

  @override
  String get solarTermWinterSolstice => '동지';

  @override
  String get solarTermMinorCold => '소한';

  @override
  String get solarTermMajorCold => '대한';

  @override
  String get solarTermStartOfSpring => '입춘';

  @override
  String get solarTermRainWater => '우수';

  @override
  String get solarTermAwakeningOfInsects => '경칩';

  @override
  String get tonightTitle => '오늘 밤';

  @override
  String get tonightSectionDark => '관측 가능 시간';

  @override
  String get tonightAstronomicalNight => '천문박명 종료';

  @override
  String get tonightNeverDark => '완전히 어두워지지 않음';

  @override
  String get tonightDarkWindow => '암흑 시간대';

  @override
  String get tonightMoonAllNight => '달이 밤새 떠 있음';

  @override
  String get tonightDarkTotal => '총 암흑 시간';

  @override
  String get tonightMoonlight => '달빛';

  @override
  String get tonightSectionShowers => '유성우';

  @override
  String get tonightRadiantDown => '복사점이 뜨지 않음';

  @override
  String get tonightPerHour => '개/시';

  @override
  String get tonightSectionSatellites => '위성 통과';

  @override
  String get tonightSectionTargets => '지금 볼 수 있는 천체';

  @override
  String get showerQuadrantids => '사분의자리';

  @override
  String get showerLyrids => '거문고자리';

  @override
  String get showerEtaAquariids => '물병자리 에타';

  @override
  String get showerDeltaAquariids => '물병자리 델타';

  @override
  String get showerPerseids => '페르세우스자리';

  @override
  String get showerOrionids => '오리온자리';

  @override
  String get showerSouthernTaurids => '황소자리 남';

  @override
  String get showerLeonids => '사자자리';

  @override
  String get showerGeminids => '쌍둥이자리';

  @override
  String get showerUrsids => '작은곰자리';

  @override
  String get deepSkyOpenCluster => '산개성단';

  @override
  String get deepSkyGlobularCluster => '구상성단';

  @override
  String get deepSkySpiralGalaxy => '나선은하';

  @override
  String get deepSkyEllipticalGalaxy => '타원은하';

  @override
  String get deepSkyIrregularGalaxy => '불규칙은하';

  @override
  String get deepSkyPlanetaryNebula => '행성상성운';

  @override
  String get deepSkySupernovaRemnant => '초신성 잔해';

  @override
  String get deepSkyEmissionNebula => '발광성운';

  @override
  String get deepSkyReflectionNebula => '반사성운';

  @override
  String get deepSkyAsterism => '성군';

  @override
  String get almanacTitle => '역법';

  @override
  String get almanacSectionToday => '오늘';

  @override
  String get almanacGregorian => '양력';

  @override
  String get almanacLunar => '음력';

  @override
  String get almanacYear => '세차';

  @override
  String get almanacMonthLength => '월 대소';

  @override
  String get almanacLongMonth => '30일';

  @override
  String get almanacShortMonth => '29일';

  @override
  String get almanacLeapPrefix => '윤';

  @override
  String get almanacSectionLunarEclipses => '월식';

  @override
  String get almanacSectionSolarEclipses => '일식';

  @override
  String get almanacNoSolarEclipse => '범위 내 없음';

  @override
  String get eclipseTotal => '개기';

  @override
  String get eclipsePartial => '부분';

  @override
  String get eclipseAnnular => '금환';

  @override
  String get eclipsePenumbral => '반영';

  @override
  String get zodiacRat => '쥐';

  @override
  String get zodiacOx => '소';

  @override
  String get zodiacTiger => '호랑이';

  @override
  String get zodiacRabbit => '토끼';

  @override
  String get zodiacDragon => '용';

  @override
  String get zodiacSnake => '뱀';

  @override
  String get zodiacHorse => '말';

  @override
  String get zodiacGoat => '양';

  @override
  String get zodiacMonkey => '원숭이';

  @override
  String get zodiacRooster => '닭';

  @override
  String get zodiacDog => '개';

  @override
  String get zodiacPig => '돼지';

  @override
  String get tideTitle => '조석';

  @override
  String get tideDisclaimer => '천문 기조력만이며 항만 조석표가 아닙니다. 수위는 기상청 발표를 참고하세요.';

  @override
  String get tideSectionNow => '현재';

  @override
  String get tidePhase => '주기';

  @override
  String get tideSpring => '사리';

  @override
  String get tideNeap => '조금';

  @override
  String get tideMiddling => '중조';

  @override
  String get tideLunarDistanceFactor => '달의 인력';

  @override
  String get tideEquilibrium => '평형 조위';

  @override
  String get tideMetres => 'm';

  @override
  String get tidePerigeanSpring => '다음 근지점 사리';

  @override
  String get tideSectionTurningPoints => '전환점';

  @override
  String get tideHigh => '고';

  @override
  String get tideLow => '저';

  @override
  String get skyChartTitle => '성도';

  @override
  String get skyChartNorth => '북';

  @override
  String get skyChartEast => '동';

  @override
  String get skyChartSouth => '남';

  @override
  String get skyChartWest => '서';

  @override
  String tonightElementAge(int days) {
    return '궤도 요소 $days일 전';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leap$month월 $day일';
  }

  @override
  String get tonightNoShowers => '진행 중인 유성우 없음';

  @override
  String get tonightNoPasses => '48시간 내 가시 통과 없음';

  @override
  String get tonightSatellitesUnavailable => '궤도 데이터를 읽을 수 없음';

  @override
  String get tonightNoTargets => '충분히 높은 천체 없음';

  @override
  String get skyChartUnavailable => '성표를 읽을 수 없음';

  @override
  String get permissionSettingsTitle => '설정에서 허용해 주세요';

  @override
  String get permissionSettingsHint => '앱으로 돌아오면 자동으로 다시 확인합니다.';

  @override
  String get permissionOpenSettings => '설정 열기';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」이(가) 거부되어 시스템이 다시 묻지 않습니다. 설정에서 허용해 주세요.';
  }

  @override
  String get permissionGuideNotification => '시스템 설정에서 알림을 허용해 주세요.';

  @override
  String get permissionGuideForegroundLocation => '시스템 설정에서 정확한 위치를 허용해 주세요.';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '「$option」에서 「항상 허용」을 선택하세요.';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      '시스템 설정에서 백그라운드 실행을 허용하여 알림이 중지되지 않게 하세요.';

  @override
  String get permissionGuideUnusedPause =>
      '앱이 「사용 안 함」으로 표시되면 시스템 설정에서 「허용」을 선택하세요.';

  @override
  String get permissionGuideUnusedFreeSpace =>
      '저장 공간 부족으로 일시중지된 경우 캐시를 지우고 다시 여세요.';

  @override
  String get permissionGuideUnusedRevoke => '앱 권한이 취소된 경우 시스템 설정에서 다시 허용하세요.';

  @override
  String get permissionGuideUnusedPlayProtect =>
      'Play 프로텍트가 앱을 일시중지한 경우 Google Play에서 상태를 확인하세요.';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '「$vendor」의 절전 설정에서 이 앱을 「제한 없음」으로 설정하세요.';
  }

  @override
  String get permissionLiveActivities => '실시간 현황';

  @override
  String get permissionLiveActivitiesDesc =>
      '지진 경보가 발령된 동안 잠금 화면과 Dynamic Island에 최신 정보를 계속 표시합니다. 꺼져 있어도 경보는 알림으로 정상적으로 도착합니다.';

  @override
  String get permissionGuideLiveActivities =>
      'iOS에서는 이 스위치를 바로 열 수 없습니다. 「설정」의 DPIP 페이지가 열리면 그곳에서 「실시간 현황」을 켜 주세요.';

  @override
  String get permissionTurnOff => '끄기';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '지진 경보가 발령된 동안 상태 표시줄과 알림 창에 카운트다운과 최신 정보를 계속 표시합니다. 꺼져 있어도 경보는 알림으로 정상적으로 도착합니다.';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS에서는 이 스위치를 바로 열 수 없습니다. 「설정」의 DPIP 페이지가 열리면 그곳에서 「실시간 현황」을 꺼 주세요.';

  @override
  String get permissionGuideLiveUpdate =>
      '다음에 열리는 시스템 설정 페이지에서 DPIP의 Live Update를 허용해 주세요.';

  @override
  String get permissionGuideLiveUpdateOff =>
      '다음에 열리는 시스템 설정 페이지에서 DPIP의 Live Update를 꺼 주세요.';

  @override
  String get permissionSwitchOnTitle => '설정에서 켜 주세요';

  @override
  String get permissionSwitchOffTitle => '설정에서 꺼 주세요';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」은(는) 시스템 설정에서만 켤 수 있습니다.';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」은(는) 시스템 설정에서만 끌 수 있습니다. 꺼도 경보는 알림으로 정상적으로 도착합니다.';
  }

  @override
  String get notifyLivePresentationOn => '켜짐 — 탭하여 설정에서 끄기';

  @override
  String get notifyLivePresentationOff => '꺼짐 — 탭하여 설정에서 켜기';

  @override
  String get permissionStillRequired => '아직 필요합니다. 설정에서 활성화하세요.';

  @override
  String get permissionVerifyManually => '시스템 설정에서 이 권한이 활성화되어 있는지 직접 확인하세요.';

  @override
  String get permissionBackgroundLocationOption => '「항상 허용」';

  @override
  String get displayTextSize => '글자 크기';

  @override
  String get displayTextSizeDesc => '앱 화면의 글자에만 적용되며 지도 라벨 크기는 바뀌지 않습니다.';

  @override
  String get displayTextWeight => '글자 굵기';

  @override
  String get displayTextWeightDesc => '글자를 굵게 하면 읽기가 더 쉬워질 수 있습니다.';

  @override
  String get displayContrast => '대비';

  @override
  String get displayContrastDesc => '대비를 높이면 글자와 배경이 더 뚜렷하게 구분됩니다.';

  @override
  String get displayColorVision => '색각 보정';

  @override
  String get displayColorVisionDesc => '지도 색상을 포함해 앱 전체의 색상이 조정됩니다.';

  @override
  String get displayColorVisionNone => '없음';

  @override
  String get displayColorVisionProtan => '적색약';

  @override
  String get displayColorVisionDeutan => '녹색약';

  @override
  String get displayColorVisionTritan => '청황색약';

  @override
  String get displayPreviewSample => '지진 정보 예시';

  @override
  String get displayScaleSmall => '작게';

  @override
  String get displayScaleDefault => '기본';

  @override
  String get displayScaleLarge => '크게';

  @override
  String get displayScaleHuge => '아주 크게';

  @override
  String get displayWeightNormal => '보통';

  @override
  String get displayWeightMedium => '중간';

  @override
  String get displayWeightBold => '굵게';

  @override
  String get displayContrastStandard => '표준';

  @override
  String get displayContrastMedium => '중간';

  @override
  String get displayContrastHigh => '높음';

  @override
  String get meshtasticDirect => '직접';

  @override
  String meshtasticHopsAway(int n) {
    return '$n홉';
  }

  @override
  String get meshtasticStatRelayShare => '타 노드 중계';

  @override
  String get meshtasticStatRelayShareHint => '이 라디오 송신 중 비율';

  @override
  String get meshtasticStatRelayValue => '중계 완료율';

  @override
  String get meshtasticStatRelaySolePath => '유일한 경로인 경우가 많음 — 메시가 이 노드에 의존';

  @override
  String get meshtasticStatRelayRedundant => '다른 노드도 같은 구간을 담당';

  @override
  String get meshtasticStatRedundancy => '중복 수신';

  @override
  String get meshtasticStatThinEdge => '예비 경로가 적음 — 중계 하나만 끊겨도 고립될 수 있음';

  @override
  String get meshtasticStatWellCovered => '여러 경로가 닿음';

  @override
  String get meshtasticStatErrorRate => '수신 오류율';

  @override
  String get meshtasticStatErrorRateHint => '에어타임이 그대로인데 상승하면 간섭';

  @override
  String get meshtasticTraceRoute => '경로 추적';

  @override
  String get meshtasticTracing => '추적 중…';

  @override
  String get meshtasticTraceUnreadable => '응답을 해석할 수 없음';

  @override
  String get meshtasticTraceOffline => '라디오 미연결';

  @override
  String get meshtasticTraceCooldown => '라디오는 30초에 한 번만 허용';

  @override
  String get meshtasticTraceNoReply => '응답 없음 — 범위 밖 또는 다른 키';

  @override
  String get meshtasticTraceDirect => '직접 도달 — 중계 없음';

  @override
  String meshtasticTraceHops(int n) {
    return '$n 홉';
  }

  @override
  String get moreDumpDiagnostics => '디버그 정보 및 로그 업로드';

  @override
  String get moreDumpDiagnosticsHint => '업로드한 뒤 링크를 복사합니다';

  @override
  String get dumpIncludeSensitive => '정확한 위치 포함';

  @override
  String get dumpIncludeSensitiveHint =>
      '로그 및 백그라운드 위치의 좌표를 포함합니다. 선택하지 않으면 null로 대체됩니다';

  @override
  String get dumpUpload => '업로드';

  @override
  String get dumpUploaded => '업로드됨';

  @override
  String get dumpLinkCopied => '링크를 클립보드에 복사했습니다';

  @override
  String get dumpCopyAgain => '다시 복사';

  @override
  String get dumpUploadFailed => '업로드하지 못했습니다';

  @override
  String get rainScaleSection => '색상 간격';

  @override
  String get rainScaleFine => '좁게';

  @override
  String get rainScaleCoarse => '넓게';

  @override
  String get notifyTestTitle => '알림 테스트';

  @override
  String get notifyTestIntro =>
      '항목을 누르면 해당 알림이 실제로 전송됩니다. 중대 경보는 최대 음량으로 울리며 무음 스위치와 방해 금지 모드를 무시합니다.';

  @override
  String get notifyTestCriticalDenied =>
      '이 기기에서 긴급 알림이 허용되지 않아 중대 경보도 무음일 때는 소리가 나지 않습니다.';

  @override
  String get notifyTestPermissionOff => '알림이 꺼져 있어 테스트해도 아무것도 표시되지 않습니다.';

  @override
  String get notifyTestBehaviourOverrides => '무음·방해 금지 모드에서도 울림';

  @override
  String get notifyTestBehaviourAlerts => '소리와 배너 (무음 모드에서는 울리지 않음)';

  @override
  String get notifyTestBehaviourSounds => '소리만, 배너 없음 (무음 모드에서는 울리지 않음)';

  @override
  String get notifyTestBehaviourSilent => '무음 — 알림 목록에만 표시';

  @override
  String get notifyTestFailed => '테스트 알림을 보내지 못했습니다.';

  @override
  String get notifyTestLiveActivityIos => '실시간 현황';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      '탭하면 약 30초 동안 테스트 지진을 재생합니다. 카드가 나타난 뒤 잠금 화면이나 Dynamic Island에서 확인하세요. 진앙에 「（測試）」가 표시됩니다.';

  @override
  String get notifyTestLiveActivityBackground =>
      '앱이 백그라운드에 있으면 새 실시간 현황을 시작할 수 없습니다. 카드가 모두 나타날 때까지 앱에서 기다려 주세요.';

  @override
  String get notifyTestLiveUpdateHint =>
      '탭하면 약 30초 동안 테스트 지진을 재생합니다. 상태 표시줄이나 알림 창에서 확인하세요. 진앙에 「（測試）」가 표시됩니다.';

  @override
  String get notifyTestScenarioCwaReports => '기상서 지진속보';

  @override
  String get notifyTestScenarioCwaUpgrade => '기상서 긴급지진속보로 격상';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM 정밀도 향상';

  @override
  String get notifyTestScenarioTremLocalOverride => 'TREM 실시간 데이터로 현위치 추정';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM 진원 요소 추정 없음';

  @override
  String get notifyTestScenarioTremFinal => 'TREM 강진에서 최종보까지';

  @override
  String get notifyTestScenarioTremCancel => 'TREM 취소보';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM 동시에 두 지진';

  @override
  String get moreBugReports => '보고된 버그';

  @override
  String get bugTrackerEmpty => '아직 보고된 버그가 없습니다';

  @override
  String get bugTrackerReplies => '답글';

  @override
  String get bugTrackerGoToDiscord => '문제를 찾을 수 없나요? Discord에서 신고해 주세요!';

  @override
  String get bugTrackerNoMatch => '선택한 태그와 일치하는 버그가 없습니다';

  @override
  String get bugTrackerDeveloper => '개발자';

  @override
  String get bugTrackerCannotDisplay => '이 내용을 표시할 수 없습니다 — Discord에서 확인하세요';

  @override
  String get bugTrackerJoinDiscussion => 'Discord에서 논의에 참여하기';

  @override
  String get bugTrackerSortLast => '최근 활동';

  @override
  String get bugTrackerSortMostDiscussed => '답글 많은 순';

  @override
  String get bugTrackerStaff => '스태프';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return '현재 위치 예상 진도, $intensity.';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return '예상 최대 진도, $intensity.';
  }

  @override
  String get eewSpokenAnnouncementTitle => '예상 진도 음성 안내';

  @override
  String get eewSpokenAnnouncementDescription =>
      '지진 모니터를 열었을 때 경보음보다 먼저 예상 진도를 음성으로 안내합니다.';

  @override
  String get mapOverlaySectionData => '데이터 레이어';

  @override
  String get radarLightningOverlay => '번개 표시';

  @override
  String get radarLightningOverlayHint => '화면에 표시된 시각의 낙뢰';

  @override
  String get radarLightningOverlaySubtitle =>
      '현재 보고 있는 레이더 영상과 같은 시각의 낙뢰를 겹쳐서 표시합니다.';

  @override
  String get radarWindOverlay => '바람 표시';

  @override
  String get radarWindOverlayHint => '화면에 표시된 시각의 관측 바람';

  @override
  String get radarWindOverlaySubtitle =>
      '현재 보고 있는 레이더 영상과 같은 시각의 관측소 풍향·풍속을 겹쳐서 표시합니다.';

  @override
  String get moreSectionAccessibility => '접근성';

  @override
  String get eewSpokenAnnouncementOn => '켜기';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '예상 진도를 음성으로 먼저 안내한 뒤 경보음이 울립니다. 그만큼 경보음이 늦어집니다.';

  @override
  String get eewSpokenAnnouncementOff => '끄기';

  @override
  String get mapLayerTsunami => '지진해일 경보';

  @override
  String get tsunamiCurrent => '현재';

  @override
  String get tsunamiHistory => '이력';

  @override
  String get tsunamiLegendEpicenter => '지진 진앙';

  @override
  String get tsunamiEarthquake => '발생 지진';

  @override
  String get tsunamiPredictions => '예상 도달 시각 및 파고';

  @override
  String get tsunamiObservations => '관측소별 관측된 지진해일';

  @override
  String get tsunamiBandOver3m => '3 m 초과';

  @override
  String get tsunamiBand1To3m => '1~3 m';

  @override
  String get tsunamiBand30cmTo1m => '0.3~1 m';

  @override
  String get tsunamiBandUnder30cm => '0.3 m 미만';

  @override
  String get tsunamiEmpty => '현재 발표된 지진해일 정보가 없습니다';

  @override
  String get tsunamiEvent => '지진해일';

  @override
  String get tsunamiHistoryEmpty => '과거 지진해일 정보가 없습니다';

  @override
  String get tsunamiNoCurrent => '최근 7일 동안 지진해일 경보 사건이 없습니다';

  @override
  String tsunamiReportNumber(int n) {
    return '제 $n 보';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String get mapLayerLocationTrack => '이동 경로';

  @override
  String get mapLayerLocationTrackSubtitle => '이 기기가 다녀온 곳, 기기에만 저장';

  @override
  String get locationTrackRangeToday => '오늘';

  @override
  String get locationTrackRangeDay => '일간';

  @override
  String get locationTrackRangeWeek => '7일';

  @override
  String get locationTrackRangeMonth => '30일';

  @override
  String get locationTrackRangeAll => '전체';

  @override
  String locationTrackRangePoints(String count) {
    return '$count개 지점';
  }

  @override
  String get locationTrackRangeEmpty => '이 기간에는 기록이 없습니다';

  @override
  String get locationTrackLocalOnly =>
      '이 기기에만 저장되며 업로드되지 않습니다. 앱을 삭제하거나 앱 데이터를 지우면 사라집니다.';

  @override
  String get locationTrackEmpty => '아직 이동 경로가 없습니다';

  @override
  String get locationTrackEmptyBody =>
      '백그라운드 위치를 허용하면 이 기기의 이동 경로가 자동으로 기록됩니다.';

  @override
  String get locationTrackStorage => '저장 공간';

  @override
  String locationTrackStored(String count, String size) {
    return '저장된 지점 $count개 · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return '가장 오래된 지점: $date';
  }

  @override
  String locationTrackLatest(String time) {
    return '가장 최근 지점: $time';
  }

  @override
  String get locationTrackCapacity =>
      '최대 50MB까지 보관하며, 약 300만 개 이상의 지점을 저장할 수 있습니다. 하루 100~300개 정도라면 대략 수십 년 분량입니다. 가득 차면 가장 오래된 지점부터 삭제됩니다.';

  @override
  String locationTrackGapNote(int hours) {
    return '$hours시간 넘게 떨어진 지점은 선으로 잇지 않습니다.';
  }

  @override
  String get locationTrackClear => '이동 경로 지우기';

  @override
  String get locationTrackClearConfirm =>
      '이 기기에 기록된 모든 이동 경로가 삭제되며 되돌릴 수 없습니다.';

  @override
  String get locationTrackCleared => '이동 경로를 지웠습니다';

  @override
  String get locationTrackLegendNewer => '최근';

  @override
  String get locationTrackLegendOlder => '이전';

  @override
  String get locationTrackLegendLatest => '마지막 위치';

  @override
  String get locationTrackLegendStay => '머문 장소';

  @override
  String get locationTrackTimelineSection => '타임라인';

  @override
  String get locationTrackMetricDistance => '이동 거리';

  @override
  String get locationTrackMetricPlaces => '머문 장소';

  @override
  String get locationTrackMetricMoving => '이동 시간';

  @override
  String get locationTrackStayLabel => '머문 장소';

  @override
  String locationTrackStayDuration(String duration) {
    return '$duration 머무름';
  }

  @override
  String get locationTrackTripWalking => '도보';

  @override
  String get locationTrackTripCycling => '자전거';

  @override
  String get locationTrackTripDriving => '이동';

  @override
  String get locationTrackPrevDay => '이전 날';

  @override
  String get locationTrackNextDay => '다음 날';

  @override
  String get locationTrackPickDate => '날짜 선택';

  @override
  String get locationTrackRecenter => '전체 경로 보기';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours시간 $minutes분';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours시간';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes분';
  }

  @override
  String get locationTrackDurationUnderMinute => '1분 미만';

  @override
  String get locationTrackDayEmptyAction => '최근 7일 보기';

  @override
  String get locationTrackMoreActions => '더보기';

  @override
  String get locationTrackExportCsvGz => '이동 경로 내보내기 (.csv.gz)';

  @override
  String get locationTrackImportMerge => '이동 경로 가져오기 및 병합';

  @override
  String get locationTrackExportFailed => '이동 경로를 내보내지 못했습니다';

  @override
  String locationTrackImportMerged(String added, String total) {
    return '새 지점 $added개를 병합했습니다 (총 $total개)';
  }

  @override
  String get locationTrackImportEmpty => '파일에서 유효한 이동 경로 데이터를 찾지 못했습니다';

  @override
  String get locationTrackImportFailed => '이동 경로를 가져오지 못했습니다';

  @override
  String get eewCancelled => '취소됨';

  @override
  String get eewCancelledNotice => '발표 기관이 이 경보를 취소했습니다';

  @override
  String get eewFeedDown => '지진 속보 연결이 끊겼습니다. 다시 연결하는 중…';

  @override
  String get notifyPresetSection => '빠른 설정';

  @override
  String get notifyPresetRecommended => '권장';

  @override
  String get notifyPresetRecommendedDescription =>
      '현재 위치의 지진·기상·재난 알림과 지진해일 정보, 공지사항. 진도 속보와 겹치는 지진 보고는 제외합니다';

  @override
  String get notifyPresetAll => '전체';

  @override
  String get notifyPresetAllDescription => '모든 채널을 전부 수신합니다. 대만 전역의 지진도 포함됩니다';

  @override
  String get notifyPresetEmergencyOnly => '긴급만';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '안전과 관련될 때만 알립니다: 현재 위치 진도 4 이상의 지진 경보, 현재 위치의 기상·재난 경보, 지진해일 경보';

  @override
  String get notifyPresetCustom => '사용자 지정';

  @override
  String get notifyPresetCustomDescription => '아래에서 채널별로 설정';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '‘$preset’을(를) 적용할까요?';
  }

  @override
  String get notifyPresetConfirmBody =>
      '아래의 모든 채널이 이 조합으로 바뀌며, 채널별로 고른 설정은 대체됩니다.';

  @override
  String get notifyPresetApply => '적용';

  @override
  String get notifyPresetApplying => '적용하는 중…';

  @override
  String get onboardingNotifyTitle => '알림 받기';

  @override
  String get onboardingNotifyBody =>
      '먼저 시작점을 골라 주세요. 각 채널은 언제든 \'알림 설정\'에서 조정할 수 있으며, 어떤 옵션이든 긴급 지진 경보는 계속 받습니다.';

  @override
  String get onboardingNotifySkip => '나중에 설정';

  @override
  String get seismometerTitle => '지진계';

  @override
  String get seismometerIntensity => '계측진도';

  @override
  String seismometerCalibrating(int seconds) {
    return '교정 중 — 휴대전화를 가만히 두세요($seconds초)';
  }

  @override
  String seismometerBuffering(int percent) {
    return '데이터 수집 중 $percent%';
  }

  @override
  String get seismometerMeasuring => '측정 중';

  @override
  String get seismometerUnavailable => '이 기기에는 사용할 수 있는 가속도계가 없습니다';

  @override
  String get seismometerSessionMax => '최대 진도';

  @override
  String get seismometerAcceleration => '가속도';

  @override
  String get seismometerPeakAcceleration => '최대 가속도';

  @override
  String get seismometerSampleRate => '샘플링 레이트';

  @override
  String get seismometerReset => '초기화';

  @override
  String get seismometerDisclaimer =>
      '휴대전화를 단단한 평면에 평평하게 놓으세요. 휴대전화 센서의 정밀도는 제한되어 있어 이 값은 참고용이며, 중앙기상서가 발표하는 진도가 아닙니다.';

  @override
  String get seismometerAlgorithm => 'ES-Net에서 쓰는 일본 기상청 계측진도 방법으로 계산합니다';

  @override
  String get waveformLayerSubtitle => '관측소의 실시간 파형과 스펙트로그램(최근 5분)';

  @override
  String get waveformBand => '수직 속도, 1–10 Hz';

  @override
  String waveformBehind(int seconds) {
    return '$seconds초 지연';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': '요나구니섬',
      'ISG': '이시가키섬',
      'JMJ2': '미야코섬',
      'JOW': '오키나와',
      'HKPS': '홍콩',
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
  String get waveformMore => 'QuakeNeko로 더 보기';

  @override
  String get waveformTrace => '파형';

  @override
  String get waveformSpectrogram => '스펙트로그램';

  @override
  String get waveformQuiet => '약함';

  @override
  String get waveformStrong => '강함';

  @override
  String get waveformUsual => '평소';

  @override
  String get waveformDotEmpty => '데이터 없음';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$station $plot, 최근 5분';
  }

  @override
  String waveformNewest(String time) {
    return '최신 데이터 $time';
  }

  @override
  String get waveformNoData => '이 관측소는 현재 데이터를 보내지 않고 있습니다';

  @override
  String get waveformNoStations => '현재 데이터를 보내는 관측소가 없습니다';

  @override
  String get waveformDisclaimer => '계측기 데이터로 참고용이며, 공식 지진 통보나 경보가 아닙니다.';

  @override
  String get trendRainPastHour => '지난 1시간 강수량';

  @override
  String get trendRainHourLastReading => '이 시간대 마지막 관측까지의 1시간 강수량';

  @override
  String get experimentalCategorySound => '사운드';

  @override
  String get experimentalCategoryGraphics => '그래픽';

  @override
  String get experimentalCategoryTools => '도구';

  @override
  String get experimentalSeismometer => '지진계';

  @override
  String get experimentalSeismometerSubtitle => '자료 탭에 지진계를 표시합니다';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa 오프그리드 통신 (개발 중)';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic은 아직 개발 중입니다';

  @override
  String get experimentalMeshtasticWarningBody =>
      '아직 완성되지 않은 기능입니다. 문제가 생기거나 사용할 수 없을 수 있습니다. 켜면 \'더 보기\'에 Mesh 항목이 나타나고 지도에 Mesh 레이어가 추가됩니다.';

  @override
  String get experimentalMeshtasticWarningConfirm => '그래도 켜기';

  @override
  String get aiChatTitle => 'AI 어시스턴트';

  @override
  String get aiChatNew => '새 대화';

  @override
  String get aiChatAbout => '안내';

  @override
  String get aiChatInputHint => '지진, 날씨, 태풍에 대해 물어보세요…';

  @override
  String get aiChatSend => '보내기';

  @override
  String get aiChatStop => '중지';

  @override
  String get aiChatDisclaimer => 'AI는 틀릴 수 있습니다. 긴급 시에는 공식 경보를 따르세요.';

  @override
  String get aiChatEmptyTitle => '무엇이 궁금하세요?';

  @override
  String get aiChatSuggestionQuakes => '최근에 지진이 있었나요?';

  @override
  String get aiChatSuggestionRain => '오늘 여기 비가 올까요?';

  @override
  String get aiChatSuggestionTyphoon => '지금 태풍이 있나요?';

  @override
  String get aiChatSuggestionAlerts => '현재 발효 중인 재난 경보는?';

  @override
  String get aiChatThinking => '생각 중…';

  @override
  String get aiChatWaiting => '응답을 기다리는 중…';

  @override
  String get aiChatStopped => '중지됨';

  @override
  String get aiChatOpenSettings => '설정 열기';

  @override
  String get aiChatCopied => '복사했습니다';

  @override
  String get aiChatSetupTitle => 'AI 서비스가 설정되지 않았습니다';

  @override
  String get aiChatSetupBody => '사용 중인 AI 서비스의 URL, 키, 모델을 입력하면 시작할 수 있습니다.';

  @override
  String get aiChatSetupAction => '설정하기';

  @override
  String get aiIntroTitle => 'AI 어시스턴트';

  @override
  String get aiIntroBody =>
      '최근 지진, 내일 날씨, 태풍 진로 등을 물어보세요. AI가 먼저 DPIP 데이터를 실시간으로 조회한 뒤 사용자의 언어로 답합니다.';

  @override
  String get aiIntroOwnKeyTitle => '자신의 AI 서비스를 사용합니다';

  @override
  String get aiIntroOwnKeyBody =>
      '도구 호출을 지원하는 OpenAI 호환 AI 서비스(OpenAI, Google Gemini, Anthropic, OpenRouter 등)의 URL과 키를 입력하세요. 사용량과 요금은 해당 AI 서비스에서 계산됩니다.';

  @override
  String get aiIntroLocalTitle => '키는 이 기기에만 저장되고, 대화는 저장되지 않습니다';

  @override
  String get aiIntroLocalBody =>
      'API 키는 시스템 키 저장소(iOS 키체인, Android Keystore)에 보관되며 ExpTech에 업로드되지 않고, 백업을 통해 다른 기기로 옮겨지지도 않습니다. 대화는 저장되지 않으며 앱을 닫으면 사라집니다.';

  @override
  String get aiIntroDataTitle => '데이터 전송 방식';

  @override
  String get aiIntroDataBody =>
      '질문은 이 기기에서 설정한 AI 서비스로 바로 전송되며 ExpTech를 거치지 않습니다. AI에 데이터가 필요하면 앱이 DPIP 공개 데이터 서버에 조회하며, 조회 조건(지역 코드나 날짜 등)만 보내고 키나 대화 내용은 보내지 않습니다. ‘여기’가 어디인지 알 수 있도록 앱에 설정된 현재 위치와 저장한 향진(이름과 코드만)을 AI에 알려 줍니다.';

  @override
  String get aiIntroCautionTitle => 'AI는 틀릴 수 있습니다';

  @override
  String get aiIntroCautionBody =>
      '답변은 참고용입니다. 위험할 수 있을 때는 먼저 자신을 보호하고, 중앙기상서와 정부의 공식 경보와 지시를 따르세요.';

  @override
  String get aiIntroMcpTitle => '직접 만들어 보기';

  @override
  String get aiIntroMcpBody =>
      'DPIP 데이터는 MCP 서버로도 공개되어 있습니다(읽기 전용, 키 불필요). Claude, ChatGPT 등 MCP를 지원하는 도구에 연결해 나만의 활용법을 만들어 보세요.';

  @override
  String get aiIntroStart => '설정 시작';

  @override
  String get aiMcpTitle => 'DPIP MCP 서버';

  @override
  String get aiMcpBody =>
      'Streamable HTTP를 지원하는 MCP 클라이언트라면 이 주소를 바로 사용할 수 있습니다.';

  @override
  String get aiMcpCopyUrl => 'URL 복사';

  @override
  String get aiMcpCopyConfig => '설정 예시 복사';

  @override
  String get aiMcpCopied => '복사했습니다';

  @override
  String get aiSettingsTitle => 'AI 설정';

  @override
  String get aiSettingsService => 'AI 서비스';

  @override
  String get aiSettingsServiceBody =>
      '도구 호출을 지원하는 OpenAI 호환 서비스(/chat/completions)라면 사용할 수 있습니다. 아래 서비스를 누르면 URL이 입력됩니다.';

  @override
  String get aiSettingsBaseUrl => 'API URL';

  @override
  String get aiSettingsBaseUrlHelper => 'API의 기본 URL로, 보통 /v1로 끝납니다.';

  @override
  String get aiSettingsUrlEmpty => 'URL을 입력하세요';

  @override
  String get aiSettingsUrlInvalid => '올바른 URL이 아닙니다';

  @override
  String get aiSettingsUrlInsecure =>
      'https://를 사용하세요. http://는 이 기기 자체(localhost)에만 사용할 수 있습니다.';

  @override
  String get aiSettingsApiKey => 'API 키';

  @override
  String get aiSettingsApiKeyHelper =>
      '이 기기의 키 저장소에만 저장됩니다. 키가 필요 없는 서비스라면 비워 두세요.';

  @override
  String get aiSettingsApiKeySaved =>
      '키가 저장되어 있습니다. 비워 두면 기존 키를 유지하며, 서비스 URL을 바꾸면 삭제됩니다.';

  @override
  String get aiSettingsShowKey => '키 표시';

  @override
  String get aiSettingsHideKey => '키 숨기기';

  @override
  String get aiSettingsRemoveKey => '저장된 키 삭제';

  @override
  String get aiSettingsKeyRemoved => '키를 삭제했습니다';

  @override
  String get aiSettingsModel => '모델';

  @override
  String get aiSettingsModelHelper =>
      '도구 호출(function calling)을 지원하는 모델이어야 합니다. 오른쪽 버튼으로 모델 목록을 불러올 수 있습니다.';

  @override
  String get aiSettingsModelEmpty => '모델을 입력하거나 선택하세요';

  @override
  String get aiSettingsFetchModels => '모델 목록 가져오기';

  @override
  String get aiSettingsFilterModels => '모델 검색';

  @override
  String get aiSettingsNoModels => '이 서비스는 모델 목록을 제공하지 않습니다. 모델 이름을 직접 입력하세요.';

  @override
  String get aiSettingsSave => '저장';

  @override
  String get aiSettingsSaved => '저장했습니다';

  @override
  String get aiSettingsSaveFailed => '설정을 저장하지 못했습니다. 다시 시도하세요.';

  @override
  String get aiSettingsPrivacy => '개인정보';

  @override
  String get aiSettingsPrivacyBody =>
      '키는 이 기기의 키 저장소에만 보관되며 ExpTech에 업로드되지 않습니다. 대화는 이 기기와 AI 서비스 사이에서만 오가며 저장되지 않습니다. AI가 데이터를 조회할 때는 조회 조건만 DPIP 데이터 서버로 전송됩니다.';

  @override
  String get aiSettingsForget => 'AI 설정 모두 지우기';

  @override
  String get aiSettingsForgetTitle => 'AI 설정을 지울까요?';

  @override
  String get aiSettingsForgetBody => '이 기기에서 URL, 모델, 키가 삭제됩니다.';

  @override
  String get aiSettingsForgetConfirm => '지우기';

  @override
  String get aiSettingsForgotten => 'AI 설정을 지웠습니다';

  @override
  String get aiToolEarthquake => '지진 정보';

  @override
  String get aiToolWeather => '날씨 정보';

  @override
  String get aiToolTyphoon => '태풍 정보';

  @override
  String get aiToolTsunami => '쓰나미 정보';

  @override
  String get aiToolNotices => '재난 알림';

  @override
  String get aiToolPlaces => '지역';

  @override
  String get aiToolTimeline => '데이터 시각';

  @override
  String get aiToolOther => '데이터';

  @override
  String aiToolRunning(String subject) {
    return '$subject 조회 중…';
  }

  @override
  String aiToolDone(String subject) {
    return '$subject 조회 완료';
  }

  @override
  String aiToolFailed(String subject) {
    return '$subject 조회 실패';
  }

  @override
  String get aiErrorUnauthorized => 'API 키가 잘못되었거나 만료되었거나, 이 모델을 사용할 권한이 없습니다.';

  @override
  String get aiErrorNotFound => 'API 또는 모델을 찾을 수 없습니다. URL과 모델 이름을 확인하세요.';

  @override
  String get aiErrorRateLimited =>
      'AI 서비스의 요청 한도나 사용량 한도에 도달했습니다. 잠시 후 다시 시도하거나 요금제를 확인하세요.';

  @override
  String get aiErrorRejected =>
      'AI 서비스가 요청을 거부했습니다. 선택한 모델이 도구 호출을 지원하지 않을 수 있습니다.';

  @override
  String get aiErrorServer => 'AI 서비스에 일시적인 문제가 발생했습니다. 잠시 후 다시 시도하세요.';

  @override
  String get aiErrorNetwork => 'AI 서비스에 연결할 수 없습니다. 네트워크를 확인하세요.';

  @override
  String get aiErrorTimeout => 'AI 서비스의 응답이 너무 오래 걸립니다.';

  @override
  String get aiErrorBadResponse =>
      'AI 서비스의 응답을 읽을 수 없습니다. 이 URL은 OpenAI 호환 API가 아닐 수 있습니다.';

  @override
  String get aiErrorToolsUnavailable =>
      'DPIP 데이터 서버에 연결할 수 없습니다. 잠시 후 다시 시도하세요.';

  @override
  String get aiErrorTooManySteps =>
      'AI가 데이터를 너무 여러 번 조회했지만 답을 내지 못했습니다. 더 구체적으로 질문해 보세요.';

  @override
  String aiErrorServiceSaid(String detail) {
    return '서비스 메시지: $detail';
  }

  @override
  String get locationModeTitle => '현재 위치 및 알림 지역';

  @override
  String get locationModeAuto => '자동(GPS)';

  @override
  String get locationModeAutoSubtitle =>
      '휴대전화 위치에 따라 현재 위치와 알림 지역을 정하고, 이동하면 자동으로 업데이트합니다. 권장합니다.';

  @override
  String get locationModeManual => '읍·면·동 직접 지정';

  @override
  String get locationModeManualSubtitle => '선택한 읍·면·동을 항상 사용하고 GPS를 끕니다.';

  @override
  String locationModeManualSummary(String place) {
    return '직접 지정: $place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '직접 지정 중입니다. 현재 위치와 모든 알림이 $place(으)로 고정되며 GPS는 꺼져 있습니다. 그곳에 있지 않으면 현재 위치의 긴급 경보를 받지 못할 수 있습니다.';
  }

  @override
  String get locationModeSwitchToAuto => '자동(GPS)으로 되돌리기';

  @override
  String get locationModeChangeTown => '읍·면·동 변경';

  @override
  String get locationModeWarningTitle => '꼭 필요한 경우가 아니면 직접 지정하지 마세요';

  @override
  String get locationModeWarningGpsOff => 'GPS가 꺼지고, 위치가 더 이상 이동에 따라 바뀌지 않습니다';

  @override
  String get locationModeWarningFixedTown =>
      '지진 조기경보, 쓰나미, 각종 기상 특보 등 모든 알림이 선택한 읍·면·동 기준으로만 발송됩니다';

  @override
  String get locationModeWarningMayMiss =>
      '그 지역에 있지 않으면 현재 위치의 긴급 경보를 받지 못할 수 있습니다';

  @override
  String get locationModeWarningHint => '휴대전화로 위치를 확인할 수 없는 경우가 아니라면 자동으로 두세요.';

  @override
  String get locationModeWarningAcknowledge =>
      '직접 지정하면 현재 위치의 긴급 경보를 받지 못할 수 있음을 이해했습니다';

  @override
  String get locationModeWarningContinue => '그래도 직접 지정';

  @override
  String get locationModeKeepAuto => '자동으로 유지';

  @override
  String get locationModePickTownTitle => '읍·면·동 선택';

  @override
  String get locationModeSwitchedToAuto => '자동으로 되돌렸습니다. GPS로 위치를 확인합니다';

  @override
  String get homeManualLocationHint =>
      '현재 위치가 직접 지정되어 있습니다. 탭하면 자동으로 되돌릴 수 있습니다';

  @override
  String locationModeWarningDismiss(int days) {
    return '닫기($days일 후 다시 표시)';
  }

  @override
  String get locationModeManualBadge => '위치를 직접 지정함';

  @override
  String get eventHazardEarthquake => '지진';

  @override
  String get eventHazardTsunami => '쓰나미';

  @override
  String get eventHazardWind => '강풍';

  @override
  String get eventHazardHeavyRain => '호우';

  @override
  String get eventHazardFlood => '침수';

  @override
  String get eventHazardRiverRise => '하천 수위';

  @override
  String get eventHazardDamRelease => '댐 방류';

  @override
  String get eventHazardSwell => '높은 파도';

  @override
  String get eventHazardDebrisFlow => '토석류';

  @override
  String get eventHazardLandslideDam => '언색호';

  @override
  String get eventHazardThunderstorm => '뇌우';

  @override
  String get eventHazardFog => '짙은 안개';

  @override
  String get eventHazardRoadClosure => '도로 통제';

  @override
  String get eventHazardAnnouncement => '공지';

  @override
  String get eventHazardClosure => '휴업·휴교';

  @override
  String get eventHazardOther => '기타';

  @override
  String get eventStatusCancelled => '취소됨';

  @override
  String get eventStatusOpenEnded => '종료 시각 미정';

  @override
  String get eventStatusActive => '발효 중';

  @override
  String get eventStatusEnded => '종료됨';

  @override
  String eventReportSerial(int serial) {
    return '제 $serial 보';
  }

  @override
  String get eventReportKindIssue => '발표';

  @override
  String get eventReportKindUpdate => '갱신';

  @override
  String get eventReportKindCorrect => '정정됨';

  @override
  String get eventReportKindCancel => '취소';

  @override
  String get eventReportKindUnknown => '알 수 없음';

  @override
  String get eventDetailTitle => '이벤트 상세';

  @override
  String get eventDetailReports => '전체 보고';

  @override
  String eventDetailEnds(String time) {
    return '종료 시각: $time';
  }

  @override
  String get eventDetailEndsUndetermined => '미정';

  @override
  String get eventDetailShowOriginal => '원문 보기';

  @override
  String get eventDetailShowTranslation => '번역 보기';

  @override
  String eventDetailShowAll(int count) {
    return '모두 보기 ($count)';
  }

  @override
  String get eventDetailShowLess => '접기';

  @override
  String get eventDetailEewLatest => '최신 추정';

  @override
  String get eventDetailIntensityByArea => '지역별 진도';

  @override
  String get eventDetailMissingStations => '미수신 관측소';

  @override
  String get eventDetailTsunamiByArea => '지역별 예상';

  @override
  String get eventDetailTsunamiObserved => '실제 관측';

  @override
  String get eventDetailAffectedAreas => '영향 지역';

  @override
  String get eventDetailStations => '관측소';

  @override
  String get eventFactMagnitude => '규모';

  @override
  String get eventFactDepth => '깊이';

  @override
  String get eventFactMaxIntensity => '최대 진도';

  @override
  String get eventFactEpicenter => '진앙';

  @override
  String get eventFactOriginTime => '발생 시각';

  @override
  String get eventFactSerial => '회차';

  @override
  String get eventFactWaveHeight => '파고';

  @override
  String get eventFactArrivalTime => '도달 시각';

  @override
  String get eventFactRainfall => '시간 강우량';

  @override
  String get eventFactWindSpeed => '풍속';

  @override
  String get eventFactGust => '돌풍';

  @override
  String get eventFactVisibility => '시정';

  @override
  String get eventFactWaterLevel => '수위';

  @override
  String get eventFactWarningLevel => '경계 수위';

  @override
  String get eventFactLightningStrikes => '낙뢰 횟수';

  @override
  String get eventFactRoad => '도로';

  @override
  String get eventFactLocation => '위치';

  @override
  String get eventFactStation => '관측소';

  @override
  String get eventUntranslatedTag => '번역 전';

  @override
  String get eventUntranslatedNotice => '아직 사용 중인 언어로 번역되지 않아 중국어 원문을 표시합니다.';

  @override
  String get liveUpdateChannelName => '지진 조기경보 실시간 업데이트';

  @override
  String get liveUpdateChannelDescription =>
      '최신 보고와 흔들림 도달까지의 카운트다운을 상태 표시줄에 계속 표시합니다. 소리는 나지 않습니다.';

  @override
  String get liveUpdateKindWarning => '긴급 지진 경보';

  @override
  String get liveUpdateKindForecast => '지진 조기경보';

  @override
  String get liveUpdateKindCancelled => '취소 보고';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial(최종)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial(취소)';
  }

  @override
  String get liveUpdateSourceCwa => '기상서';

  @override
  String get liveUpdatePrecisionUsable => '정밀도 양호';

  @override
  String get liveUpdatePrecisionLow => '정밀도 낮음';

  @override
  String get liveUpdatePrecisionAssumed => '가정 진원';

  @override
  String get liveUpdateNoSourceParameters => '진원 요소 추정 없음';

  @override
  String get liveUpdateLocalRealtime => '현재 위치·실시간';

  @override
  String get liveUpdateMaxEstimate => '최대 예상';

  @override
  String get liveUpdateArrived => '도달';

  @override
  String get liveUpdateCancelledChip => '취소';

  @override
  String get liveUpdateNotProvided => '미제공';

  @override
  String get liveUpdateNoteCancelled => '방금 발표된 긴급 지진 경보가 취소되었습니다';

  @override
  String get liveUpdateNoteFinal => '앞으로의 정보에 주의하십시오.';

  @override
  String get liveUpdateNoteSevere => '긴급 지진 경보의 특별 경보입니다. 자신의 안전에 주의하십시오.';

  @override
  String get liveUpdateNoteFirstAlert => '긴급 지진 경보가 발표되었습니다. 강한 흔들림에 경계하십시오.';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '큰 가속도가 감지되어 예상 진도를 $intensity(으)로 추정합니다.';
  }

  @override
  String get liveUpdateNoteDirect => '실시간 데이터로 직접 추정한 예상 진도입니다.';

  @override
  String get liveUpdateNoteLowPrecision =>
      '제한된 수의 관측점만 사용되어 진앙의 정밀도가 낮을 수 있습니다.';

  @override
  String get liveUpdateDisclaimer => '최종 결과는 기상서 발표 내용을 기준으로 합니다';

  @override
  String get liveUpdateIntensityLevelSuffix => '';

  @override
  String get liveUpdateIntensityLowerSuffix => '약';

  @override
  String get liveUpdateIntensityUpperSuffix => '강';

  @override
  String get liveUpdateArrivalLabel => '도달';

  @override
  String get notifyVolumeSection => '음량';

  @override
  String get notifyVolumeExplain =>
      '알람 음량은 휴대폰이 무음이나 진동 모드여도 대개 울립니다. 알림 음량은 휴대폰의 알림 음량을 따르며 무음일 때는 울리지 않습니다.';

  @override
  String get notifyVolumeChoiceAlarm => '알람 음량';

  @override
  String get notifyVolumeChoiceNotification => '알림 음량';

  @override
  String get notifyVolumeChoiceByLevel => '경보 등급에 따라';

  @override
  String get notifyVolumeChoiceByLevelDetail => '중대 경보는 알람 음량, 나머지는 알림 음량';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume (기본)';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => '이슬점';

  @override
  String get homeDetailRainChance => '강수 확률';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '최고 $pop% · 평균 습도 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '강수 최고 $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return '최대 풍속 $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return '체감 $min°–$max°';
  }

  @override
  String get homeDetailElevation => '고도';

  @override
  String homeDetailBeaufort(String level) {
    return '$level급';
  }

  @override
  String get moreSectionAccount => '계정';

  @override
  String get accountTitle => 'ExpTech 계정';

  @override
  String get accountSignedOut => '로그인하지 않음';

  @override
  String get accountOptional =>
      '로그인은 선택 사항입니다. 지진 속보, 날씨, 알림은 계정 없이도 사용할 수 있습니다.';

  @override
  String get accountSignIn => '로그인 또는 가입';

  @override
  String get accountSigningIn => '로그인 중…';

  @override
  String get accountSignInHint =>
      '브라우저가 열립니다. 이메일과 받은 인증 코드를 입력하세요. 비밀번호는 필요 없습니다. 처음 로그인하면 계정이 만들어집니다.';

  @override
  String accountUserId(String id) {
    return '사용자 ID $id';
  }

  @override
  String get accountManage => '계정 관리';

  @override
  String get accountDelete => '계정 삭제';

  @override
  String get accountDeleteHint => '웹사이트에서 삭제를 완료합니다.';

  @override
  String get accountSignOut => '로그아웃';

  @override
  String get accountSignOutTitle => 'ExpTech 계정에서 로그아웃할까요?';

  @override
  String get accountSignOutBody => '이 휴대전화에서 로그인 정보를 삭제하고 접근 권한을 취소합니다.';

  @override
  String get accountSignOutNotRevoked =>
      '이 휴대전화에서 로그아웃했지만 서버에 연결할 수 없어 접근 권한을 취소하지 못했습니다. 계정 관리 페이지에서 이름이 ‘DPIP’인 토큰을 삭제할 수 있습니다.';

  @override
  String get accountErrorNetwork => '로그인 서버에 연결할 수 없습니다. 네트워크를 확인한 후 다시 시도하세요.';

  @override
  String get accountErrorServer => '로그인 서버에 문제가 있습니다. 나중에 다시 시도하세요.';

  @override
  String get accountErrorRejected => '로그인이 완료되지 않았습니다. 다시 시도하세요.';

  @override
  String get accountErrorTooManyTokens =>
      '이 계정의 API 토큰 수가 한도에 도달했습니다. 계정 관리 페이지에서 사용하지 않는 토큰을 삭제한 후 다시 로그인하세요.';

  @override
  String get accountErrorNoBrowser => '브라우저를 열 수 없습니다.';

  @override
  String get accountErrorStorage =>
      '이 휴대전화에 로그인 정보를 안전하게 저장할 수 없어 로그인하지 않았습니다.';

  @override
  String get accountErrorExpired => '로그인이 더 이상 유효하지 않습니다. 다시 로그인하세요.';

  @override
  String get mapEventNoArea => '이 이벤트에는 표시할 범위가 없습니다';

  @override
  String get mapEventAreaFailed => '이벤트 범위를 불러오지 못했습니다';

  @override
  String yearReviewTitle(int year) {
    return '$year년 돌아보기';
  }

  @override
  String get yearReviewBannerSubtitle => 'DPIP와 함께한 한 해를 만나보세요';

  @override
  String get yearReviewClose => '닫기';

  @override
  String yearReviewIntroHeadline(int year) {
    return '$year년 돌아보기';
  }

  @override
  String get yearReviewIntroBody => '올 한 해 지진과 날씨를 DPIP와 함께 지켜봤어요.';

  @override
  String get yearReviewTapHint => '탭하여 계속';

  @override
  String get yearReviewPrivacyNote => '로컬 데이터는 서버에 업로드되지 않습니다.';

  @override
  String get yearReviewUsageTitle => '앱 사용 기록';

  @override
  String get yearReviewUsageEmpty => '아직 사용 기록이 없어요. 내년에 만나요.';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return '$date부터 기록 중이에요. 내년에 만나요.';
  }

  @override
  String get yearReviewUsageOpens => '실행 횟수';

  @override
  String get yearReviewUsageActiveDays => '사용 일수';

  @override
  String get yearReviewUsageMinutes => '사용 시간';

  @override
  String get yearReviewUsageBusiestHour => '가장 많이 연 시간대';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour시';
  }

  @override
  String get yearReviewUsageTopScreen => '가장 많이 연 화면';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count일',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count분',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => '다녀온 곳';

  @override
  String get yearReviewTrackEmpty => '백그라운드 위치를 켜면 이동 기록이 남습니다.';

  @override
  String get yearReviewTrackKmLabel => '이동 거리(km)';

  @override
  String yearReviewTrackLoop(String laps) {
    return '대만 한 바퀴 $laps회';
  }

  @override
  String get yearReviewTrackPlaces => '방문한 곳';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count곳',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => '위치 기록';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => '가장 많이 나간 달';

  @override
  String yearReviewTrackMonth(int month) {
    return '$month월';
  }

  @override
  String get yearReviewTrackNorth => '최북단';

  @override
  String get yearReviewTrackSouth => '최남단';

  @override
  String get yearReviewTrackEast => '최동단';

  @override
  String get yearReviewTrackWest => '최서단';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '북위 $lat° 동경 $lng°';
  }

  @override
  String get yearReviewQuakesTitle => '유감 지진';

  @override
  String get yearReviewQuakesEmpty => '위치를 설정하면 볼 수 있어요';

  @override
  String get yearReviewQuakesFelt => '진도 1 이상 횟수';

  @override
  String get yearReviewQuakesNone => '올해는 느낀 지진이 없어요';

  @override
  String get yearReviewQuakesMaxIntensity => '최대 진도';

  @override
  String get yearReviewQuakesStrongest => '가장 강한 지진';

  @override
  String get yearReviewQuakesMagnitudeLabel => '규모';

  @override
  String yearReviewQuakesCity(String city) {
    return '$city 기준';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return 'DPIP와 함께한 $year년';
  }

  @override
  String get yearReviewSummaryOpens => '실행 횟수';

  @override
  String get yearReviewSummaryDistance => '이동 거리';

  @override
  String get yearReviewSummaryQuakes => '느낀 지진';

  @override
  String get yearReviewSummaryNoData => '데이터 없음';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count회',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km km';
  }

  @override
  String get yearReviewShare => '공유';

  @override
  String get yearReviewShareFailed => '공유하지 못했어요. 다시 시도해 주세요.';

  @override
  String yearReviewShareSubject(int year) {
    return '나의 $year년 돌아보기';
  }

  @override
  String get yearReviewPlacesTitle => '머문 곳';

  @override
  String get yearReviewPlacesTowns => '다녀온 읍면동';

  @override
  String get yearReviewPlacesTopTitle => '가장 오래 머문 곳';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours시간';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town ($city)';
  }

  @override
  String get yearReviewPlacesOvernight => '가장 많이 묵은 곳';

  @override
  String get yearReviewPlacesEmpty => '백그라운드 위치를 켜면 다녀온 곳이 기록됩니다.';

  @override
  String get yearReviewWeatherTitle => '현재 위치의 날씨';

  @override
  String get yearReviewWeatherHottest => '최고 기온';

  @override
  String get yearReviewWeatherColdest => '최저 기온';

  @override
  String get yearReviewWeatherWettest => '최대 1시간 강수량(mm)';

  @override
  String get yearReviewWeatherDays => '기록 일수';

  @override
  String get yearReviewWeatherEmpty => '아직 날씨 기록이 없어요';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return '$date부터 기록 중이에요. 내년에 만나요.';
  }

  @override
  String get yearReviewQuakeMonthsTitle => '월별 유감 지진';

  @override
  String get yearReviewQuakeMonthsByMonth => '월별 횟수';

  @override
  String get yearReviewQuakeDistribution => '진도 분포';

  @override
  String get yearReviewQuakeLatest => '가장 최근';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => '이미지 선택';

  @override
  String get yearReviewPictureSummary => '요약';

  @override
  String get yearReviewPictureUsage => '앱 사용';

  @override
  String get yearReviewPicturePlaces => '다녀온 곳';

  @override
  String get yearReviewPictureTrack => '이동 경로';

  @override
  String yearReviewPictureTrackNote(int month) {
    return '이 이미지에는 $month월에 다닌 대략적인 경로(약 1km 단위)가 표시돼요. 보는 사람이 자주 가는 곳을 짐작할 수 있어요.';
  }

  @override
  String get yearReviewPictureFailed => '이미지를 만들지 못했어요. 다시 시도해 주세요.';

  @override
  String get yearReviewPictureSummaryCaption => '한 해를 한 장에';

  @override
  String get yearReviewPictureUsageCaption => 'DPIP를 연 시간대';

  @override
  String get yearReviewPicturePlacesCaption => '다녀온 읍면동을 지도에';

  @override
  String get yearReviewTaiwanQuakesTitle => '올해 대만 지진';

  @override
  String get yearReviewTaiwanQuakesCount => '규모 4.0 이상 지진';

  @override
  String get yearReviewTaiwanQuakesLegend =>
      '현·시의 색은 올해 최대 진도이며, ✕는 진앙입니다. 진도가 클수록 크게 표시됩니다.';

  @override
  String get yearReviewTaiwanQuakesByMonth => '월별 규모 4.0 이상 지진';

  @override
  String get yearReviewTaiwanQuakesEmpty => '전국 지진 데이터를 가져올 수 없습니다';

  @override
  String get yearReviewTaiwanQuakesNone => '올해 규모 4.0 이상 지진은 없습니다';
}
