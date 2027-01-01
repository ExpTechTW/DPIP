// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Thai (`th`).
class AppLocalizationsTh extends AppLocalizations {
  AppLocalizationsTh([String locale = 'th']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '$lat°N';
  }

  @override
  String get onboardingSkipBody =>
      'หากไม่อนุญาตตำแหน่งและการแจ้งเตือน DPIP จะไม่สามารถแจ้งเตือนแผ่นดินไหวและภัยพิบัติใกล้คุณแบบเรียลไทม์ได้ คุณยังสามารถเปิดใช้ภายหลังได้ในการตั้งค่า';

  @override
  String get rainInterval24h => '24 ชม.';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return 'คาดว่าฝนตกหนักจะหยุดในอีก $minutes นาที';
  }

  @override
  String get mapTimelineObserved => 'เวลาตรวจวัด';

  @override
  String get mapTimelineScrubPaused =>
      'ลากเร็วเกินไป การอัปเดตเฟรมจึงหยุดชั่วคราว ลดความเร็วเพื่อทำงานต่อ';

  @override
  String get regionSelectTitle => 'เลือกพื้นที่';

  @override
  String get skyTimeNoon => 'เที่ยงวัน';

  @override
  String get radarCountyOutlineSubtitle =>
      'ทำให้เส้นแบ่งเขตยังอ่านออกใต้ภาพเอคโคเรดาร์';

  @override
  String get mapLayerSatelliteB03 => 'Himawari Red (B03)';

  @override
  String get reportFilterIntensity => 'ความเข้ม';

  @override
  String get mapLayerLightning => 'ฟ้าผ่า';

  @override
  String get restroomTypeMale => 'ห้องน้ำชาย';

  @override
  String get meshtasticLastReceived => 'รับล่าสุด';

  @override
  String get reportDetailSortByCounty => 'เรียงตามพื้นที่';

  @override
  String get onboardingPermUnusedApp => 'ให้แอปทำงานต่อเนื่อง';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android จะหยุดแอปที่คุณไม่ได้เปิดมาระยะหนึ่งและเพิกถอนสิทธิ์ ทำให้การแจ้งเตือนภัยพิบัติส่งไปยังพื้นที่ของคุณไม่ได้';

  @override
  String get onboardingPermBackgroundExec => 'การทำงานเบื้องหลัง';

  @override
  String get onboardingPermBackgroundExecDesc =>
      'หากปิดอยู่ แอปจะไม่ถูกปลุกให้รายงานตำแหน่งของคุณ';

  @override
  String get onboardingPermVendorPower => 'การตั้งค่าแบตเตอรี่ของผู้ผลิต';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand จะหยุดการทำงานเบื้องหลังของแอปที่คุณไม่ได้เปิดเมื่อเร็ว ๆ นี้ แอปตรวจสอบหรือเปลี่ยนเองไม่ได้ กรุณาอนุญาตด้วยตนเอง';
  }

  @override
  String get homeRainTrendScattered => 'อาจมีฝนตกประปราย';

  @override
  String get meshtasticUptime => 'เวลาทำงาน';

  @override
  String get weatherRankingTempExtremes => 'ค่าสุดขั้วอุณหภูมิ';

  @override
  String get themeLight => 'สว่าง';

  @override
  String get mapTerrainReliefHint => 'แสดงความนูนของภูมิประเทศบนแผนที่ฐาน';

  @override
  String get meshtasticEmptyMessage => '(ข้อความว่าง)';

  @override
  String get moreSectionRegion => 'พื้นที่';

  @override
  String get mapLayerSatellite => 'Himawari Infrared (B13)';

  @override
  String get aedHoursSaturday => 'เวลาวันเสาร์';

  @override
  String get moonPhaseNew => 'พระจันทร์ใหม่';

  @override
  String get notifySectionEew => 'การเตือนแผ่นดินไหวล่วงหน้า';

  @override
  String get mapResetNorth => 'กลับไปทางเหนือ';

  @override
  String get rainInterval2d => '2 วัน';

  @override
  String get mapTownLabelsHint => 'แสดงชื่อตำบลเมื่อขยายแผนที่';

  @override
  String get commonCancel => 'ยกเลิก';

  @override
  String get notifyOptTsunamiWarning => 'เฉพาะการเตือนภัยสึนามิ';

  @override
  String get mapLayerSatelliteBtdFog => 'Himawari Night Fog';

  @override
  String get moreSectionAdvanced => 'ขั้นสูง';

  @override
  String get moreSectionMesh => 'เครือข่าย Mesh';

  @override
  String get weatherRankingExtremeRange => 'ช่วงวัน';

  @override
  String get permissionsTitle => 'ตรวจสอบสิทธิ์';

  @override
  String get permissionsAttention => 'สิทธิ์ต้องได้รับการแก้ไข';

  @override
  String get permissionsBody =>
      'DPIP ต้องใช้สิทธิ์เหล่านี้เพื่อแจ้งเตือนคุณได้ทันเวลา หากไม่ได้รับการแจ้งเตือน มักเป็นเพราะยังไม่ได้เปิดสิทธิ์ข้อใดข้อหนึ่ง';

  @override
  String get notifySettingsMenu => 'การตั้งค่าการแจ้งเตือน';

  @override
  String mapAppDefault(String app) {
    return '$app (ค่าเริ่มต้น)';
  }

  @override
  String get trendRange24h => '24 ชม.';

  @override
  String get mapLayerStyleJmaTooltip =>
      'ฐานเป็น grayscale แต่งสีต่ำกว่า −40 °C เพื่อเน้นความสูงยอดเมฆ';

  @override
  String get mapLayerRain => 'ปริมาณฝน';

  @override
  String get mapLayerQpesums => 'พยากรณ์ฝน 1 ชั่วโมงข้างหน้า';

  @override
  String get mapOverlaySectionMap => 'แผนที่';

  @override
  String get mapTerrainRelief => 'ความนูนของภูมิประเทศ';

  @override
  String get mapLegendCollapse => 'ซ่อนคำอธิบาย';

  @override
  String get updateAvailableTitle => 'มีเวอร์ชันใหม่';

  @override
  String updateAvailableBody(String version) {
    return 'เวอร์ชัน $version พร้อมใช้งานแล้ว';
  }

  @override
  String get updateAvailableStoreBody =>
      'มีอัปเดตใหม่พร้อมให้ดาวน์โหลดในสโตร์แล้ว';

  @override
  String get updateSkip => 'ข้ามครั้งนี้';

  @override
  String get updateViewChangelog => 'ดูรายละเอียด';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play Store';

  @override
  String get updateDownload => 'ดาวน์โหลด';

  @override
  String get updateNow => 'อัปเดตเลย';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return 'จาก $from เป็น $to';
  }

  @override
  String get changelogShowSnapshots => 'แสดงรุ่นทดสอบ';

  @override
  String get changelogTitle => 'บันทึกการอัปเดต';

  @override
  String get reportFilterOrderDesc => 'มาก→น้อย';

  @override
  String get meshtasticExcludeMqttSubtitle =>
      'โหนดที่เชื่อมผ่านอินเทอร์เน็ต ไม่ได้ยินผ่านวิทยุ';

  @override
  String get reportFilterIntensityInfoTitle => 'มาตรวัดความรุนแรงแบบใหม่/เก่า';

  @override
  String get mapLayerTyphoon => 'ไต้ฝุ่น';

  @override
  String get radarOverlayMenuTooltip => 'ตัวเลือกชั้นเรดาร์';

  @override
  String get meshtasticNodes => 'โหนด';

  @override
  String get meshtasticSend => 'ส่ง';

  @override
  String get typhoonOverlayStormL7Tooltip =>
      'สนามลมระดับ 7 + รัศมีเฉลี่ย (ม่วง)';

  @override
  String get aedType => 'ประเภท';

  @override
  String get termsOfService => 'ข้อกำหนดในการให้บริการ';

  @override
  String get typhoonLegendCircle25 => 'วงพายุ (รุนแรง)';

  @override
  String get sponsorTitle => 'สนับสนุน DPIP';

  @override
  String get mapNavSatellite => 'ดาวเทียม';

  @override
  String homeRainTrendUpdated(String time) {
    return 'อัปเดต $time';
  }

  @override
  String get onboardingNext => 'ถัดไป';

  @override
  String get weatherRankingMergeTown => 'ตำบล';

  @override
  String get mapLayerMonitor => 'เครื่องตรวจแผ่นดินไหว';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'Threads ทางการของ DPIP';

  @override
  String get moreInstagram => 'Instagram ทางการของ DPIP';

  @override
  String get moreFacebook => 'เพจ Facebook ทางการของ DPIP';

  @override
  String get sponsorSubscriptions => 'แบบสมัครสมาชิก';

  @override
  String typhoonValueLon(String lon) {
    return '$lon°E';
  }

  @override
  String get skyTime => 'เวลาท้องฟ้า';

  @override
  String get weatherModeCloudy => 'มีเมฆมาก';

  @override
  String get skyTimeDusk => 'สนธยา';

  @override
  String get meshtasticFirmware => 'เฟิร์มแวร์';

  @override
  String get reportFilterDateEndNote => 'วันสิ้นสุด: 24:00 ของวันนั้น（ไทเป）';

  @override
  String get reportFilterSortMagnitude => 'ขนาด';

  @override
  String get meshtasticSilent => 'เงียบ';

  @override
  String get mapLayerCategoryEarthquake => 'แผ่นดินไหวและสึนามิ';

  @override
  String get mapLayerSatelliteB12 => 'Himawari Ozone (B12)';

  @override
  String get restroomCategoryOther => 'อื่น ๆ';

  @override
  String homeForecastHighLow(String high, String low) {
    return 'สูง $high°C · ต่ำ $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => 'เปิดการตั้งค่า';

  @override
  String get mapLegendExpand => 'คำอธิบาย';

  @override
  String get monitorIntensityRanking => 'อันดับความรุนแรงตามพื้นที่';

  @override
  String get eewNone => 'ขณะนี้ไม่มีการเตือนแผ่นดินไหวล่วงหน้า';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => 'ข่าวสารและการเตือนภัยสึนามิ';

  @override
  String get meshtasticLayerOptions => 'ตัวเลือกโหนด';

  @override
  String get onboardingAgreeContinue => 'ยอมรับและดำเนินการต่อ';

  @override
  String get commonRetry => 'ลองอีกครั้ง';

  @override
  String get meshtasticNodeId => 'รหัสโหนด';

  @override
  String reportDetailNumbered(String number) {
    return 'แผ่นดินไหวรู้สึกได้อย่างมีนัยสำคัญ หมายเลข $number';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => 'พร้อมรัศมีเฉลี่ย';

  @override
  String get disasterMapOverlayRestroomTooltip => 'แสดงห้องน้ำสาธารณะ';

  @override
  String get weatherRankingTitle => 'อันดับการสังเกต';

  @override
  String get homeRainTrendHeavySustained => 'ฝนตกหนักต่อเนื่องตลอดชั่วโมงหน้า';

  @override
  String get notifySectionTsunami => 'สึนามิ';

  @override
  String get restroomCategoryPark => 'สวนสาธารณะ';

  @override
  String get moreLinkOpenFailed => 'ไม่สามารถเปิดลิงก์ได้';

  @override
  String get themeDark => 'มืด';

  @override
  String get sponsorRestore => 'กู้คืนการซื้อ';

  @override
  String get meshtasticChannelWorking => 'กำลังตั้งค่าช่อง DPIP…';

  @override
  String get meshtasticRegionSwitch => 'สลับเป็นภูมิภาค TW';

  @override
  String get meshtasticTraffic => 'ปริมาณข้อมูล';

  @override
  String get mapLayerStyleBdTooltip =>
      'Dvorak BD curve — the stepped grayscale for tropical-cyclone intensity analysis';

  @override
  String get disasterMapOverlayAedTooltip => 'แสดงตำแหน่ง AED';

  @override
  String get mapLayerHumidity => 'ความชื้น';

  @override
  String get mapLayerSatelliteTransparentNight =>
      'กลางคืน = โปร่งใส เห็นแผนที่ฐาน';

  @override
  String get meshtasticScanning => 'กำลังสแกน…';

  @override
  String regionSelectFull(int max) {
    return 'บันทึกได้สูงสุด $max พื้นที่';
  }

  @override
  String get meshtasticNewMessages => 'ใหม่';

  @override
  String get meshtasticBatteryHistory => 'ประวัติแบตเตอรี่';

  @override
  String get meshtasticStatAvg => 'เฉลี่ย';

  @override
  String get meshtasticStatPeak => 'สูงสุด';

  @override
  String get meshtasticStatDrain => 'อัตราลด';

  @override
  String get meshtasticStatEta => 'คงเหลือ';

  @override
  String get meshtasticStatFull => 'เต็มใน';

  @override
  String get meshtasticStatTrend => 'แนวโน้ม';

  @override
  String get meshtasticStatCharging => 'กำลังชาร์จ';

  @override
  String get meshtasticStatStable => 'คงที่';

  @override
  String get meshtasticNodesTotal => 'ทั้งหมด';

  @override
  String get meshtasticNodesOnline => 'ออนไลน์';

  @override
  String get meshtasticRx => 'รับ';

  @override
  String get meshtasticTx => 'ส่ง';

  @override
  String get meshtasticNodesHistory => 'ประวัติจำนวนโหนด';

  @override
  String get meshtasticTrafficHistory => 'ประวัติทราฟฟิก';

  @override
  String meshtasticEtaHours(int n) {
    return '~$n ชม.';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '~$n วัน';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'เว็บไซต์ทางการของ ExpTech';

  @override
  String get navMore => 'เพิ่มเติม';

  @override
  String get meshtasticDpipChannel => 'ช่อง DPIP';

  @override
  String get disasterMapOverlaySectionLayers => 'ชั้น';

  @override
  String get mapLayerSatelliteB05 => 'Himawari Near-Infrared (B05)';

  @override
  String get typhoonLabelNe => 'NE';

  @override
  String get meshtasticCopied => 'คัดลอกข้อความแล้ว';

  @override
  String get reportListEmpty => 'ไม่มีรายงานแผ่นดินไหว';

  @override
  String get reportListEnd => 'สิ้นสุดรายการ';

  @override
  String get mapLayerSatelliteTruecolor => 'Himawari True Color';

  @override
  String get typhoonOverlaySectionExtra => 'เลเยอร์เสริม';

  @override
  String get eewSWave => 'คลื่น S';

  @override
  String get meshtasticBusyTitle => 'แอปอื่นกำลังใช้วิทยุเครื่องนี้อยู่';

  @override
  String get restroomCategoryCultural => 'สถานที่ทางวัฒนธรรม';

  @override
  String get typhoonLabelWind => 'ลมแรงสุดต่อเนื่องใกล้ศูนย์กลาง';

  @override
  String get radarGlobalOutlineHint => 'กรอบนอกของทุกประเทศ';

  @override
  String get notifyEvacuation => 'ข้อมูลภัยพิบัติ';

  @override
  String get typhoonLegendCircle15 => 'วงพายุ (แรง)';

  @override
  String get dataSectionAstronomy => 'ดาราศาสตร์';

  @override
  String get homeRainTrendLightSustained =>
      'ฝนตกเล็กน้อยต่อเนื่องตลอดชั่วโมงหน้า';

  @override
  String get commonError => 'เกิดข้อผิดพลาด';

  @override
  String get moonPhaseWaningCrescent => 'จันทร์เสี้ยวข้างแรม';

  @override
  String get meshtasticPower => 'พลังงาน';

  @override
  String get mapTimelineNow => 'ตอนนี้';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => 'หน้ารายงาน';

  @override
  String get trendRange7d => '7 วัน';

  @override
  String typhoonWarningAreas(String areas) {
    return 'พื้นที่: $areas';
  }

  @override
  String get rainIntervalSection => 'ช่วงเวลา';

  @override
  String get notifyTitle => 'การแจ้งเตือน';

  @override
  String get meshtasticTxPower => 'กำลัง TX';

  @override
  String get restroomCategoryLabel => 'หมวดหมู่';

  @override
  String get sponsorRestoring => 'กำลังกู้คืนการซื้อ…';

  @override
  String get sponsorIntro =>
      'DPIP มุ่งมั่นให้ข้อมูลการป้องกันภัยพิบัติแบบเรียลไทม์ โดยไม่มีโฆษณาหรือรูปแบบหารายได้อื่น การสนับสนุนของคุณช่วยให้เรารักษาเซิร์ฟเวอร์และพัฒนาต่อไปได้';

  @override
  String get typhoonLabelStormAvg => 'รัศมีเฉลี่ยลมโบฟอร์ต 10';

  @override
  String get restroomCategoryCommercial => 'สถานประกอบการพาณิชย์';

  @override
  String get aedRegion => 'พื้นที่';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return 'คาดว่าฝนจะหยุดในอีก $minutes นาที';
  }

  @override
  String get reportDetailInfo => 'รายละเอียด';

  @override
  String get mapNavWind => 'ทิศลม';

  @override
  String get windForecastOverlayMenuTooltip => 'ตัวเลือกชั้นพยากรณ์ลม';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute นาที';
  }

  @override
  String get rainInterval6h => '6 ชม.';

  @override
  String get restroomTypeUnspecified => 'ไม่ระบุ';

  @override
  String get typhoonOverlayProbabilityHint => 'ซ่อนกรวยคาดการณ์';

  @override
  String get mapLayerSatelliteGlobalOutline => 'เส้นขอบประเทศ';

  @override
  String get mapNavTemperature => 'อุณหภูมิ';

  @override
  String get typhoonLegendForecastPoint => 'จุดพยากรณ์';

  @override
  String get reportListYesterday => 'เมื่อวาน';

  @override
  String get moreSectionLinks => 'ลิงก์ที่เกี่ยวข้อง';

  @override
  String get feedOffline => 'การเชื่อมต่อขาดหาย';

  @override
  String freshnessSavedCopy(String age) {
    return 'เชื่อมต่อไม่ได้ · แสดงข้อมูลเมื่อ $ageที่แล้ว';
  }

  @override
  String get freshnessSavedCopyUnknownAge =>
      'เชื่อมต่อไม่ได้ · แสดงข้อมูลที่บันทึกไว้';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count นาที',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ชั่วโมง',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count วัน',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => 'กำลังเล่นซ้ำ';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => 'การแสดงผล';

  @override
  String get rainInterval3d => '3 วัน';

  @override
  String get defaultMapLayerSubtitle =>
      'แท็บแผนที่จะเปิดชั้นนี้ ไอคอนและป้ายนำทางด้านล่างจะเปลี่ยนตาม';

  @override
  String get aedDescription => 'หมายเหตุ';

  @override
  String get typhoonOverlayWeatherRadarTooltip =>
      'เรดาร์สะท้อนที่ใกล้เวลารายงานพายุไต้ฝุ่นที่สุด';

  @override
  String get onboardingPermLocationDesc => 'ส่งการเตือนภัยตามตำแหน่งที่คุณอยู่';

  @override
  String get mapLayerSatelliteB16 => 'Himawari CO₂ (B16)';

  @override
  String get homeActiveEventsEmpty => 'ไม่มีเหตุการณ์ที่ยังมีผล';

  @override
  String get typhoonLabelPosition => 'ตำแหน่งศูนย์กลาง';

  @override
  String get weatherRankingBy => 'เรียง';

  @override
  String get typhoonIntensityMild => 'พายุไต้ฝุ่นอ่อน';

  @override
  String get windForecastGlobalOutlineHint => 'กรอบนอกของทุกประเทศ';

  @override
  String get rainInterval1h => '1 ชม.';

  @override
  String get eewLocalIntensity => 'ประมาณ ณ ตำแหน่ง';

  @override
  String get mapLayerRadar => 'เรดาร์สะท้อนสังเคราะห์';

  @override
  String get restroomCategoryReligious => 'สถานที่ทางศาสนา';

  @override
  String get meshtasticRole => 'บทบาท';

  @override
  String get mapLayerSatelliteCloudCloudy => 'มีเมฆ';

  @override
  String get skyTimeSunrise => 'พระอาทิตย์ขึ้น';

  @override
  String get meshtasticJumpToLatest => 'ไปที่ล่าสุด';

  @override
  String get meshtasticNoMessages => 'ยังไม่มีข้อความ';

  @override
  String get onboardingPermNotifyDesc =>
      'ส่งการเตือนแผ่นดินไหว สภาพอากาศ และภัยพิบัติทันทีที่เกิดขึ้น';

  @override
  String get radarTownOutline => 'เส้นแบ่งเขตอำเภอ';

  @override
  String get mapLayerStyleSection => 'สไตล์สี';

  @override
  String get disasterMapOverlayMenuTooltip => 'ชั้นแผนที่ป้องกันภัย';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => 'เพิ่งได้ยิน';

  @override
  String get typhoonLabelSw => 'SW';

  @override
  String typhoonForecastLead(String hours) {
    return 'Forecast +$hours h';
  }

  @override
  String get changelogTypeStable => 'ทางการ';

  @override
  String get mapLayerSatelliteTransparentClear =>
      'ท้องฟ้าใส = โปร่งใส เห็นแผนที่ฐาน';

  @override
  String get mapOverlaySectionReference => 'เลเยอร์อ้างอิง';

  @override
  String get mapLayerSatelliteB02 => 'Himawari Green (B02)';

  @override
  String get weatherRankingEmpty => 'ไม่มีข้อมูลให้จัดอันดับ';

  @override
  String get notifySectionOther => 'อื่น ๆ';

  @override
  String get weatherRankingCurrent => 'ปัจจุบัน';

  @override
  String get weatherRankingLatest => 'ล่าสุด';

  @override
  String get weatherRankingPickTime => 'เลือกเวลาข้อมูล';

  @override
  String get weatherRankingRainMissingAt => 'ไม่มีข้อมูลฝนในเวลานี้';

  @override
  String weatherRankingMeta(String time, int count) {
    return 'เวลาข้อมูล: $time\n$count สถานี';
  }

  @override
  String get onboardingTermsAgree =>
      'ฉันได้อ่านและยอมรับข้อกำหนดการให้บริการแล้ว';

  @override
  String get mapLayerSatelliteTransparentNoVegetation =>
      'Below 0.1 = transparent (no vegetation)';

  @override
  String get notifyOptLocalIntensity4 => 'ความรุนแรงในพื้นที่ระดับ 4 ขึ้นไป';

  @override
  String get eewArrived => 'มาถึงแล้ว';

  @override
  String get meshtasticNoDevices => 'ไม่พบอุปกรณ์ Meshtastic';

  @override
  String get mapLayerCategoryLife => 'ชีวิตประจำวัน';

  @override
  String get reportFilterSortIntensity => 'ความเข้ม';

  @override
  String get meshtasticStateDisconnected => 'ตัดการเชื่อมต่อแล้ว';

  @override
  String get typhoonIntensityIntense => 'พายุไต้ฝุ่นรุนแรง';

  @override
  String get mapLayerOrderTitle => 'จัดเรียงเลเยอร์';

  @override
  String get mapLayerShow => 'แสดงเลเยอร์';

  @override
  String get mapLayerHide => 'ซ่อนเลเยอร์';

  @override
  String get mapLayerShowAll => 'แสดงทั้งหมด';

  @override
  String get mapLayerHideAll => 'ซ่อนทั้งหมด';

  @override
  String get dpmYes => 'ใช่';

  @override
  String get meshtasticNoHistory => 'ประวัติยังไม่พอ';

  @override
  String get reportDetailLocalIntensityUnavailable => 'ไม่มีข้อมูลความเข้ม';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => 'ความลึก';

  @override
  String get onboardingScrollHint => 'เลื่อนลงเพื่อดำเนินการต่อ';

  @override
  String get mapNavQpesums => 'พยากรณ์';

  @override
  String get notifyAdvisory => 'การแจ้งเตือนและประกาศสภาพอากาศ';

  @override
  String get reportFilterReset => 'รีเซ็ต';

  @override
  String get mapLayerSatelliteMndwi => 'Himawari MNDWI';

  @override
  String get typhoonOverlaySectionStorm => 'ลมพายุ';

  @override
  String get moonPhaseFull => 'พระจันทร์เต็มดวง';

  @override
  String meshtasticBinaryPayload(String size) {
    return 'ข้อมูลไบนารี · $size';
  }

  @override
  String get moonPhaseWaningGibbous => 'จันทร์นูนข้างแรม';

  @override
  String get replayEewWaiting => 'ยังไม่มีประกาศเตือนภัย ณ เวลานี้';

  @override
  String get replayEewRetrying =>
      'โหลดข้อมูลประกาศเตือนภัยไม่สำเร็จ กำลังลองใหม่';

  @override
  String get replayEewUnavailable =>
      'ไม่สามารถดึงข้อมูลประกาศเตือนภัยได้ชั่วคราว';

  @override
  String get replayEewNone => 'ไม่พบประกาศเตือนภัยในการเล่นซ้ำนี้';

  @override
  String get replayEewNoneDetail =>
      'สุ่มตรวจช่วงเริ่ม กลาง และสิ้นสุดของเหตุการณ์แล้ว';

  @override
  String get reportFilterIntensityInfoModernTitle => 'แบบใหม่ (ตั้งแต่ 2020)';

  @override
  String typhoonDataTime(String time) {
    return 'เวลาข้อมูล\n$time';
  }

  @override
  String get restroomTypeAccessible => 'ห้องน้ำคนพิการ';

  @override
  String get moreSectionAbout => 'เกี่ยวกับ';

  @override
  String get meshtasticSelectDevice => 'เลือกวิทยุ';

  @override
  String get onboardingIntroBody =>
      'DPIP คือเพื่อนคู่ใจด้านการป้องกันภัยพิบัติของคุณ รวมการเตือนแผ่นดินไหวล่วงหน้า รายงานแผ่นดินไหว สภาพอากาศ และข้อมูลภัยพิบัติต่าง ๆ ไว้ในที่เดียว และแจ้งเตือนคุณในช่วงเวลาสำคัญ\n\n• แผ่นดินไหว: การเตือนล่วงหน้า รายงานความรุนแรง และรายงานฉบับสมบูรณ์\n• สภาพอากาศ: ข้อความพายุฝนฟ้าคะนองแบบเรียลไทม์ และการแจ้งเตือนสภาพอากาศ\n• ข้อมูลสึนามิและภัยพิบัติ\n\nต่อไป เราจะขอให้คุณอ่านข้อกำหนดการให้บริการ และอนุญาตสิทธิ์บางอย่างเพื่อให้ DPIP สามารถปกป้องคุณได้แบบเรียลไทม์';

  @override
  String get shelterCapacityLabel => 'ความจุ';

  @override
  String get reportShareTitle => 'ภาพแผ่นดินไหวสำหรับแชร์';

  @override
  String get reportSharePreview => 'ตัวอย่างภาพแผ่นดินไหว';

  @override
  String get reportSharePreviewUpdating => 'กำลังอัปเดตตัวอย่างรูปภาพ';

  @override
  String get reportShareFormat => 'รูปแบบ';

  @override
  String get reportShareStoryFormat => 'สตอรี่';

  @override
  String get reportSharePostFormat => 'โพสต์โซเชียล';

  @override
  String get reportShareLandscapeFormat => 'ภาพแนวนอน';

  @override
  String get reportShareMapMode => 'แผนที่';

  @override
  String get reportShareTheme => 'รูปลักษณ์';

  @override
  String get reportShareFollowApp => 'ตามแอป';

  @override
  String get reportShareNoMap => 'ไม่มีแผนที่';

  @override
  String get reportShareCluster => 'กลุ่ม';

  @override
  String get reportShareStations => 'สถานี';

  @override
  String get reportShareTowns => 'เขตการปกครอง';

  @override
  String get reportDetailImageSaveSettingsRequired =>
      'อนุญาตให้เข้าถึงรูปภาพในการตั้งค่า แล้วลองบันทึกอีกครั้ง';

  @override
  String get reportDetailImageSaveRestricted =>
      'อุปกรณ์ของคุณจำกัดการเข้าถึงรูปภาพ';

  @override
  String get reportDetailImageSaveUnavailable =>
      'อุปกรณ์นี้ไม่รองรับการบันทึกลงในคลังรูปภาพ';

  @override
  String get reportShareInstagram => 'Instagram Stories';

  @override
  String get reportShareInstagramAccessibility => 'แชร์ไปยัง Instagram Stories';

  @override
  String get reportShareInstagramUnavailable =>
      'ขณะนี้ไม่สามารถใช้ Instagram Stories บนอุปกรณ์นี้ได้';

  @override
  String get reportShareInstagramOpened =>
      'เปิด Instagram แล้ว โปรดตรวจสอบรูปภาพในตัวแก้ไขสตอรี่';

  @override
  String get reportShareInstagramLaunchFailed =>
      'ไม่สามารถเปิด Instagram Stories ได้ โปรดลองอีกครั้ง';

  @override
  String get reportShareOtherMethods => 'วิธีแชร์อื่น ๆ';

  @override
  String get reportShareExporting => 'กำลังส่งออกรูปภาพ';

  @override
  String get reportShareSend => 'แชร์';

  @override
  String get reportShareCopy => 'คัดลอก';

  @override
  String get reportShareSave => 'บันทึก';

  @override
  String get reportShareCopied => 'คัดลอกรูปภาพแล้ว';

  @override
  String get reportShareCopyFailed => 'ไม่สามารถคัดลอกรูปภาพได้';

  @override
  String get reportShareUnsupportedLanguage =>
      'ขณะนี้ภาพสำหรับแชร์รองรับเฉพาะภาษาจีนตัวเต็ม (ไต้หวัน)';

  @override
  String get reportShareUnsupportedReport =>
      'รายงานนี้มีข้อมูลที่ผ่านการตรวจสอบไม่เพียงพอสำหรับสร้างภาพ';

  @override
  String get reportShareRendererUnavailable =>
      'เวอร์ชันนี้ไม่สามารถโหลดไลบรารีสร้างภาพได้';

  @override
  String get reportShareRendererIncompatible => 'ตัวเรนเดอร์ไม่รองรับรูปแบบนี้';

  @override
  String get reportShareCoverageTitle => 'อยู่นอกพื้นที่ที่แผนที่รองรับ';

  @override
  String get reportShareCoverageMessage =>
      'ขอบเขตแผนที่ของรายงานแผ่นดินไหวนี้อยู่นอกพื้นที่ที่รองรับ คุณยังสามารถแชร์ข้อมูลแผ่นดินไหวผ่านการ์ดข้อมูลได้';

  @override
  String get reportShareSwitchToInformationCard => 'เปลี่ยนเป็นการ์ดข้อมูล 4:5';

  @override
  String get reportShareTimeout => 'หมดเวลาสร้างภาพ โปรดลองอีกครั้ง';

  @override
  String get reportShareRenderFailed =>
      'ไม่สามารถสร้างภาพแผ่นดินไหวได้ โปรดลองอีกครั้ง';

  @override
  String get reportShareExportFailed =>
      'ไม่สามารถเปิดเมนูแชร์ของระบบได้ โปรดลองอีกครั้ง';

  @override
  String get reportDetailImage => 'ภาพรายงานแผ่นดินไหว';

  @override
  String get reportDetailIntensityMap =>
      'แผนที่เส้นความรุนแรงแผ่นดินไหวเท่ากัน';

  @override
  String get reportDetailPgaMap => 'แผนที่ความเร่งสูงสุดของพื้นดิน';

  @override
  String get reportDetailPgvMap => 'แผนที่ความเร็วสูงสุดของพื้นดิน';

  @override
  String get reportDetailIntensityMapUnavailable =>
      'ยังไม่มีแผนที่เส้นความรุนแรงแผ่นดินไหวเท่ากัน';

  @override
  String get reportDetailPgaMapUnavailable =>
      'ยังไม่มีแผนที่ความเร่งสูงสุดของพื้นดิน';

  @override
  String get reportDetailPgvMapUnavailable =>
      'ยังไม่มีแผนที่ความเร็วสูงสุดของพื้นดิน';

  @override
  String get reportDetailImageLoadFailed =>
      'โหลดรูปภาพไม่สำเร็จ โปรดลองอีกครั้ง';

  @override
  String get reportDetailImageRetry => 'ลองอีกครั้ง';

  @override
  String get meshtasticStateConfiguring => 'กำลังกำหนดค่า…';

  @override
  String get typhoonLabelGaleAvg => 'รัศมีเฉลี่ยลมโบฟอร์ต 7';

  @override
  String get onboardingPermNotify => 'การแจ้งเตือน';

  @override
  String get meshtasticClearMessages => 'ล้างข้อความ';

  @override
  String get meshtasticNotifyMessages => 'แจ้งเตือนข้อความใหม่';

  @override
  String get defaultMapLayerSettings => 'ชั้นแผนที่เริ่มต้น';

  @override
  String get mapRecenterTaiwanTitle => 'จัดไต้หวันไว้กึ่งกลาง';

  @override
  String get mapRecenterTaiwanSubtitle =>
      'แสดงไต้หวันทั้งเกาะทุกครั้งที่เปิดแผนที่';

  @override
  String get eewSourceSettings => 'แหล่งที่มาของ EEW';

  @override
  String get eewSourceSubtitle =>
      'เลือกหน่วยงานที่ต้องการแสดงการแจ้งเตือนแผ่นดินไหวล่วงหน้า';

  @override
  String get eewSourceAll => 'ทุกแหล่งที่มา';

  @override
  String get eewSourceAllDescription =>
      'แสดงการแจ้งเตือนแผ่นดินไหวล่วงหน้าจากทุกหน่วยงานที่เผยแพร่';

  @override
  String get eewSourceCwaOnly => 'เฉพาะ CWA เท่านั้น';

  @override
  String get eewSourceCwaOnlyDescription =>
      'แสดงเฉพาะการแจ้งเตือนที่เผยแพร่โดยสำนักงานอุตุนิยมวิทยากลางไต้หวัน (CWA) เท่านั้น';

  @override
  String get moreSectionNotify => 'การแจ้งเตือน';

  @override
  String get notifyUnavailable =>
      'การแจ้งเตือนแบบพุชยังไม่พร้อม — โปรดลองอีกครั้งในภายหลัง';

  @override
  String get mapLayerOrderReset => 'รีเซ็ตลำดับ';

  @override
  String get weatherRankingMergeCounty => 'อำเภอ/เมือง';

  @override
  String get moreSectionApp => 'ดาวน์โหลดแอป';

  @override
  String get moreSectionBeta => 'เวอร์ชันทดสอบ';

  @override
  String get moreAndroidBeta => 'เวอร์ชันทดอบ Android';

  @override
  String get moreTestFlight => 'เวอร์ชันทดอบ iOS (TestFlight)';

  @override
  String get moreSectionPartners => 'พันธมิตร';

  @override
  String get morePartnersNote =>
      'เรียงตามลำดับคู่ความร่วมมือ ขอบคุณบุคคลและบริษัทที่มีส่วนร่วมในการป้องกันภัยพิบัติ การสนับสนุนของพวกเขาทำให้ DPIP เกิดขึ้นได้';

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
      'มีระดับ 0–7 เท่านั้น ไม่แยก 5−/5+/6−/6+';

  @override
  String get mapLayerSatelliteSst => 'Himawari Sea Surface Temperature';

  @override
  String get qpesumsOverlayMenuTooltip => 'ตัวเลือกชั้นพยากรณ์น้ำฝน';

  @override
  String get mapTimelineFuture => 'อนาคต';

  @override
  String get typhoonLegendCircleAvg => 'รัศมีเฉลี่ย';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth km';
  }

  @override
  String get typhoonLabelSe => 'SE';

  @override
  String get radarTownOutlineHint => 'เส้นแบ่งย่อยกว่า';

  @override
  String eewCountdown(int seconds) {
    return '$seconds วินาที';
  }

  @override
  String get typhoonLabelGust => 'ลมกระโชกสูงสุด';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => 'ข้อกำหนดการใช้งาน';

  @override
  String get restroomTypeGenderNeutral => 'ห้องน้ำเป็นกลางทางเพศ';

  @override
  String get notifyThunderstorm => 'การแจ้งเตือนพายุฝนฟ้าคะนอง';

  @override
  String get skyTimeGolden => 'ช่วงเวลาทอง';

  @override
  String get moonAge => 'อายุจันทร์';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => 'เลือกพื้นที่เพื่อดูพยากรณ์';

  @override
  String get mapLayers => 'ชั้นข้อมูล';

  @override
  String get mapImmersive => 'แผนที่เต็มจอ';

  @override
  String get mapImmersiveExit => 'ออกจากโหมดเต็มจอ';

  @override
  String get meshtasticHardware => 'ฮาร์ดแวร์';

  @override
  String get languageSettings => 'ภาษา';

  @override
  String get language => 'ภาษา';

  @override
  String homeForecastFeelsLike(String temp) {
    return 'รู้สึกเหมือน $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => 'จัดให้ตรงเวลารายงาน';

  @override
  String get skyTimeDawn => 'รุ่งอรุณ';

  @override
  String get skyTimeAfternoon => 'ตอนบ่าย';

  @override
  String get meshtasticLastHeard => 'ได้ยินล่าสุด';

  @override
  String get typhoonWarningTitle => 'ประกาศเตือนไต้ฝุ่น';

  @override
  String get moreSourceCode => 'ซอร์สโค้ด';

  @override
  String get mapLayerCategoryWeather => 'การสังเกตสภาพอากาศ';

  @override
  String get mapLayerSatelliteB09 => 'Himawari Mid Water Vapour (B09)';

  @override
  String get windForecastTownOutlineHint => 'ตาข่ายที่ละเอียดกว่า';

  @override
  String get mapLayerSatelliteCloudmask => 'Himawari Cloud Mask';

  @override
  String get mapAppCopyCoordinates => 'คัดลอกพิกัด';

  @override
  String get reportFilterIntensityInfoIntro =>
      'CWA เปลี่ยนมาตรวัดเมื่อ 1 ม.ค. 2020 (เวลาไทเป)';

  @override
  String get mapNavEarthquake => 'แผ่นดินไหว';

  @override
  String get restroomGradeAverage => 'ปานกลาง';

  @override
  String get mapLayerSatelliteBtdCo2 => 'Himawari Cirrus / Cloud Height';

  @override
  String get onboardingPermBackgroundDesc =>
      'อนุญาต \"ทุกครั้ง\" เพื่อให้การเตือนภัยยังส่งถึงคุณได้แม้ปิดแอป';

  @override
  String get mapTimelineForecast => 'พยากรณ์';

  @override
  String get restroomTypeLabel => 'ประเภท';

  @override
  String get navEarthquake => 'แผ่นดินไหว';

  @override
  String get typhoonOverlayStormL10Tooltip =>
      'สนามลมระดับ 10 + รัศมีเฉลี่ย (เหลือง)';

  @override
  String get moonPhaseWaxingGibbous => 'จันทร์นูนข้างขึ้น';

  @override
  String get reportDetailTitle => 'รายงานแผ่นดินไหว';

  @override
  String get moreTremReport => 'รายงานการตรวจจับ TREM';

  @override
  String weatherDataTime(String station, String time) {
    return '$station · เวลาข้อมูล $time';
  }

  @override
  String get meshtasticNoNodes => 'ยังไม่พบโหนด';

  @override
  String get meshtasticViaMqtt => 'ผ่าน MQTT (อินเทอร์เน็ต)';

  @override
  String get radarCountyOutline => 'เส้นแบ่งเขตจังหวัด';

  @override
  String get commonClose => 'ปิด';

  @override
  String get restroomGradeLabel => 'ระดับ';

  @override
  String get rainIntervalNow => 'วันนี้';

  @override
  String get changelogCurrentVersion => 'ปัจจุบัน';

  @override
  String get typhoonLabelPressure => 'ความกดอากาศศูนย์กลาง';

  @override
  String get typhoonOverlayForecastCalloutsTooltip =>
      'แสดงการ์ดรายละเอียดจุดคาดการณ์เมื่อซูมเข้า';

  @override
  String get aedOpenRemark => 'หมายเหตุเวลาเปิด';

  @override
  String get onboardingPermsBody =>
      'เพื่อให้ DPIP แจ้งเตือนคุณได้ในทันทีที่เกิดภัยพิบัติ โปรดอนุญาตสิทธิ์ต่อไปนี้ คุณสามารถเปลี่ยนแปลงได้ทุกเมื่อในการตั้งค่าระบบ';

  @override
  String get typhoonOverlaySectionWeather => 'พื้นหลังสภาพอากาศ';

  @override
  String get notifyOptWeatherLocal => 'เฉพาะตำแหน่งปัจจุบัน';

  @override
  String get mapNavRain => 'ฝน';

  @override
  String get moonDays => 'วัน';

  @override
  String mapLegendUnit(String unit) {
    return 'หน่วย: $unit';
  }

  @override
  String get weatherModeClear => 'ท้องฟ้าแจ่มใส';

  @override
  String get meshtasticRadio => 'วิทยุ';

  @override
  String get commonEmpty => 'ไม่มีข้อมูล';

  @override
  String get mapLayerSatelliteB01 => 'Himawari Blue (B01)';

  @override
  String get meshtasticExternalPower => 'พลังงานภายนอก';

  @override
  String get moonPhaseLastQuarter => 'จันทร์กึ่งดวงข้างแรม';

  @override
  String get reportFilterOrderAsc => 'น้อย→มาก';

  @override
  String get reportFilterApply => 'ใช้';

  @override
  String get reportDetailImageUnavailable => 'ยังไม่มีภาพรายงาน';

  @override
  String get reportDetailImageSave => 'บันทึกรูปภาพ';

  @override
  String get reportDetailImageSaved => 'บันทึกไปยังรูปภาพแล้ว';

  @override
  String get reportDetailImageSaveFailed => 'บันทึกรูปภาพไม่สำเร็จ';

  @override
  String get reportDetailImageSavePermissionDenied =>
      'อนุญาตการเข้าถึงรูปภาพเพื่อบันทึก';

  @override
  String get reportDetailReplay => 'เล่นย้อนหลัง';

  @override
  String get mapLayerRestroom => 'ห้องน้ำสาธารณะ';

  @override
  String get restroomCategoryWelfare => 'สถานสงเคราะห์';

  @override
  String get restroomGradeExcellent => 'ดีเยี่ยม';

  @override
  String get meshtasticLastSent => 'ส่งล่าสุด';

  @override
  String get meshtasticName => 'ชื่อ';

  @override
  String get meshtasticScan => 'สแกน';

  @override
  String get mapLayerCategoryForecast => 'การพยากรณ์เชิงตัวเลข';

  @override
  String get meshtasticChannelFailed => 'ตั้งค่าช่อง DPIP ไม่สำเร็จ';

  @override
  String get themeSystem => 'ระบบ';

  @override
  String get mapLayerSatelliteNdvi => 'Himawari NDVI';

  @override
  String get typhoonLegendForecast => 'เส้นทางพยากรณ์';

  @override
  String typhoonValueHpa(String n) {
    return '$n hPa';
  }

  @override
  String get weatherPrecipitation => 'ปริมาณน้ำฝน';

  @override
  String get moonNextFullMoon => 'พระจันทร์เต็มดวงครั้งถัดไป';

  @override
  String get dpmSheetEmpty => 'แตะเครื่องหมายบนแผนที่เพื่อดูรายละเอียด';

  @override
  String get onboardingSkipLeave => 'ข้ามไปก่อน';

  @override
  String get aedPlaceDesc => 'ตำแหน่งติดตั้ง';

  @override
  String get onboardingSkipTitle => 'ยังไม่ได้ให้สิทธิ์';

  @override
  String get restroomTypeFamily => 'ห้องน้ำครอบครัว';

  @override
  String typhoonValueKm(String n) {
    return '$n km';
  }

  @override
  String get onboardingPermBattery => 'ยกเว้นการประหยัดแบตเตอรี่';

  @override
  String get typhoonLabelNw => 'NW';

  @override
  String get moonPhaseWaxingCrescent => 'จันทร์เสี้ยวข้างขึ้น';

  @override
  String get restroomCategoryLeisure => 'สถานที่พักผ่อนหย่อนใจ';

  @override
  String get mapLayerTemperature => 'อุณหภูมิ';

  @override
  String get aedCategory => 'หมวดหมู่';

  @override
  String get meshtasticChannels => 'ช่อง';

  @override
  String get monitorSpectrogramHint => 'แผ่นดินไหวหรือเปล่า? ดูสเปกโตรแกรม';

  @override
  String get monitorWaiting => 'กำลังรอข้อมูล…';

  @override
  String get typhoonOverlayForecastCallouts => 'คำอธิบายจุดคาดการณ์';

  @override
  String get reportDetailEpicenter => 'พิกัดศูนย์กลาง';

  @override
  String get meshtasticVoltage => 'แรงดันไฟฟ้า';

  @override
  String get mapLayerMeshtasticSubtitle => 'โหนดเมช LoRa ที่วิทยุได้ยิน';

  @override
  String get mapLayerWind => 'ลม';

  @override
  String get reportDetailMagnitude => 'ขนาดแผ่นดินไหว';

  @override
  String get reportDetailAreaIntensity => 'ความเข้มแยกตามพื้นที่';

  @override
  String get rainInterval12h => '12 ชม.';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => 'เครื่องเฝ้าระวังการสั่นสะเทือนรุนแรง';

  @override
  String get onboardingStart => 'เริ่มใช้งาน';

  @override
  String sponsorPerMonth(String price) {
    return '$price / เดือน';
  }

  @override
  String get mapLayerPressure => 'ความกดอากาศ';

  @override
  String get mapLayerSatelliteB04 => 'Himawari Near-Infrared (B04)';

  @override
  String get mapLayerSatelliteTransparentZero =>
      'ค่าต่างเป็นศูนย์ = โปร่งใส (ไม่มีสัญญาณ)';

  @override
  String get shelterIndoorLabel => 'การอพยพในอาคาร';

  @override
  String get notifyOptOff => 'ปิด';

  @override
  String get reportFilterSortTime => 'เวลา';

  @override
  String get mapLayerSatelliteCloudProbablyClear => 'น่าจะปลอดโปร่ง';

  @override
  String get weatherModeThunderstorm => 'พายุฝนฟ้าคะนอง';

  @override
  String get homeViewOnMap => 'ดูบนแผนที่';

  @override
  String get reportFilterIntensityInfoLegacyTitle => 'แบบเก่า (ก่อน 2020)';

  @override
  String get typhoonLabelSpeed => 'ความเร็วเคลื่อนที่';

  @override
  String mapAppOpenFailed(String app) {
    return 'ไม่สามารถเปิด $app ได้';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB composite (สูตร JMA)';

  @override
  String get meshtasticReceived => 'รับแล้ว';

  @override
  String get weatherRankingExtremeLow => 'ต่ำสุดวันนี้';

  @override
  String get mapLayerSatelliteB10 => 'Himawari Lower Water Vapour (B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => 'น่าจะมีเมฆ';

  @override
  String get mapLayerSatelliteTransparentNoWater =>
      '≤ 0 = transparent (no water)';

  @override
  String get shelterCategoryLabel => 'ประเภทภัยพิบัติ';

  @override
  String get meshtasticStateConnecting => 'กำลังเชื่อมต่อ…';

  @override
  String get moonTitle => 'ดวงจันทร์';

  @override
  String get weatherRankingGust => 'ลมกระโชก';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => 'สถานะเซิร์ฟเวอร์';

  @override
  String get notifySectionWeather => 'สภาพอากาศ';

  @override
  String get meshtasticPreset => 'โหมดโมเด็ม';

  @override
  String get dataSectionSeismic => 'แผ่นดินไหว';

  @override
  String get changelogBodyEmpty => 'ไม่มีคำอธิบายสำหรับรุ่นนี้';

  @override
  String get changelogOpenOnGitHub => 'ดูบน GitHub';

  @override
  String get radarGlobalOutline => 'เส้นแบ่งเขตประเทศ';

  @override
  String get notifyEew => 'การเตือนแผ่นดินไหวฉุกเฉิน';

  @override
  String get regionNationwide => 'ทั่วประเทศ';

  @override
  String get regionCurrent => 'ตำแหน่ง';

  @override
  String get meshtasticNotConnected => 'ยังไม่ได้เชื่อมต่อกับวิทยุ';

  @override
  String get weatherModeSnow => 'หิมะตก';

  @override
  String get mapLayerMeshtastic => 'โหนด Meshtastic';

  @override
  String get moreDeveloper => 'ข้อมูลดีบัก';

  @override
  String get mapLayerSatelliteB14 => 'Himawari Longwave Infrared (B14)';

  @override
  String get meshtasticChannelUse => 'การใช้ช่อง';

  @override
  String get mapNavLightning => 'ฟ้าผ่า';

  @override
  String get homeForecastEmpty => 'ไม่มีข้อมูลพยากรณ์';

  @override
  String get sponsorOneTime => 'สนับสนุนครั้งเดียว';

  @override
  String get mapLayerSatelliteBtdSplit => 'Himawari Split Window';

  @override
  String get onboardingPermBackground => 'ตำแหน่งที่ตั้งเบื้องหลัง';

  @override
  String get aedEmergencyPhone => 'โทรศัพท์ฉุกเฉิน';

  @override
  String get dpmOpenInMaps => 'เปิดในแผนที่';

  @override
  String get meshtasticNotifyNodes => 'แจ้งเตือนโหนดใหม่';

  @override
  String get onboardingPermCriticalDesc =>
      'ให้การเตือนแผ่นดินไหวที่เป็นอันตรายถึงชีวิตส่งเสียงได้ แม้อยู่ในโหมดเงียบหรือโหมดห้ามรบกวน';

  @override
  String get mapLayerSatelliteTransparentWarm =>
      'ท้องฟ้าใส (ปลายอุ่น) = โปร่งใส เห็นแผนที่ฐาน';

  @override
  String get meshtasticSent => 'ส่งแล้ว';

  @override
  String get homeForecastTitle => 'พยากรณ์ 24 ชั่วโมง';

  @override
  String get typhoonLegendWarningAreas => 'พื้นที่เตือนภัย';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return 'ซ่อน $count รายการ';
  }

  @override
  String get notifyOptLocalIntensity1 => 'ความรุนแรงในพื้นที่ระดับ 1 ขึ้นไป';

  @override
  String get mapTimelinePast => 'อดีต';

  @override
  String get restroomTypeFemale => 'ห้องน้ำหญิง';

  @override
  String get reportListToday => 'วันนี้';

  @override
  String get meshtasticTapNode => 'แตะโหนดเพื่อดูรายละเอียด';

  @override
  String get commonLoading => 'กำลังโหลด…';

  @override
  String get typhoonIntensityModerate => 'พายุไต้ฝุ่นปานกลาง';

  @override
  String get mapLayerSatelliteAsh => 'Himawari Ash';

  @override
  String get rainInterval3h => '3 ชม.';

  @override
  String get mapLayerCategorySatellite => 'ดาวเทียม';

  @override
  String get meshtasticChannelReady => 'ช่อง DPIP พร้อมแล้ว';

  @override
  String get mapLayerSatelliteNightmicrophysics =>
      'Himawari Night Microphysics';

  @override
  String get typhoonIntensityTd => 'ดีเปรสชันเขตร้อน';

  @override
  String get reportFilterDate => 'วันที่';

  @override
  String get sponsorRestoreUnavailable =>
      'ไม่สามารถเชื่อมต่อร้านค้าได้ โปรดลองอีกครั้งภายหลัง';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => 'ยังไม่มีพื้นที่ที่บันทึกไว้';

  @override
  String get onboardingPermBatteryDesc =>
      'อนุญาตให้ DPIP ทำงานเบื้องหลังอย่างต่อเนื่อง เพื่อไม่ให้การเตือนภัยล่าช้าหรือพลาดไป';

  @override
  String get mapNavDisaster => 'ป้องกันภัย';

  @override
  String get radarScanRangeSubtitle =>
      'แสดงพื้นที่ที่เรดาร์ทั้งสี่ตรวจวัดได้จริง';

  @override
  String get aedHoursSunday => 'เวลาวันอาทิตย์';

  @override
  String get reportDetailOriginTime => 'เวลาเกิดเหตุ';

  @override
  String get trendNoData => 'ไม่มีข้อมูลแนวโน้ม';

  @override
  String get onboardingPermLocation => 'ตำแหน่งที่ตั้ง';

  @override
  String get moreDiscord => 'ชุมชน Discord';

  @override
  String get mapNavPressure => 'ความกดอากาศ';

  @override
  String get mapLayerSatelliteB13 => 'Himawari Infrared (B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => 'ยังไม่มีบันทึกการเผยแพร่';

  @override
  String get reportFilterDateStartNote => 'วันเริ่ม: 00:00 ของวันนั้น（ไทเป）';

  @override
  String get eewTitle => 'การเตือนแผ่นดินไหวล่วงหน้า';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return 'เลือกแล้ว $count/$max';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'Himawari SO₂ / Cloud Phase';

  @override
  String get meshtasticStateError => 'ข้อผิดพลาด';

  @override
  String get weatherModeOvercast => 'ฟ้าปิด';

  @override
  String get reportDetailDepth => 'ความลึกจุดศูนย์กลาง';

  @override
  String get typhoonOverlayWarningTooltip =>
      'ไฮไลต์จังหวัดที่อยู่ใต้คำเตือนพายุไต้ฝุ่น';

  @override
  String get reportFilterDatePick => 'เลือกวันที่';

  @override
  String get onboardingSkipStay => 'กลับไปให้สิทธิ์';

  @override
  String get commonFetchFailed => 'ไม่สามารถโหลดข้อมูลได้ โปรดลองอีกครั้ง';

  @override
  String get shelterOutdoorLabel => 'การอพยพกลางแจ้ง';

  @override
  String get meshtasticStateConnected => 'เชื่อมต่อแล้ว';

  @override
  String get mapNavRadar => 'เรดาร์';

  @override
  String get mapLayerSatelliteCloudClear => 'ปลอดโปร่ง';

  @override
  String eewSummary(String magnitude, String depth) {
    return 'ขนาด $magnitude · ความลึก $depth กม.';
  }

  @override
  String get locationBannerPermission =>
      'ยังไม่ได้อนุญาตสิทธิ์ตำแหน่งที่ตั้ง — ไม่สามารถส่งการเตือนภัยเฉพาะพื้นที่ของคุณได้';

  @override
  String get typhoonOverlayWeatherNoneTooltip =>
      'ไม่มีพื้นหลังเรดาร์หรืออินฟราเรด';

  @override
  String get radarCountyOutlineHint => 'วาดทับภาพเอคโค';

  @override
  String get windForecastCountyOutlineHint => 'วาดทับบนสนามลม';

  @override
  String get homeRainTrendTitle => 'ฝนชั่วโมงถัดไป';

  @override
  String get moonPhaseFirstQuarter => 'จันทร์กึ่งดวงข้างขึ้น';

  @override
  String get mapLayerCategoryTyphoon => 'พายุไต้ฝุ่น';

  @override
  String get meshtasticUtilization => 'เวลาออกอากาศ (24 ชม.)';

  @override
  String get restroomTypeMixed => 'ห้องน้ำรวม';

  @override
  String get restroomGradeGood => 'ดี';

  @override
  String get notifyTsunami => 'ข้อมูลสึนามิ';

  @override
  String get navData => 'ข้อมูล';

  @override
  String get mapLayerSatelliteBtdWvirw => 'Himawari Overshooting Top';

  @override
  String get meshtasticReadingAge => 'เวลาวัดค่า';

  @override
  String get mapAppCallFailed => 'อุปกรณ์นี้ไม่สามารถโทรออกได้';

  @override
  String get reportFilterAny => 'ทั้งหมด';

  @override
  String get weatherRankingMergeTo => 'รวม';

  @override
  String get notifyIntensity => 'รายงานความรุนแรงแผ่นดินไหว';

  @override
  String get rainIntervalMenu => 'ช่วงสะสม';

  @override
  String get reportDetailLocalFelt => 'แผ่นดินไหวรู้สึกได้เฉพาะพื้นที่';

  @override
  String get meshtasticDevice => 'อุปกรณ์';

  @override
  String get onboardingGrant => 'อนุญาต';

  @override
  String get weatherModeRain => 'ฝนตก';

  @override
  String get shelterVulnerableOkLabel => 'เหมาะกับผู้เปราะบาง';

  @override
  String get stationSheetEmpty => 'แตะสถานีเพื่อดูค่าที่วัดได้';

  @override
  String get typhoonLegendProbability => 'โอกาสกระทบ';

  @override
  String get reportFilterMagnitude => 'ขนาด';

  @override
  String get skyTimeMorning => 'ตอนเช้า';

  @override
  String get experimentalFeatures => 'ฟีเจอร์ทดลอง';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'แตะอีก $count ครั้งเพื่อแสดงตัวเลือกที่ซ่อนอยู่ใน \"ฟีเจอร์ทดลอง\"',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone =>
      'ตัวเลือกที่ซ่อนอยู่แสดงใน \"ฟีเจอร์ทดลอง\" แล้ว';

  @override
  String get experimentalUnlockAlready =>
      'ตัวเลือกที่ซ่อนอยู่แสดงใน \"ฟีเจอร์ทดลอง\" อยู่แล้ว';

  @override
  String get onboardingTermsBody =>
      'โปรดอ่านข้อควรทราบต่อไปนี้ก่อนใช้งาน DPIP:\n\n• ข้อมูลทั้งหมดควรยึดตามเนื้อหาที่เผยแพร่โดยกรมอุตุนิยมวิทยากลาง (CWA) เป็นหลัก\n\n• ขึ้นอยู่กับสภาพเครือข่าย เซิร์ฟเวอร์ แอปพลิเคชัน และแหล่งข้อมูลต้นทาง อาจมีความเป็นไปได้ที่จะไม่ได้รับข้อมูล เราพยายามอย่างเต็มที่เพื่อหลีกเลี่ยงกรณีเช่นนี้ แต่ไม่สามารถรับประกันได้ว่าจะไม่เกิดขึ้น\n\n• การสั่นสะเทือนอย่างรุนแรงอาจมาถึงตำแหน่งของคุณก่อนการแจ้งเตือน\n\n• การเตือนแผ่นดินไหวล่วงหน้าเป็นผลจากการคำนวณอย่างรวดเร็ว ซึ่งอาจมีความคลาดเคลื่อนสูง โปรดทำความเข้าใจและใช้งานด้วยความระมัดระวัง\n\n• พฤติกรรมใด ๆ ที่ไม่ได้รับการรับรองจากหน่วยงานราชการอาจมีความเสี่ยงทางกฎหมาย โปรดปฏิบัติตามระเบียบที่เกี่ยวข้องทั้งหมด\n\nนอกจากนี้ เพื่อให้บริการการเตือนภัยเฉพาะพื้นที่ บริการนี้จะเก็บรวบรวมและอัปโหลดตำแหน่งโดยประมาณและตัวระบุการแจ้งเตือนแบบพุชของคุณ — ทั้งขณะทำงานเบื้องหน้าและเบื้องหลัง — เพื่อใช้ตัดสินว่าจะส่งการเตือนใดให้คุณเท่านั้น\n\nการแตะ \"ยอมรับและดำเนินการต่อ\" ถือว่าคุณได้อ่าน เข้าใจ และยอมรับข้อความข้างต้นแล้ว';

  @override
  String get reportFilterTitle => 'ตัวกรอง';

  @override
  String get onboardingPermCritical => 'การแจ้งเตือนสำคัญ';

  @override
  String get onboardingPermUrgentAndroid => 'การแจ้งเตือนสำคัญในโหมดห้ามรบกวน';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      'ตรวจสอบแต่ละช่องการแจ้งเตือนสำคัญเพื่อให้ Android อนุญาตในโหมดห้ามรบกวน โหมดเงียบ ระดับเสียง และโหมดปัจจุบันยังคงมีผล';

  @override
  String get permissionGuideUrgentAndroid =>
      'ในการตั้งค่าช่อง ให้เลือกว่าจะอนุญาตให้การแจ้งเตือนนี้ขัดจังหวะโหมดห้ามรบกวนหรือไม่ แล้วกลับมาที่ DPIP';

  @override
  String get urgentNotificationBypassesDnd => 'อนุญาตระหว่างโหมดห้ามรบกวน';

  @override
  String get urgentNotificationFollowsDnd => 'ทำตามโหมดห้ามรบกวน';

  @override
  String trendCumulativeTotal(String total) {
    return 'สะสม $total มม.';
  }

  @override
  String get languageName => 'ไทย';

  @override
  String get reportListEmptyFiltered => 'ไม่มีรายงานที่ตรงกับเงื่อนไข';

  @override
  String get meshtasticExcludeMqtt => 'ซ่อนโหนด MQTT';

  @override
  String get mapNavTyphoon => 'ไต้ฝุ่น';

  @override
  String get weatherModeSand => 'ฝุ่นทราย';

  @override
  String get notifyReport => 'รายงานแผ่นดินไหว';

  @override
  String get mapAppCoordinatesCopied => 'คัดลอกพิกัดแล้ว';

  @override
  String get skyTimeNight => 'กลางคืน';

  @override
  String get sponsorRecommended => 'แนะนำ';

  @override
  String get mapLayerSatelliteB15 => 'Himawari Longwave Infrared (B15)';

  @override
  String get weatherRankingWind => 'ความเร็วลม';

  @override
  String get feedStale => 'ข้อมูลอาจล้าสมัย';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · แรง $level';
  }

  @override
  String get navHome => 'หน้าแรก';

  @override
  String get meshtasticRegionLabel => 'ภูมิภาค';

  @override
  String get mapLayerSatelliteCloudtop => 'Himawari Cloud Top Temperature';

  @override
  String get moonTimelineCaption => 'ข้างขึ้นข้างแรม';

  @override
  String get openSourceLicenses => 'ใบอนุญาตโอเพนซอร์ส';

  @override
  String get reportFilterSortDepth => 'ความลึก';

  @override
  String mapTimelineDataTime(String time) {
    return 'เวลาข้อมูล $time';
  }

  @override
  String get mapTimelineSemanticsLabel => 'ไทม์ไลน์';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time, $date';
  }

  @override
  String get radarScanRange => 'แสดงขอบเขตการสแกน';

  @override
  String get meshtasticHopLimit => 'จำนวนฮอปสูงสุด';

  @override
  String get weatherRankingExtremeHigh => 'สูงสุดวันนี้';

  @override
  String get sponsorPrivacy => 'นโยบายความเป็นส่วนตัว';

  @override
  String get reportDetailLocalIntensity => 'ความเข้มที่ตำแหน่งของคุณ';

  @override
  String get mapLayerSatelliteNaturalcolor => 'Himawari Natural Color';

  @override
  String get meshtasticAirtime => 'เวลาออกอากาศ (TX)';

  @override
  String shelterCapacityValue(int n) {
    return '$n คน';
  }

  @override
  String lightningLegendCc(int minutes) {
    return 'เมฆสู่เมฆ · $minutes นาที';
  }

  @override
  String get meshtasticSendHint => 'ข้อความที่จะส่ง';

  @override
  String monitorDelay(String value) {
    return 'หน่วงเวลา $value ms';
  }

  @override
  String get dpmNo => 'ไม่ใช่';

  @override
  String get mapLayerSatelliteB08 => 'Himawari Upper Water Vapour (B08)';

  @override
  String get meshtasticReconnecting => 'กำลังเชื่อมต่อใหม่…';

  @override
  String get radarTownOutlineSubtitle =>
      'ทำให้เส้นแบ่งเขตอำเภอยังอ่านออกใต้ภาพเอคโคเรดาร์';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip =>
      'อินฟราเรดที่ใกล้เวลารายงานพายุไต้ฝุ่นที่สุด';

  @override
  String get radarScanRangeHint => 'นอกกรอบคือไม่ได้ตรวจวัด';

  @override
  String typhoonPickerTd(String no) {
    return 'ดีเปรสชันเขตร้อน TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'Himawari Water Vapour';

  @override
  String get regionAddButton => 'เพิ่มพื้นที่';

  @override
  String get regionSearchHint => 'ค้นหาจังหวัด เมือง หรือตำบล';

  @override
  String get regionSearchEmpty => 'ไม่พบจังหวัด เมือง หรือตำบลที่ตรงกัน';

  @override
  String get regionSearchTownHint => 'ค้นหาตำบล';

  @override
  String get regionSearchTownEmpty => 'ไม่พบตำบลที่ตรงกัน';

  @override
  String get regionSearchTownsHeader => 'ตำบล';

  @override
  String get displaySettings => 'การแสดงผล';

  @override
  String get restroomGradePoor => 'ต่ำกว่ามาตรฐาน';

  @override
  String get restroomCategoryTourist => 'แหล่งท่องเที่ยว';

  @override
  String get locationBannerServiceOff =>
      'บริการระบุตำแหน่งถูกปิด — ไม่สามารถส่งการเตือนภัยเฉพาะพื้นที่ของคุณได้';

  @override
  String get mapLayerStyleTooltip => 'สไตล์สี';

  @override
  String lightningLegendCg(int minutes) {
    return 'เมฆสู่พื้น · $minutes นาที';
  }

  @override
  String get skyTimeAuto => 'อัตโนมัติ';

  @override
  String get appLogs => 'บันทึกแอป';

  @override
  String get feedConnecting => 'กำลังเชื่อมต่อ…';

  @override
  String get notifyBannerDisabled =>
      'ปิดการแจ้งเตือนอยู่ — คุณจะไม่ได้รับการเตือนภัยพิบัติ';

  @override
  String get weatherHumidity => 'ความชื้น';

  @override
  String typhoonValueMs(String n) {
    return '$n m/s';
  }

  @override
  String homeForecastHumidity(String value) {
    return 'ความชื้น $value%';
  }

  @override
  String get meshtasticBusyBody =>
      'ตัดการเชื่อมต่อวิทยุในแอป Meshtastic อื่นก่อน วิทยุเครื่องเดียวที่ใช้สองแอปจะแย่งข้อความกัน บางข้อความอาจหายไป';

  @override
  String get meshtasticChannelNoSlot => 'ไม่มีช่องว่าง — ปล่อยช่องหนึ่งบนวิทยุ';

  @override
  String get restroomCategoryTransport => 'การคมนาคม';

  @override
  String get meshtasticBattery => 'แบตเตอรี่';

  @override
  String get meshtasticDistance => 'ระยะทาง';

  @override
  String get meshtasticSnrTrend => 'แนวโน้มสัญญาณ (SNR)';

  @override
  String get meshtasticBatteryTrend => 'แนวโน้มแบตเตอรี่';

  @override
  String get typhoonOverlayMenuTooltip => 'ตัวเลือกเลเยอร์พายุไต้ฝุ่น';

  @override
  String get mapLayerSatelliteBtdOzone => 'Himawari Tropopause';

  @override
  String meshtasticRegionMismatch(String region) {
    return 'ภูมิภาคของวิทยุคือ $region — DPIP ต้องการ TW';
  }

  @override
  String get notifySectionEarthquake => 'แผ่นดินไหว';

  @override
  String get mapLayerDisasterMap => 'แผนที่ป้องกันภัย';

  @override
  String get weatherModeFog => 'หมอกหนา';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => 'JMA grayscale — ยิ่งเย็นยิ่งขาว';

  @override
  String get moreAnnouncements => 'ประกาศ';

  @override
  String get moreTagline => 'แพลตฟอร์มรวมข้อมูลป้องกันภัยพิบัติ';

  @override
  String get moreVersionStable => 'เวอร์ชันเต็ม';

  @override
  String get moreVersionNotes => 'อัปเดตนี้';

  @override
  String get moreVersionNotesHighlightsSubtitle =>
      'สิ่งที่เปลี่ยนไปในเวอร์ชันนี้';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train สรุปสำคัญ';
  }

  @override
  String get releaseHighlightsTabNormal => 'สำหรับผู้ใช้';

  @override
  String get releaseHighlightsTabAdvanced => 'เจาะลึก';

  @override
  String get releaseHighlightsEmpty => 'ยังไม่มีเนื้อหา';

  @override
  String get releaseHighlightsPrev => 'ก่อนหน้า';

  @override
  String get releaseHighlightsNext => 'ถัดไป';

  @override
  String get releaseHighlightsDone => 'เสร็จสิ้น';

  @override
  String get releaseHighlightsSeeNotes => 'ดูบันทึกทั้งหมด';

  @override
  String get moreVersionNotesEmpty => 'ไม่พบประวัติการอัปเดตสำหรับบิลด์นี้';

  @override
  String get reportNotFound => 'ไม่พบรายงานแผ่นดินไหวนี้';

  @override
  String get moreVersionSnapshot => 'เวอร์ชันทดสอบ';

  @override
  String get mapLayerSatelliteTransparentNoData =>
      'No data (land) = transparent';

  @override
  String get restroomCategoryGovernment => 'สำนักงานราชการ';

  @override
  String get typhoonLegendCurrent => 'ศูนย์กลางปัจจุบัน';

  @override
  String get aedAddress => 'ที่อยู่';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => 'เบต้า';

  @override
  String get reportFilterIntensityInfoModernBody =>
      'ระดับ 0–4, 5−, 5+, 6−, 6+, 7 แถบตัวกรองใช้แบบใหม่ เหตุการณ์เก่าในรายการยังแสดงป้ายแบบเก่า';

  @override
  String get typhoonOverlayWeatherNone => 'ไม่มี';

  @override
  String get mapLayerStyleGray => 'ระดับสีเทา (JMA)';

  @override
  String get weatherModeAuto => 'อัตโนมัติ';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto ($mode)';
  }

  @override
  String get typhoonLabelProbCircle => 'วงกลมความน่าจะเป็น 70%';

  @override
  String get notifyOptAll => 'รับทั้งหมด';

  @override
  String get displayTheme => 'ธีม';

  @override
  String get mapLayerSatelliteB07 => 'Himawari Shortwave Infrared (B07)';

  @override
  String get typhoonLabelDirection => 'ทิศทางการเคลื่อนที่';

  @override
  String get regionManageTitle => 'พื้นที่ที่ใช้บ่อย';

  @override
  String get regionSaveNote =>
      'การแจ้งเตือนจะส่งตามตำแหน่ง GPS หรือตำแหน่งที่ตั้งเอง พื้นที่ที่ใช้บ่อยมีไว้ดูข้อมูลเท่านั้น ไม่ส่งผลต่อการส่งการแจ้งเตือน โปรดตั้งตำแหน่งให้ตรงกับตำแหน่งจริงเพื่อไม่ให้พลาดการแจ้งเตือนในพื้นที่';

  @override
  String get typhoonLegendCone => 'กรวยพยากรณ์';

  @override
  String get moreCwaEew =>
      'การเตือนแผ่นดินไหวล่วงหน้าของกรมอุตุนิยมวิทยากลาง (CWA)';

  @override
  String get onboardingPermsTitle => 'การอนุญาตสิทธิ์';

  @override
  String get mapLayerStyleJma => 'การเพิ่มคอนทราสต์กลุ่มเมฆ (JMA)';

  @override
  String get rainInterval10m => '10 นาที';

  @override
  String get meshtasticConnectAnyway => 'เชื่อมต่อต่อไป';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'Himawari Near-Infrared (B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance =>
      'สะท้อนต่ำ / กลางคืน = โปร่งใส เห็นแผนที่ฐาน';

  @override
  String chartHourLabel(int hour) {
    return '$hourน.';
  }

  @override
  String get mapLayerShelter => 'ศูนย์อพยพ';

  @override
  String get typhoonOverlayProbabilityTooltip =>
      'แสดงความน่าจะเป็นถูกพายุโจมตี (ซ่อนกรวยคาดการณ์)';

  @override
  String get mapLayerSatelliteNdwi => 'Himawari NDWI';

  @override
  String get disasterMapOverlayShelterTooltip => 'แสดงศูนย์อพยพ';

  @override
  String get mapNavHumidity => 'ความชื้น';

  @override
  String get reportDetailSortByIntensity => 'เรียงตามความเข้ม';

  @override
  String get homeRainTrendNoData => 'ไม่มีข้อมูล';

  @override
  String get mapLayerCategoryRadar => 'เรดาร์';

  @override
  String get meshtasticShortName => 'ชื่อสั้น';

  @override
  String get mapLayerSatelliteAirmass => 'Himawari Airmass';

  @override
  String get dataSectionWeather => 'อากาศ';

  @override
  String get aedHoursWeekday => 'เวลาวันธรรมดา';

  @override
  String get homeActiveEventsTitle => 'เหตุการณ์ที่ยังมีผล';

  @override
  String get faq => 'คำถามที่พบบ่อย';

  @override
  String eewSerial(int serial) {
    return 'รายงาน $serial';
  }

  @override
  String get reportFilterSort => 'เรียงลำดับ';

  @override
  String get meshtasticRegionConfirm =>
      'สลับวิทยุนี้เป็นภูมิภาค TW หรือไม่ วิทยุจะรีสตาร์ทและตัดการเชื่อมต่อชั่วครู่ และทุกช่องอื่นจะย้ายไปด้วย';

  @override
  String get dataEarthquakeSubtitle => 'รายงานแผ่นดินไหว';

  @override
  String get typhoonNoActive => 'ไม่มีไต้ฝุ่น';

  @override
  String get mapLayerSatelliteB11 => 'Himawari SO₂ / Cloud Phase (B11)';

  @override
  String get navEvents => 'เหตุการณ์';

  @override
  String get onboardingTermsTitle => 'ข้อกำหนดการให้บริการ';

  @override
  String get mapOsmOverlay => 'แผนที่แบบละเอียด';

  @override
  String get mapOsmOverlayHint => 'แสดงถนน อาคาร และชื่อสถานที่อย่างละเอียด';

  @override
  String get mapOsmDetails => 'รายละเอียดเลเยอร์';

  @override
  String get moreDataSources => 'แหล่งข้อมูล';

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
    return 'เปิดใช้งาน $enabled จากทั้งหมด $total เลเยอร์';
  }

  @override
  String get mapOsmSurface => 'พื้นผิว';

  @override
  String get mapOsmParks => 'สวนสาธารณะ';

  @override
  String get mapOsmLandUse => 'การใช้ที่ดิน';

  @override
  String get mapOsmAirportAreas => 'พื้นที่สนามบิน';

  @override
  String get mapOsmWater => 'พื้นที่น้ำ';

  @override
  String get mapOsmRivers => 'แม่น้ำ';

  @override
  String get mapOsmBoundaries => 'ขอบเขต';

  @override
  String get mapOsmBuildings => 'อาคาร';

  @override
  String get mapOsmRoads => 'ถนน';

  @override
  String get mapOsmRoadNames => 'ชื่อถนน';

  @override
  String get mapOsmWaterNames => 'ชื่อพื้นที่น้ำ';

  @override
  String get mapOsmPeaks => 'ยอดเขา';

  @override
  String get mapOsmAirportNames => 'ชื่อสนามบิน';

  @override
  String get mapOsmPlaceNames => 'ชื่อสถานที่';

  @override
  String get mapOsmPoi => 'จุดน่าสนใจ';

  @override
  String get mapOsmHouseNumbers => 'เลขที่บ้าน';

  @override
  String get mapOsmRestoreAll => 'คืนค่าทั้งหมด';

  @override
  String get mapOsmSectionNatural => 'ลักษณะธรรมชาติ';

  @override
  String get mapOsmSectionRoadsAndBuildings => 'ถนนและอาคาร';

  @override
  String get mapOsmSectionLabelsAndPlaces => 'ป้ายชื่อและสถานที่';

  @override
  String get mapTownLabels => 'ชื่อตำบล';

  @override
  String get mapSettingsPanel => 'แผงการตั้งค่าแผนที่';

  @override
  String get notifySetFailed => 'ไม่สามารถบันทึกการตั้งค่าได้ โปรดลองอีกครั้ง';

  @override
  String get meshtasticDisconnect => 'ตัดการเชื่อมต่อ';

  @override
  String get meshtasticUndecoded => 'ไม่ได้ถอดรหัส';

  @override
  String get notifyAnnouncement => 'ประกาศ';

  @override
  String get onboardingIntroTitle => 'ยินดีต้อนรับสู่ DPIP';

  @override
  String get regionCurrentUnavailable =>
      'ตำแหน่งปัจจุบันอยู่นอกพื้นที่ให้บริการ';

  @override
  String get languageSystem => 'ค่าเริ่มต้นของระบบ';

  @override
  String get skyTimeSunset => 'พระอาทิตย์ตก';

  @override
  String get mapLayerSatelliteDust => 'Himawari Dust';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => 'แก้ไข';

  @override
  String get weatherDynamicState => 'แอนิเมชันสภาพอากาศ';

  @override
  String get moonNow => 'ตอนนี้';

  @override
  String get moonSectionAppearance => 'ลักษณะ';

  @override
  String get moonSectionRiseSet => 'จันทร์ขึ้นและตก';

  @override
  String get moonSectionUpcoming => 'ถัดไป';

  @override
  String get moonSectionCalendar => 'ปฏิทิน';

  @override
  String get moonDistance => 'ระยะทาง';

  @override
  String get moonKilometres => 'กม.';

  @override
  String get moonApparentSize => 'ขนาดปรากฏ';

  @override
  String get moonRise => 'จันทร์ขึ้น';

  @override
  String get moonSet => 'จันทร์ตก';

  @override
  String get moonNextNewMoon => 'นิวมูนครั้งถัดไป';

  @override
  String get moonAlwaysUp => 'อยู่เหนือขอบฟ้าทั้งวัน';

  @override
  String get moonNoEvent => 'ไม่มีในวันนี้';

  @override
  String get sunTitle => 'ดวงอาทิตย์';

  @override
  String get sunSectionDaylight => 'แสงกลางวัน';

  @override
  String get sunSectionTwilight => 'สนธยา';

  @override
  String get sunSectionLight => 'แสง';

  @override
  String get sunSectionSundial => 'นาฬิกาแดด';

  @override
  String get sunSectionTerms => 'ปักษ์';

  @override
  String get sunRise => 'พระอาทิตย์ขึ้น';

  @override
  String get sunSet => 'พระอาทิตย์ตก';

  @override
  String get sunNoon => 'เที่ยงสุริยะ';

  @override
  String get sunDayLength => 'ความยาววัน';

  @override
  String get sunTwilightCivil => 'พลเรือน';

  @override
  String get sunTwilightNautical => 'เดินเรือ';

  @override
  String get sunTwilightAstronomical => 'ดาราศาสตร์';

  @override
  String get sunGoldenHourMorning => 'โกลเดนอาวร์เช้า';

  @override
  String get sunGoldenHourEvening => 'โกลเดนอาวร์เย็น';

  @override
  String get sunBlueHour => 'บลูอาวร์';

  @override
  String get sunEquationOfTime => 'สมการเวลา';

  @override
  String get sunMinutes => 'นาที';

  @override
  String get solarTermNext => 'ปักษ์ถัดไป';

  @override
  String get planetsTitle => 'ดาวเคราะห์';

  @override
  String get planetsSectionTonight => 'ขณะนี้';

  @override
  String get planetUp => 'เหนือขอบฟ้า';

  @override
  String get planetDown => 'ใต้ขอบฟ้า';

  @override
  String get planetInGlare => 'ใกล้ดวงอาทิตย์';

  @override
  String get planetMagnitude => 'โชติมาตร';

  @override
  String get planetElongation => 'มุมห่าง';

  @override
  String get planetSky => 'ช่วงเวลา';

  @override
  String get planetEvening => 'หัวค่ำ';

  @override
  String get planetMorning => 'ก่อนรุ่ง';

  @override
  String get planetDistance => 'ระยะทาง';

  @override
  String get planetAu => 'au';

  @override
  String get planetAltitude => 'มุมเงย';

  @override
  String get planetMercury => 'พุธ';

  @override
  String get planetVenus => 'ศุกร์';

  @override
  String get planetMars => 'อังคาร';

  @override
  String get planetJupiter => 'พฤหัสบดี';

  @override
  String get planetSaturn => 'เสาร์';

  @override
  String get planetUranus => 'ยูเรนัส';

  @override
  String get planetNeptune => 'เนปจูน';

  @override
  String get solarTermVernalEquinox => 'วสันตวิษุวัต';

  @override
  String get solarTermPureBrightness => 'เช็งเม้ง';

  @override
  String get solarTermGrainRain => 'ฝนธัญพืช';

  @override
  String get solarTermStartOfSummer => 'เริ่มฤดูร้อน';

  @override
  String get solarTermGrainFull => 'ธัญพืชเต็ม';

  @override
  String get solarTermGrainInEar => 'ธัญพืชออกรวง';

  @override
  String get solarTermSummerSolstice => 'ครีษมายัน';

  @override
  String get solarTermMinorHeat => 'ร้อนน้อย';

  @override
  String get solarTermMajorHeat => 'ร้อนมาก';

  @override
  String get solarTermStartOfAutumn => 'เริ่มฤดูใบไม้ร่วง';

  @override
  String get solarTermEndOfHeat => 'สิ้นสุดความร้อน';

  @override
  String get solarTermWhiteDew => 'น้ำค้างขาว';

  @override
  String get solarTermAutumnalEquinox => 'ศารทวิษุวัต';

  @override
  String get solarTermColdDew => 'น้ำค้างเย็น';

  @override
  String get solarTermFrostDescent => 'น้ำค้างแข็ง';

  @override
  String get solarTermStartOfWinter => 'เริ่มฤดูหนาว';

  @override
  String get solarTermMinorSnow => 'หิมะน้อย';

  @override
  String get solarTermMajorSnow => 'หิมะมาก';

  @override
  String get solarTermWinterSolstice => 'เหมายัน';

  @override
  String get solarTermMinorCold => 'หนาวน้อย';

  @override
  String get solarTermMajorCold => 'หนาวมาก';

  @override
  String get solarTermStartOfSpring => 'เริ่มฤดูใบไม้ผลิ';

  @override
  String get solarTermRainWater => 'ฝนน้ำ';

  @override
  String get solarTermAwakeningOfInsects => 'แมลงตื่น';

  @override
  String get tonightTitle => 'คืนนี้';

  @override
  String get tonightSectionDark => 'ช่วงสังเกตการณ์';

  @override
  String get tonightAstronomicalNight => 'กลางคืนทางดาราศาสตร์';

  @override
  String get tonightNeverDark => 'ไม่มืดสนิท';

  @override
  String get tonightDarkWindow => 'ช่วงมืด';

  @override
  String get tonightMoonAllNight => 'ดวงจันทร์อยู่ทั้งคืน';

  @override
  String get tonightDarkTotal => 'เวลามืดรวม';

  @override
  String get tonightMoonlight => 'แสงจันทร์';

  @override
  String get tonightSectionShowers => 'ฝนดาวตก';

  @override
  String get tonightRadiantDown => 'จุดกระจายไม่ขึ้น';

  @override
  String get tonightPerHour => 'ดวง/ชม.';

  @override
  String get tonightSectionSatellites => 'การผ่านของดาวเทียม';

  @override
  String get tonightSectionTargets => 'เป้าหมายที่เห็นได้ตอนนี้';

  @override
  String get showerQuadrantids => 'ควอดรานติดส์';

  @override
  String get showerLyrids => 'ไลริดส์';

  @override
  String get showerEtaAquariids => 'อีตาอควาริดส์';

  @override
  String get showerDeltaAquariids => 'เดลตาอควาริดส์';

  @override
  String get showerPerseids => 'เพอร์เซอิดส์';

  @override
  String get showerOrionids => 'โอไรออนิดส์';

  @override
  String get showerSouthernTaurids => 'เทาริดส์ใต้';

  @override
  String get showerLeonids => 'ลีโอนิดส์';

  @override
  String get showerGeminids => 'เจมินิดส์';

  @override
  String get showerUrsids => 'เออร์ซิดส์';

  @override
  String get deepSkyOpenCluster => 'กระจุกดาวเปิด';

  @override
  String get deepSkyGlobularCluster => 'กระจุกดาวทรงกลม';

  @override
  String get deepSkySpiralGalaxy => 'ดาราจักรกังหัน';

  @override
  String get deepSkyEllipticalGalaxy => 'ดาราจักรรี';

  @override
  String get deepSkyIrregularGalaxy => 'ดาราจักรไร้รูปแบบ';

  @override
  String get deepSkyPlanetaryNebula => 'เนบิวลาดาวเคราะห์';

  @override
  String get deepSkySupernovaRemnant => 'ซากซูเปอร์โนวา';

  @override
  String get deepSkyEmissionNebula => 'เนบิวลาเปล่งแสง';

  @override
  String get deepSkyReflectionNebula => 'เนบิวลาสะท้อนแสง';

  @override
  String get deepSkyAsterism => 'กลุ่มดาวย่อย';

  @override
  String get almanacTitle => 'ปฏิทิน';

  @override
  String get almanacSectionToday => 'วันนี้';

  @override
  String get almanacGregorian => 'สุริยคติ';

  @override
  String get almanacLunar => 'จันทรคติ';

  @override
  String get almanacYear => 'ปีนักษัตร';

  @override
  String get almanacMonthLength => 'ความยาวเดือน';

  @override
  String get almanacLongMonth => '30 วัน';

  @override
  String get almanacShortMonth => '29 วัน';

  @override
  String get almanacLeapPrefix => 'อธิกมาส ';

  @override
  String get almanacSectionLunarEclipses => 'จันทรุปราคา';

  @override
  String get almanacSectionSolarEclipses => 'สุริยุปราคา';

  @override
  String get almanacNoSolarEclipse => 'ไม่มีในช่วงนี้';

  @override
  String get eclipseTotal => 'เต็มดวง';

  @override
  String get eclipsePartial => 'บางส่วน';

  @override
  String get eclipseAnnular => 'วงแหวน';

  @override
  String get eclipsePenumbral => 'เงามัว';

  @override
  String get zodiacRat => 'ชวด';

  @override
  String get zodiacOx => 'ฉลู';

  @override
  String get zodiacTiger => 'ขาล';

  @override
  String get zodiacRabbit => 'เถาะ';

  @override
  String get zodiacDragon => 'มะโรง';

  @override
  String get zodiacSnake => 'มะเส็ง';

  @override
  String get zodiacHorse => 'มะเมีย';

  @override
  String get zodiacGoat => 'มะแม';

  @override
  String get zodiacMonkey => 'วอก';

  @override
  String get zodiacRooster => 'ระกา';

  @override
  String get zodiacDog => 'จอ';

  @override
  String get zodiacPig => 'กุน';

  @override
  String get tideTitle => 'น้ำขึ้นน้ำลง';

  @override
  String get tideDisclaimer =>
      'แรงดาราศาสตร์เท่านั้น ไม่ใช่ตารางน้ำท่า ระดับน้ำโปรดดูตารางที่กรมอุตุนิยมวิทยาเผยแพร่';

  @override
  String get tideSectionNow => 'ขณะนี้';

  @override
  String get tidePhase => 'วัฏจักร';

  @override
  String get tideSpring => 'น้ำเกิด';

  @override
  String get tideNeap => 'น้ำตาย';

  @override
  String get tideMiddling => 'ปานกลาง';

  @override
  String get tideLunarDistanceFactor => 'แรงดึงดวงจันทร์';

  @override
  String get tideEquilibrium => 'ระดับสมดุล';

  @override
  String get tideMetres => 'ม.';

  @override
  String get tidePerigeanSpring => 'น้ำเกิดใกล้โลกครั้งถัดไป';

  @override
  String get tideSectionTurningPoints => 'จุดเปลี่ยน';

  @override
  String get tideHigh => 'สูง';

  @override
  String get tideLow => 'ต่ำ';

  @override
  String get skyChartTitle => 'แผนที่ดาว';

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
    return 'ข้อมูลวงโคจร $days วันก่อน';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leapเดือน $month วันที่ $day';
  }

  @override
  String get tonightNoShowers => 'ไม่มีฝนดาวตก';

  @override
  String get tonightNoPasses => 'ไม่มีการผ่านที่มองเห็นใน 48 ชม.';

  @override
  String get tonightSatellitesUnavailable => 'อ่านข้อมูลวงโคจรไม่ได้';

  @override
  String get tonightNoTargets => 'ไม่มีเป้าหมายที่สูงพอ';

  @override
  String get skyChartUnavailable => 'อ่านแคตตาล็อกดาวไม่ได้';

  @override
  String get permissionSettingsTitle => 'โปรดอนุญาตในการตั้งค่า';

  @override
  String get permissionSettingsHint => 'เมื่อกลับมาแอปจะตรวจสอบใหม่อัตโนมัติ';

  @override
  String get permissionOpenSettings => 'เปิดการตั้งค่า';

  @override
  String permissionSettingsMessage(String what) {
    return '“$what” ถูกปฏิเสธไว้ และระบบจะไม่ถามอีก โปรดเปิดในการตั้งค่า';
  }

  @override
  String get permissionGuideNotification =>
      'เปิดการตั้งค่าระบบเพื่ออนุญาตการแจ้งเตือน';

  @override
  String get permissionGuideForegroundLocation =>
      'เปิดการตั้งค่าระบบเพื่ออนุญาตตำแหน่งที่แม่นยำ';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return 'ใน “$option” ให้เลือก “อนุญาตตลอดเวลา”';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      'อนุญาตการทำงานเบื้องหลังในการตั้งค่าระบบเพื่อไม่ให้หยุดการแจ้งเตือน';

  @override
  String get permissionGuideUnusedPause =>
      'หากแอปถูกทำเครื่องหมายเป็น “ไม่ได้ใช้” ให้เลือก “อนุญาต” ในการตั้งค่าระบบ';

  @override
  String get permissionGuideUnusedFreeSpace =>
      'หากแอปถูกหยุดชั่วคราวเพราะพื้นที่จัดเก็บ ให้ล้างแคชแล้วเปิดใหม่';

  @override
  String get permissionGuideUnusedRevoke =>
      'หากสิทธิ์ของแอปถูกเพิกถอน ให้อนุญาตอีกครั้งในการตั้งค่าระบบ';

  @override
  String get permissionGuideUnusedPlayProtect =>
      'หาก Play Protect หยุดแอปชั่วคราว ให้ตรวจสอบสถานะใน Google Play';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return 'ในการตั้งค่าประหยัดพลังงานของ “$vendor” ให้ตั้งค่าแอปนี้เป็น “ไม่จำกัด”';
  }

  @override
  String get permissionLiveActivities => 'กิจกรรมสด';

  @override
  String get permissionLiveActivitiesDesc =>
      'แสดงข้อมูลล่าสุดของการเตือนแผ่นดินไหวบนหน้าจอล็อกและ Dynamic Island ตลอดช่วงที่การเตือนยังมีผล หากปิดอยู่ คุณจะยังได้รับการเตือนเป็นการแจ้งเตือนตามปกติ';

  @override
  String get permissionGuideLiveActivities =>
      'iOS เปิดสวิตช์นี้โดยตรงไม่ได้ การตั้งค่าจะเปิดที่หน้าของ DPIP ให้เปิด “กิจกรรมสด” ที่นั่น';

  @override
  String get permissionTurnOff => 'ปิด';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      'แสดงการนับถอยหลังและข้อมูลล่าสุดของการเตือนแผ่นดินไหวบนแถบสถานะและแผงการแจ้งเตือนตลอดช่วงที่การเตือนยังมีผล หากปิดอยู่ คุณจะยังได้รับการเตือนเป็นการแจ้งเตือนตามปกติ';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS เปิดสวิตช์นี้โดยตรงไม่ได้ การตั้งค่าจะเปิดที่หน้าของ DPIP ให้ปิด “กิจกรรมสด” ที่นั่น';

  @override
  String get permissionGuideLiveUpdate =>
      'ในหน้าการตั้งค่าระบบที่จะเปิดขึ้น ให้อนุญาตให้ DPIP แสดง Live Update';

  @override
  String get permissionGuideLiveUpdateOff =>
      'ในหน้าการตั้งค่าระบบที่จะเปิดขึ้น ให้ปิด Live Update ของ DPIP';

  @override
  String get permissionSwitchOnTitle => 'โปรดเปิดในการตั้งค่า';

  @override
  String get permissionSwitchOffTitle => 'โปรดปิดในการตั้งค่า';

  @override
  String permissionSwitchOnMessage(String what) {
    return '“$what” เปิดได้ในการตั้งค่าระบบเท่านั้น';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '“$what” ปิดได้ในการตั้งค่าระบบเท่านั้น คุณจะยังได้รับการเตือนเป็นการแจ้งเตือนตามปกติ';
  }

  @override
  String get notifyLivePresentationOn => 'เปิดอยู่ — แตะเพื่อไปปิดในการตั้งค่า';

  @override
  String get notifyLivePresentationOff =>
      'ปิดอยู่ — แตะเพื่อไปเปิดในการตั้งค่า';

  @override
  String get permissionStillRequired =>
      'ยังจำเป็น — เปิดการตั้งค่าเพื่อเปิดใช้งาน';

  @override
  String get permissionVerifyManually =>
      'โปรดตรวจสอบด้วยตนเองว่าสิทธิ์นี้เปิดใช้งานในการตั้งค่าระบบ';

  @override
  String get permissionBackgroundLocationOption => '“อนุญาตตลอดเวลา”';

  @override
  String get displayTextSize => 'ขนาดตัวอักษร';

  @override
  String get displayTextSizeDesc =>
      'มีผลกับข้อความในแอป ป้ายชื่อบนแผนที่ยังคงขนาดเดิม';

  @override
  String get displayTextWeight => 'น้ำหนักตัวอักษร';

  @override
  String get displayTextWeightDesc => 'ตัวอักษรหนาขึ้นอาจอ่านง่ายกว่า';

  @override
  String get displayContrast => 'คอนทราสต์';

  @override
  String get displayContrastDesc =>
      'คอนทราสต์สูงขึ้นช่วยให้ข้อความแยกจากพื้นหลังได้ชัดขึ้น';

  @override
  String get displayColorVision => 'การมองเห็นสี';

  @override
  String get displayColorVisionDesc => 'ปรับสีทั้งแอป รวมถึงสีบนแผนที่';

  @override
  String get displayColorVisionNone => 'สีมาตรฐาน';

  @override
  String get displayColorVisionProtan => 'ตาบอดสีแดง (Protan)';

  @override
  String get displayColorVisionDeutan => 'ตาบอดสีเขียว (Deutan)';

  @override
  String get displayColorVisionTritan => 'ตาบอดสีน้ำเงิน–เหลือง (Tritan)';

  @override
  String get displayPreviewSample => 'ตัวอย่างรายงานแผ่นดินไหว';

  @override
  String get displayScaleSmall => 'เล็ก';

  @override
  String get displayScaleDefault => 'ปกติ';

  @override
  String get displayScaleLarge => 'ใหญ่';

  @override
  String get displayScaleHuge => 'ใหญ่มาก';

  @override
  String get displayWeightNormal => 'ปกติ';

  @override
  String get displayWeightMedium => 'ปานกลาง';

  @override
  String get displayWeightBold => 'หนา';

  @override
  String get displayContrastStandard => 'มาตรฐาน';

  @override
  String get displayContrastMedium => 'ปานกลาง';

  @override
  String get displayContrastHigh => 'สูง';

  @override
  String get meshtasticDirect => 'เชื่อมตรง';

  @override
  String meshtasticHopsAway(int n) {
    return '$n ฮอป';
  }

  @override
  String get meshtasticStatRelayShare => 'ส่งต่อให้ผู้อื่น';

  @override
  String get meshtasticStatRelayShareHint => 'สัดส่วนของที่วิทยุนี้ส่ง';

  @override
  String get meshtasticStatRelayValue => 'อัตราส่งต่อสำเร็จ';

  @override
  String get meshtasticStatRelaySolePath =>
      'มักเป็นเส้นทางเดียว — เมชพึ่งโหนดนี้';

  @override
  String get meshtasticStatRelayRedundant => 'โหนดอื่นครอบคลุมเส้นทางเดียวกัน';

  @override
  String get meshtasticStatRedundancy => 'รับซ้ำ';

  @override
  String get meshtasticStatThinEdge =>
      'เส้นทางสำรองน้อย — รีเลย์เดียวล่มอาจตัดขาด';

  @override
  String get meshtasticStatWellCovered => 'มีหลายเส้นทางมาถึง';

  @override
  String get meshtasticStatErrorRate => 'อัตรารับผิดพลาด';

  @override
  String get meshtasticStatErrorRateHint =>
      'เพิ่มขึ้นขณะ airtime คงที่ = สัญญาณรบกวน';

  @override
  String get meshtasticTraceRoute => 'ติดตามเส้นทาง';

  @override
  String get meshtasticTracing => 'กำลังติดตาม…';

  @override
  String get meshtasticTraceUnreadable => 'อ่านการตอบกลับไม่ได้';

  @override
  String get meshtasticTraceOffline => 'ยังไม่ได้เชื่อมต่อวิทยุ';

  @override
  String get meshtasticTraceCooldown => 'วิทยุจำกัด 30 วินาทีต่อครั้ง';

  @override
  String get meshtasticTraceNoReply =>
      'ไม่มีการตอบกลับ — อยู่นอกระยะหรือคีย์ต่างกัน';

  @override
  String get meshtasticTraceDirect => 'ตรงถึง — ไม่มีรีเลย์';

  @override
  String meshtasticTraceHops(int n) {
    return '$n ฮอป';
  }

  @override
  String get moreDumpDiagnostics => 'อัปโหลดข้อมูลดีบักและบันทึก';

  @override
  String get moreDumpDiagnosticsHint =>
      'อัปโหลดแล้วคัดลอกลิงก์เพื่อแนบในรายงาน';

  @override
  String get dumpIncludeSensitive => 'รวมตำแหน่งที่แม่นยำ';

  @override
  String get dumpIncludeSensitiveHint =>
      'รวมพิกัดจากบันทึกและตำแหน่งเบื้องหลัง หากไม่เลือกจะแทนค่าด้วย null';

  @override
  String get dumpUpload => 'อัปโหลด';

  @override
  String get dumpUploaded => 'อัปโหลดแล้ว';

  @override
  String get dumpLinkCopied => 'คัดลอกลิงก์ไปยังคลิปบอร์ดแล้ว';

  @override
  String get dumpCopyAgain => 'คัดลอกอีกครั้ง';

  @override
  String get dumpUploadFailed => 'อัปโหลดไม่สำเร็จ';

  @override
  String get rainScaleSection => 'ช่วงระดับสี';

  @override
  String get rainScaleFine => 'ละเอียด';

  @override
  String get rainScaleCoarse => 'หยาบ';

  @override
  String get notifyTestTitle => 'ทดสอบการแจ้งเตือน';

  @override
  String get notifyTestIntro =>
      'แตะที่รายการเพื่อส่งการแจ้งเตือนนั้นจริง ๆ การแจ้งเตือนสำคัญจะดังด้วยระดับเสียงสูงสุด และดังทะลุโหมดปิดเสียงและห้ามรบกวน';

  @override
  String get notifyTestCriticalDenied =>
      'อุปกรณ์นี้ไม่ได้อนุญาตการแจ้งเตือนฉุกเฉิน การแจ้งเตือนสำคัญจึงเงียบเมื่อปิดเสียงเครื่อง';

  @override
  String get notifyTestPermissionOff =>
      'การแจ้งเตือนถูกปิดอยู่ การทดสอบจะไม่แสดงอะไรเลย';

  @override
  String get notifyTestBehaviourOverrides => 'ดังทะลุโหมดปิดเสียงและห้ามรบกวน';

  @override
  String get notifyTestBehaviourAlerts =>
      'มีเสียงและแบนเนอร์ แต่จะเงียบเมื่อปิดเสียงเครื่อง';

  @override
  String get notifyTestBehaviourSounds =>
      'มีเสียง ไม่มีแบนเนอร์ และจะเงียบเมื่อปิดเสียงเครื่อง';

  @override
  String get notifyTestBehaviourSilent =>
      'เงียบ — แสดงในรายการแจ้งเตือนเท่านั้น';

  @override
  String get notifyTestFailed => 'ส่งการแจ้งเตือนทดสอบไม่สำเร็จ';

  @override
  String get notifyTestLiveActivityIos => 'กิจกรรมสด';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      'แตะเพื่อเล่นแผ่นดินไหวทดสอบประมาณ 30 วินาที เมื่อการ์ดปรากฏแล้วจึงไปดูที่หน้าจอล็อกหรือ Dynamic Island จุดศูนย์กลางจะมีเครื่องหมาย 「（測試）」';

  @override
  String get notifyTestLiveActivityBackground =>
      'เริ่มกิจกรรมสดใหม่ไม่ได้ขณะที่แอปอยู่ในพื้นหลัง โปรดอยู่ในแอปจนกว่าการ์ดทั้งหมดจะปรากฏ';

  @override
  String get notifyTestLiveUpdateHint =>
      'แตะเพื่อเล่นแผ่นดินไหวทดสอบประมาณ 30 วินาที แล้วดูที่แถบสถานะหรือแผงการแจ้งเตือน จุดศูนย์กลางจะมีเครื่องหมาย 「（測試）」';

  @override
  String get notifyTestScenarioCwaReports => 'CWA แจ้งเตือนล่วงหน้า';

  @override
  String get notifyTestScenarioCwaUpgrade => 'CWA ยกระดับเป็นการเตือนภัย';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM ความแม่นยำดีขึ้น';

  @override
  String get notifyTestScenarioTremLocalOverride =>
      'TREM ความรุนแรงในพื้นที่จากข้อมูลสด';

  @override
  String get notifyTestScenarioTremNoSource =>
      'TREM ไม่มีพารามิเตอร์แหล่งกำเนิด';

  @override
  String get notifyTestScenarioTremFinal =>
      'TREM แผ่นดินไหวรุนแรงจนถึงรายงานสุดท้าย';

  @override
  String get notifyTestScenarioTremCancel => 'TREM ยกเลิก';

  @override
  String get notifyTestScenarioTremTwoQuakes =>
      'TREM แผ่นดินไหวสองครั้งพร้อมกัน';

  @override
  String get moreBugReports => 'บั๊กที่รายงานแล้ว';

  @override
  String get bugTrackerEmpty => 'ยังไม่มีบั๊กที่รายงาน';

  @override
  String get bugTrackerReplies => 'การตอบกลับ';

  @override
  String get bugTrackerGoToDiscord =>
      'ไม่พบปัญหาของคุณ? ไปแจ้งบั๊กที่ Discord!';

  @override
  String get bugTrackerNoMatch => 'ไม่มีบั๊กที่ตรงกับแท็กที่เลือก';

  @override
  String get bugTrackerDeveloper => 'นักพัฒนา';

  @override
  String get bugTrackerCannotDisplay =>
      'ไม่สามารถแสดงเนื้อหานี้ได้ — ดูได้ที่ Discord';

  @override
  String get bugTrackerJoinDiscussion => 'ร่วมพูดคุยที่ Discord';

  @override
  String get bugTrackerSortLast => 'ล่าสุด';

  @override
  String get bugTrackerSortMostDiscussed => 'พูดคุยมากที่สุด';

  @override
  String get bugTrackerStaff => 'ทีมงาน';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return 'คาดการณ์ความรุนแรง ณ ตำแหน่งของคุณ: $intensity';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return 'คาดการณ์ความรุนแรงสูงสุด: $intensity';
  }

  @override
  String get eewSpokenAnnouncementTitle => 'อ่านออกเสียงความรุนแรงที่คาดการณ์';

  @override
  String get eewSpokenAnnouncementDescription =>
      'เมื่อเปิดจอเฝ้าระวังแผ่นดินไหว จะอ่านออกเสียงความรุนแรงที่คาดการณ์ก่อนเสียงเตือน';

  @override
  String get mapOverlaySectionData => 'ชั้นข้อมูล';

  @override
  String get radarLightningOverlay => 'แสดงฟ้าผ่า';

  @override
  String get radarLightningOverlayHint => 'ฟ้าผ่าในเวลาเดียวกับภาพที่แสดง';

  @override
  String get radarLightningOverlaySubtitle =>
      'ซ้อนตำแหน่งฟ้าผ่าที่บันทึกในเวลาเดียวกับภาพเรดาร์ที่กำลังแสดง';

  @override
  String get radarWindOverlay => 'แสดงลม';

  @override
  String get radarWindOverlayHint => 'ลมจากสถานีในเวลาเดียวกับภาพที่แสดง';

  @override
  String get radarWindOverlaySubtitle =>
      'ซ้อนทิศทางและความเร็วลมจากสถานีตรวจวัดในเวลาเดียวกับภาพเรดาร์ที่กำลังแสดง';

  @override
  String get moreSectionAccessibility => 'การช่วยการเข้าถึง';

  @override
  String get eewSpokenAnnouncementOn => 'เปิด';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      'อ่านออกเสียงความรุนแรงที่คาดการณ์ก่อน แล้วจึงส่งเสียงเตือน ซึ่งทำให้เสียงเตือนช้าลงตามความยาวของประโยค';

  @override
  String get eewSpokenAnnouncementOff => 'ปิด';

  @override
  String get mapLayerTsunami => 'เตือนภัยสึนามิ';

  @override
  String get tsunamiCurrent => 'ปัจจุบัน';

  @override
  String get tsunamiHistory => 'ประวัติ';

  @override
  String get tsunamiLegendEpicenter => 'ศูนย์กลางแผ่นดินไหว';

  @override
  String get tsunamiEarthquake => 'แผ่นดินไหวต้นเหตุ';

  @override
  String get tsunamiPredictions => 'เวลาที่คาดว่าจะมาถึงและความสูงของคลื่น';

  @override
  String get tsunamiObservations => 'สึนามิที่ตรวจวัดได้ตามสถานี';

  @override
  String get tsunamiBandOver3m => 'มากกว่า 3 m';

  @override
  String get tsunamiBand1To3m => '1-3 m';

  @override
  String get tsunamiBand30cmTo1m => '0.3-1 m';

  @override
  String get tsunamiBandUnder30cm => 'น้อยกว่า 0.3 m';

  @override
  String get tsunamiEmpty => 'ยังไม่มีการออกประกาศสึนามิ';

  @override
  String get tsunamiEvent => 'สึนามิ';

  @override
  String get tsunamiHistoryEmpty => 'ไม่มีข้อมูลสึนามิในอดีต';

  @override
  String get tsunamiNoCurrent =>
      'ไม่มีเหตุการณ์เตือนภัยสึนามิใน 7 วันที่ผ่านมา';

  @override
  String tsunamiReportNumber(int n) {
    return 'รายงาน $n';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String get mapLayerLocationTrack => 'เส้นทาง';

  @override
  String get mapLayerLocationTrackSubtitle =>
      'สถานที่ที่โทรศัพท์เครื่องนี้เคยไป เก็บไว้ในเครื่องเท่านั้น';

  @override
  String get locationTrackRangeToday => 'วันนี้';

  @override
  String get locationTrackRangeDay => 'รายวัน';

  @override
  String get locationTrackRangeWeek => '7 วัน';

  @override
  String get locationTrackRangeMonth => '30 วัน';

  @override
  String get locationTrackRangeAll => 'ทั้งหมด';

  @override
  String locationTrackRangePoints(String count) {
    return '$count จุด';
  }

  @override
  String get locationTrackRangeEmpty => 'ไม่มีบันทึกในช่วงเวลานี้';

  @override
  String get locationTrackLocalOnly =>
      'เก็บไว้ในโทรศัพท์เครื่องนี้เท่านั้นและจะไม่ถูกอัปโหลด หากถอนการติดตั้งแอปหรือล้างข้อมูลแอป ข้อมูลจะหายไป';

  @override
  String get locationTrackEmpty => 'ยังไม่มีเส้นทาง';

  @override
  String get locationTrackEmptyBody =>
      'เมื่ออนุญาตตำแหน่งในเบื้องหลังแล้ว โทรศัพท์เครื่องนี้จะบันทึกเส้นทางการเดินทางโดยอัตโนมัติ';

  @override
  String get locationTrackStorage => 'พื้นที่จัดเก็บ';

  @override
  String locationTrackStored(String count, String size) {
    return 'จัดเก็บแล้ว $count จุด · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return 'จุดเก่าที่สุด: $date';
  }

  @override
  String locationTrackLatest(String time) {
    return 'จุดล่าสุด: $time';
  }

  @override
  String get locationTrackCapacity =>
      'เก็บได้สูงสุด 50 MB หรือประมาณ 3 ล้านจุดขึ้นไป หากบันทึกวันละ 100–300 จุดตามปกติ จะเก็บได้ราวหลายสิบปี เมื่อเต็มแล้วจุดที่เก่าที่สุดจะถูกลบก่อน';

  @override
  String locationTrackGapNote(int hours) {
    return 'จุดที่ห่างกันเกิน $hours ชั่วโมงจะไม่ถูกลากเส้นเชื่อม';
  }

  @override
  String get locationTrackClear => 'ล้างเส้นทาง';

  @override
  String get locationTrackClearConfirm =>
      'เส้นทางทั้งหมดที่บันทึกไว้ในโทรศัพท์เครื่องนี้จะถูกลบ และไม่สามารถกู้คืนได้';

  @override
  String get locationTrackCleared => 'ล้างเส้นทางแล้ว';

  @override
  String get locationTrackLegendNewer => 'ใหม่กว่า';

  @override
  String get locationTrackLegendOlder => 'เก่ากว่า';

  @override
  String get locationTrackLegendLatest => 'ตำแหน่งล่าสุด';

  @override
  String get locationTrackLegendStay => 'สถานที่ที่แวะพัก';

  @override
  String get locationTrackTimelineSection => 'ไทม์ไลน์';

  @override
  String get locationTrackMetricDistance => 'ระยะทาง';

  @override
  String get locationTrackMetricPlaces => 'สถานที่';

  @override
  String get locationTrackMetricMoving => 'เวลาเดินทาง';

  @override
  String get locationTrackStayLabel => 'สถานที่ที่แวะพัก';

  @override
  String locationTrackStayDuration(String duration) {
    return 'พักอยู่ $duration';
  }

  @override
  String get locationTrackTripWalking => 'เดิน';

  @override
  String get locationTrackTripCycling => 'ปั่นจักรยาน';

  @override
  String get locationTrackTripDriving => 'เดินทาง';

  @override
  String get locationTrackPrevDay => 'วันก่อนหน้า';

  @override
  String get locationTrackNextDay => 'วันถัดไป';

  @override
  String get locationTrackPickDate => 'เลือกวันที่';

  @override
  String get locationTrackRecenter => 'แสดงเส้นทางทั้งหมด';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours ชม. $minutes นาที';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours ชม.';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes นาที';
  }

  @override
  String get locationTrackDurationUnderMinute => '< 1 นาที';

  @override
  String get locationTrackDayEmptyAction => 'ดู 7 วันที่ผ่านมา';

  @override
  String get locationTrackMoreActions => 'ตัวเลือกเพิ่มเติม';

  @override
  String get locationTrackExportCsvGz => 'ส่งออกเส้นทาง (.csv.gz)';

  @override
  String get locationTrackImportMerge => 'นำเข้าและรวมเส้นทาง';

  @override
  String get locationTrackExportFailed => 'ไม่สามารถส่งออกเส้นทางได้';

  @override
  String locationTrackImportMerged(String added, String total) {
    return 'รวมจุดใหม่ $added จุดแล้ว (ทั้งหมด $total จุด)';
  }

  @override
  String get locationTrackImportEmpty => 'ไม่พบข้อมูลเส้นทางที่ถูกต้องในไฟล์';

  @override
  String get locationTrackImportFailed => 'ไม่สามารถนำเข้าเส้นทางได้';

  @override
  String get eewCancelled => 'ยกเลิกแล้ว';

  @override
  String get eewCancelledNotice =>
      'หน่วยงานผู้ออกประกาศได้ยกเลิกการแจ้งเตือนนี้แล้ว';

  @override
  String get eewFeedDown =>
      'การเชื่อมต่อการแจ้งเตือนแผ่นดินไหวขาดหาย กำลังเชื่อมต่อใหม่…';

  @override
  String get notifyPresetSection => 'การตั้งค่าด่วน';

  @override
  String get notifyPresetRecommended => 'แนะนำ';

  @override
  String get notifyPresetRecommendedDescription =>
      'การแจ้งเตือนแผ่นดินไหว สภาพอากาศ และภัยพิบัติในพื้นที่ของคุณ พร้อมข้อมูลสึนามิและประกาศ โดยไม่รวมรายงานแผ่นดินไหวที่ซ้ำกับรายงานความรุนแรง';

  @override
  String get notifyPresetAll => 'ทั้งหมด';

  @override
  String get notifyPresetAllDescription =>
      'รับทุกอย่างในทุกช่อง รวมถึงแผ่นดินไหวทั่วไต้หวัน';

  @override
  String get notifyPresetEmergencyOnly => 'เฉพาะเหตุฉุกเฉิน';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      'แจ้งเตือนเฉพาะเมื่อเกี่ยวกับความปลอดภัย: การเตือนแผ่นดินไหวที่ความรุนแรงในพื้นที่ระดับ 4 ขึ้นไป การเตือนสภาพอากาศและภัยพิบัติในพื้นที่ของคุณ และการเตือนภัยสึนามิ';

  @override
  String get notifyPresetCustom => 'กำหนดเอง';

  @override
  String get notifyPresetCustomDescription => 'ตั้งค่าแต่ละช่องด้านล่าง';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return 'ใช้ “$preset” หรือไม่';
  }

  @override
  String get notifyPresetConfirmBody =>
      'ทุกช่องด้านล่างจะเปลี่ยนตามชุดนี้ แทนที่การตั้งค่าที่คุณเลือกไว้ทีละช่อง';

  @override
  String get notifyPresetApply => 'ใช้';

  @override
  String get notifyPresetApplying => 'กำลังใช้…';

  @override
  String get onboardingNotifyTitle => 'การแจ้งเตือนของคุณ';

  @override
  String get onboardingNotifyBody =>
      'เลือกจุดเริ่มต้นก่อน คุณปรับแต่ละช่องได้ทุกเมื่อใน “การตั้งค่าการแจ้งเตือน” และทุกตัวเลือกยังคงรับการเตือนแผ่นดินไหวฉุกเฉิน';

  @override
  String get onboardingNotifySkip => 'ข้ามไปก่อน';

  @override
  String get seismometerTitle => 'เครื่องวัดแผ่นดินไหว';

  @override
  String get seismometerIntensity => 'ความรุนแรงที่วัดด้วยเครื่องมือ';

  @override
  String seismometerCalibrating(int seconds) {
    return 'กำลังปรับเทียบ — วางโทรศัพท์ให้นิ่ง ($seconds วินาที)';
  }

  @override
  String seismometerBuffering(int percent) {
    return 'กำลังเก็บข้อมูล $percent%';
  }

  @override
  String get seismometerMeasuring => 'กำลังวัด';

  @override
  String get seismometerUnavailable => 'อุปกรณ์นี้ไม่มีตัววัดความเร่งที่ใช้ได้';

  @override
  String get seismometerSessionMax => 'ความรุนแรงสูงสุด';

  @override
  String get seismometerAcceleration => 'ความเร่ง';

  @override
  String get seismometerPeakAcceleration => 'ความเร่งสูงสุด';

  @override
  String get seismometerSampleRate => 'อัตราการเก็บตัวอย่าง';

  @override
  String get seismometerReset => 'รีเซ็ต';

  @override
  String get seismometerDisclaimer =>
      'วางโทรศัพท์ราบลงบนพื้นผิวที่มั่นคง เซ็นเซอร์ของโทรศัพท์มีความละเอียดจำกัด ค่านี้ใช้ประกอบการพิจารณาเท่านั้น ไม่ใช่ความรุนแรงอย่างเป็นทางการของ CWA';

  @override
  String get seismometerAlgorithm =>
      'คำนวณด้วยวิธีความรุนแรงที่วัดด้วยเครื่องมือของ JMA ซึ่ง ES-Net ใช้';

  @override
  String get waveformLayerSubtitle =>
      'รูปคลื่นและสเปกโตรแกรมสดของสถานี 5 นาทีล่าสุด';

  @override
  String get waveformBand => 'ความเร็วแนวดิ่ง 1–10 Hz';

  @override
  String waveformBehind(int seconds) {
    return 'ล่าช้า $seconds วินาที';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': 'เกาะโยนากุนิ',
      'ISG': 'เกาะอิชิงากิ',
      'JMJ2': 'เกาะมิยาโกะ',
      'JOW': 'โอกินาวะ',
      'HKPS': 'ฮ่องกง',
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
  String get waveformMore => 'ดูเพิ่มเติมด้วย QuakeNeko';

  @override
  String get waveformTrace => 'รูปคลื่น';

  @override
  String get waveformSpectrogram => 'สเปกโตรแกรม';

  @override
  String get waveformQuiet => 'เบา';

  @override
  String get waveformStrong => 'แรง';

  @override
  String get waveformUsual => 'ปกติ';

  @override
  String get waveformDotEmpty => 'ไม่มีข้อมูล';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$plot $station 5 นาทีล่าสุด';
  }

  @override
  String waveformNewest(String time) {
    return 'ข้อมูลล่าสุด $time';
  }

  @override
  String get waveformNoData => 'สถานีนี้ไม่ได้ส่งข้อมูลในขณะนี้';

  @override
  String get waveformNoStations => 'ขณะนี้ไม่มีสถานีใดส่งข้อมูล';

  @override
  String get waveformDisclaimer =>
      'ข้อมูลจากเครื่องมือวัด ใช้เพื่ออ้างอิงเท่านั้น ไม่ใช่รายงานหรือคำเตือนแผ่นดินไหวอย่างเป็นทางการ';

  @override
  String get trendRainPastHour => 'ปริมาณฝนใน 1 ชั่วโมงที่ผ่านมา';

  @override
  String get trendRainHourLastReading =>
      'ปริมาณฝน 1 ชั่วโมงถึงการวัดครั้งสุดท้ายของชั่วโมงนี้';

  @override
  String get experimentalCategorySound => 'เสียง';

  @override
  String get experimentalCategoryGraphics => 'กราฟิก';

  @override
  String get experimentalCategoryTools => 'เครื่องมือ';

  @override
  String get experimentalSeismometer => 'เครื่องวัดแผ่นดินไหว';

  @override
  String get experimentalSeismometerSubtitle =>
      'แสดงเครื่องวัดแผ่นดินไหวในแท็บข้อมูล';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle =>
      'การสื่อสารออฟกริดผ่าน LoRa (กำลังพัฒนา)';

  @override
  String get experimentalMeshtasticWarningTitle =>
      'Meshtastic ยังอยู่ระหว่างการพัฒนา';

  @override
  String get experimentalMeshtasticWarningBody =>
      'นี่คือฟีเจอร์ที่ยังไม่สมบูรณ์ อาจเกิดปัญหาหรือใช้งานไม่ได้ เมื่อเปิดแล้วจะแสดงรายการ Mesh ในหน้าเพิ่มเติมและเพิ่มเลเยอร์ Mesh บนแผนที่';

  @override
  String get experimentalMeshtasticWarningConfirm => 'เปิดต่อไป';

  @override
  String get aiChatTitle => 'ผู้ช่วย AI';

  @override
  String get aiChatNew => 'บทสนทนาใหม่';

  @override
  String get aiChatAbout => 'เกี่ยวกับ';

  @override
  String get aiChatInputHint =>
      'ถามเรื่องแผ่นดินไหว สภาพอากาศ หรือพายุไต้ฝุ่น…';

  @override
  String get aiChatSend => 'ส่ง';

  @override
  String get aiChatStop => 'หยุด';

  @override
  String get aiChatDisclaimer =>
      'AI อาจผิดพลาดได้ ในกรณีฉุกเฉินให้ยึดตามประกาศเตือนภัยอย่างเป็นทางการ';

  @override
  String get aiChatEmptyTitle => 'อยากรู้อะไร?';

  @override
  String get aiChatSuggestionQuakes => 'ช่วงนี้มีแผ่นดินไหวไหม?';

  @override
  String get aiChatSuggestionRain => 'วันนี้ที่นี่ฝนจะตกไหม?';

  @override
  String get aiChatSuggestionTyphoon => 'ตอนนี้มีพายุไต้ฝุ่นไหม?';

  @override
  String get aiChatSuggestionAlerts => 'ตอนนี้มีประกาศเตือนภัยอะไรบ้าง?';

  @override
  String get aiChatThinking => 'กำลังคิด…';

  @override
  String get aiChatWaiting => 'กำลังรอคำตอบ…';

  @override
  String get aiChatStopped => 'หยุดแล้ว';

  @override
  String get aiChatOpenSettings => 'เปิดการตั้งค่า';

  @override
  String get aiChatCopied => 'คัดลอกแล้ว';

  @override
  String get aiChatSetupTitle => 'ยังไม่ได้ตั้งค่าบริการ AI';

  @override
  String get aiChatSetupBody =>
      'กรอก URL คีย์ และโมเดลของบริการ AI ของคุณเพื่อเริ่มใช้งาน';

  @override
  String get aiChatSetupAction => 'ไปที่การตั้งค่า';

  @override
  String get aiIntroTitle => 'ผู้ช่วย AI';

  @override
  String get aiIntroBody =>
      'ถามเรื่องแผ่นดินไหวล่าสุด สภาพอากาศพรุ่งนี้ หรือเส้นทางพายุไต้ฝุ่นได้ AI จะค้นข้อมูลจาก DPIP แบบเรียลไทม์ก่อน แล้วตอบเป็นภาษาของคุณ';

  @override
  String get aiIntroOwnKeyTitle => 'ใช้บริการ AI ของคุณเอง';

  @override
  String get aiIntroOwnKeyBody =>
      'กรอก URL และคีย์ของบริการ AI ที่รองรับรูปแบบ OpenAI และการเรียกใช้เครื่องมือ เช่น OpenAI, Google Gemini, Anthropic หรือ OpenRouter ปริมาณการใช้และค่าใช้จ่ายคิดโดยบริการ AI ของคุณ';

  @override
  String get aiIntroLocalTitle =>
      'คีย์อยู่ในโทรศัพท์เครื่องนี้เท่านั้น และบทสนทนาจะไม่ถูกบันทึก';

  @override
  String get aiIntroLocalBody =>
      'คีย์ API ถูกเก็บในที่เก็บคีย์ของระบบ (iOS Keychain, Android Keystore) ไม่ถูกอัปโหลดไปยัง ExpTech และจะไม่ถูกย้ายไปยังโทรศัพท์เครื่องอื่นผ่านการสำรองข้อมูล บทสนทนาจะไม่ถูกบันทึกและจะหายไปเมื่อปิดแอป';

  @override
  String get aiIntroDataTitle => 'ข้อมูลถูกส่งไปที่ไหน';

  @override
  String get aiIntroDataBody =>
      'คำถามของคุณถูกส่งจากโทรศัพท์ไปยังบริการ AI ที่คุณตั้งค่าไว้โดยตรง ไม่ผ่าน ExpTech เมื่อ AI ต้องการข้อมูล แอปจะสอบถามเซิร์ฟเวอร์ข้อมูลสาธารณะของ DPIP โดยส่งเพียงเงื่อนไขการค้นหา (เช่น รหัสพื้นที่หรือวันที่) ไม่รวมคีย์และบทสนทนา เพื่อให้ AI รู้ว่า \"ที่นี่\" คือที่ไหน แอปจะบอกตำบลปัจจุบันและตำบลที่คุณบันทึกไว้ (เฉพาะชื่อและรหัส) ให้ AI ทราบ';

  @override
  String get aiIntroCautionTitle => 'AI อาจผิดพลาดได้';

  @override
  String get aiIntroCautionBody =>
      'คำตอบมีไว้เพื่อการอ้างอิงเท่านั้น หากอาจมีอันตราย ให้ปกป้องตัวเองก่อน และปฏิบัติตามประกาศเตือนภัยและคำแนะนำอย่างเป็นทางการจากสำนักงานอุตุนิยมวิทยากลางและหน่วยงานรัฐ';

  @override
  String get aiIntroMcpTitle => 'สร้างเองได้';

  @override
  String get aiIntroMcpBody =>
      'ข้อมูลของ DPIP ยังเปิดให้ใช้ในรูปแบบเซิร์ฟเวอร์ MCP (อ่านอย่างเดียว ไม่ต้องใช้คีย์) เชื่อมต่อกับ Claude, ChatGPT หรือเครื่องมืออื่นที่รองรับ MCP เพื่อสร้างสิ่งของคุณเองได้';

  @override
  String get aiIntroStart => 'เริ่มตั้งค่า';

  @override
  String get aiMcpTitle => 'เซิร์ฟเวอร์ MCP ของ DPIP';

  @override
  String get aiMcpBody =>
      'ไคลเอนต์ MCP ที่รองรับ Streamable HTTP ใช้ที่อยู่นี้ได้ทันที';

  @override
  String get aiMcpCopyUrl => 'คัดลอก URL';

  @override
  String get aiMcpCopyConfig => 'คัดลอกตัวอย่างการตั้งค่า';

  @override
  String get aiMcpCopied => 'คัดลอกแล้ว';

  @override
  String get aiSettingsTitle => 'การตั้งค่า AI';

  @override
  String get aiSettingsService => 'บริการ AI';

  @override
  String get aiSettingsServiceBody =>
      'ใช้ได้กับบริการที่รองรับรูปแบบ OpenAI (/chat/completions) และการเรียกใช้เครื่องมือ แตะบริการด้านล่างเพื่อกรอก URL ให้อัตโนมัติ';

  @override
  String get aiSettingsBaseUrl => 'URL ของ API';

  @override
  String get aiSettingsBaseUrlHelper =>
      'URL หลักของ API โดยทั่วไปลงท้ายด้วย /v1';

  @override
  String get aiSettingsUrlEmpty => 'กรุณากรอก URL';

  @override
  String get aiSettingsUrlInvalid => 'URL ไม่ถูกต้อง';

  @override
  String get aiSettingsUrlInsecure =>
      'กรุณาใช้ https:// ใช้ http:// ได้เฉพาะกับโทรศัพท์เครื่องนี้เอง (localhost)';

  @override
  String get aiSettingsApiKey => 'คีย์ API';

  @override
  String get aiSettingsApiKeyHelper =>
      'เก็บไว้ในที่เก็บคีย์ของโทรศัพท์เครื่องนี้เท่านั้น เว้นว่างได้หากบริการไม่ต้องใช้คีย์';

  @override
  String get aiSettingsApiKeySaved =>
      'บันทึกคีย์แล้ว เว้นว่างไว้เพื่อใช้คีย์เดิม เปลี่ยน URL บริการแล้วคีย์จะถูกลบ';

  @override
  String get aiSettingsShowKey => 'แสดงคีย์';

  @override
  String get aiSettingsHideKey => 'ซ่อนคีย์';

  @override
  String get aiSettingsRemoveKey => 'ลบคีย์ที่บันทึกไว้';

  @override
  String get aiSettingsKeyRemoved => 'ลบคีย์แล้ว';

  @override
  String get aiSettingsModel => 'โมเดล';

  @override
  String get aiSettingsModelHelper =>
      'ต้องเป็นโมเดลที่รองรับการเรียกใช้เครื่องมือ (function calling) แตะปุ่มด้านขวาเพื่อดูรายการโมเดล';

  @override
  String get aiSettingsModelEmpty => 'กรุณากรอกหรือเลือกโมเดล';

  @override
  String get aiSettingsFetchModels => 'ดูรายการโมเดล';

  @override
  String get aiSettingsFilterModels => 'ค้นหาโมเดล';

  @override
  String get aiSettingsNoModels =>
      'บริการนี้ไม่ได้แสดงรายการโมเดล กรุณาพิมพ์ชื่อโมเดลเอง';

  @override
  String get aiSettingsSave => 'บันทึก';

  @override
  String get aiSettingsSaved => 'บันทึกแล้ว';

  @override
  String get aiSettingsSaveFailed =>
      'บันทึกการตั้งค่าไม่สำเร็จ โปรดลองอีกครั้ง';

  @override
  String get aiSettingsPrivacy => 'ความเป็นส่วนตัว';

  @override
  String get aiSettingsPrivacyBody =>
      'คีย์อยู่ในที่เก็บคีย์ของโทรศัพท์เครื่องนี้และไม่ถูกอัปโหลดไปยัง ExpTech บทสนทนาส่งระหว่างโทรศัพท์เครื่องนี้กับบริการ AI ของคุณเท่านั้นและไม่ถูกบันทึก เมื่อ AI ค้นข้อมูล จะส่งเพียงเงื่อนไขการค้นหาไปยังเซิร์ฟเวอร์ข้อมูลของ DPIP';

  @override
  String get aiSettingsForget => 'ล้างการตั้งค่า AI ทั้งหมด';

  @override
  String get aiSettingsForgetTitle => 'ล้างการตั้งค่า AI ไหม?';

  @override
  String get aiSettingsForgetBody =>
      'URL โมเดล และคีย์จะถูกลบออกจากโทรศัพท์เครื่องนี้';

  @override
  String get aiSettingsForgetConfirm => 'ล้าง';

  @override
  String get aiSettingsForgotten => 'ล้างการตั้งค่า AI แล้ว';

  @override
  String get aiToolEarthquake => 'ข้อมูลแผ่นดินไหว';

  @override
  String get aiToolWeather => 'ข้อมูลสภาพอากาศ';

  @override
  String get aiToolTyphoon => 'ข้อมูลพายุไต้ฝุ่น';

  @override
  String get aiToolTsunami => 'ข้อมูลสึนามิ';

  @override
  String get aiToolNotices => 'ประกาศภัยพิบัติ';

  @override
  String get aiToolPlaces => 'สถานที่';

  @override
  String get aiToolTimeline => 'เวลาของข้อมูล';

  @override
  String get aiToolOther => 'ข้อมูล';

  @override
  String aiToolRunning(String subject) {
    return 'กำลังค้นหา$subject…';
  }

  @override
  String aiToolDone(String subject) {
    return 'ค้นหา$subjectแล้ว';
  }

  @override
  String aiToolFailed(String subject) {
    return 'ค้นหา$subjectไม่สำเร็จ';
  }

  @override
  String get aiErrorUnauthorized =>
      'คีย์ API ไม่ถูกต้องหรือหมดอายุ หรือไม่มีสิทธิ์ใช้โมเดลนี้';

  @override
  String get aiErrorNotFound =>
      'ไม่พบ API หรือโมเดล กรุณาตรวจสอบ URL และชื่อโมเดล';

  @override
  String get aiErrorRateLimited =>
      'ถึงขีดจำกัดอัตราการใช้หรือโควตาของบริการ AI แล้ว โปรดลองใหม่ภายหลังหรือตรวจสอบแพ็กเกจ';

  @override
  String get aiErrorRejected =>
      'บริการ AI ปฏิเสธคำขอ โมเดลที่เลือกอาจไม่รองรับการเรียกใช้เครื่องมือ';

  @override
  String get aiErrorServer => 'บริการ AI ขัดข้องชั่วคราว โปรดลองใหม่ภายหลัง';

  @override
  String get aiErrorNetwork =>
      'เชื่อมต่อบริการ AI ไม่ได้ กรุณาตรวจสอบการเชื่อมต่อ';

  @override
  String get aiErrorTimeout => 'บริการ AI ใช้เวลาตอบนานเกินไป';

  @override
  String get aiErrorBadResponse =>
      'อ่านคำตอบของบริการ AI ไม่ได้ URL นี้อาจไม่ใช่ API ที่รองรับรูปแบบ OpenAI';

  @override
  String get aiErrorToolsUnavailable =>
      'เชื่อมต่อเซิร์ฟเวอร์ข้อมูล DPIP ไม่ได้ โปรดลองใหม่ภายหลัง';

  @override
  String get aiErrorTooManySteps =>
      'AI ค้นข้อมูลหลายครั้งเกินไปแต่ยังไม่ได้คำตอบ ลองถามให้เจาะจงขึ้น';

  @override
  String aiErrorServiceSaid(String detail) {
    return 'ข้อความจากบริการ: $detail';
  }

  @override
  String get locationModeTitle => 'ตำแหน่งและพื้นที่รับการแจ้งเตือน';

  @override
  String get locationModeAuto => 'อัตโนมัติ (GPS)';

  @override
  String get locationModeAutoSubtitle =>
      'ตำแหน่งและพื้นที่รับการแจ้งเตือนจะเป็นไปตามโทรศัพท์ของคุณ และอัปเดตอัตโนมัติเมื่อคุณเคลื่อนที่ แนะนำให้ใช้';

  @override
  String get locationModeManual => 'กำหนดตำบลเอง';

  @override
  String get locationModeManualSubtitle => 'ใช้ตำบลที่คุณเลือกเสมอ และปิด GPS';

  @override
  String locationModeManualSummary(String place) {
    return 'กำหนดเอง: $place';
  }

  @override
  String locationModeManualBanner(String place) {
    return 'กำลังใช้การกำหนดเอง ตำแหน่งและการแจ้งเตือนทั้งหมดถูกกำหนดไว้ที่ $place และ GPS ปิดอยู่ เมื่อคุณไม่ได้อยู่ที่นั่น คุณอาจไม่ได้รับการแจ้งเตือนฉุกเฉินของพื้นที่ที่คุณอยู่';
  }

  @override
  String get locationModeSwitchToAuto => 'กลับไปใช้อัตโนมัติ (GPS)';

  @override
  String get locationModeChangeTown => 'เปลี่ยนตำบล';

  @override
  String get locationModeWarningTitle => 'อย่ากำหนดตำแหน่งเองหากไม่จำเป็น';

  @override
  String get locationModeWarningGpsOff =>
      'GPS จะถูกปิด และตำแหน่งของคุณจะไม่เปลี่ยนตามที่คุณเคลื่อนที่อีก';

  @override
  String get locationModeWarningFixedTown =>
      'การแจ้งเตือนทั้งหมด รวมถึงการเตือนภัยแผ่นดินไหวล่วงหน้า จะส่งตามตำบลที่คุณเลือกเท่านั้น';

  @override
  String get locationModeWarningMayMiss =>
      'เมื่อไม่ได้อยู่ในตำบลนั้น คุณอาจพลาดการแจ้งเตือนฉุกเฉินของพื้นที่ที่คุณอยู่';

  @override
  String get locationModeWarningHint =>
      'โปรดใช้แบบอัตโนมัติไว้ เว้นแต่โทรศัพท์ระบุตำแหน่งไม่ได้';

  @override
  String get locationModeWarningAcknowledge =>
      'ฉันเข้าใจว่าอาจไม่ได้รับการแจ้งเตือนฉุกเฉินของพื้นที่ที่ฉันอยู่';

  @override
  String get locationModeWarningContinue => 'กำหนดเองต่อไป';

  @override
  String get locationModeKeepAuto => 'ใช้อัตโนมัติต่อไป';

  @override
  String get locationModePickTownTitle => 'เลือกตำบล';

  @override
  String get locationModeSwitchedToAuto =>
      'กลับไปใช้อัตโนมัติแล้ว กำลังระบุตำแหน่งด้วย GPS';

  @override
  String get homeManualLocationHint =>
      'ตำแหน่งถูกกำหนดเอง แตะเพื่อกลับไปใช้อัตโนมัติ';

  @override
  String locationModeWarningDismiss(int days) {
    return 'ปิด (แสดงอีกครั้งใน $days วัน)';
  }

  @override
  String get locationModeManualBadge => 'กำหนดตำแหน่งเอง';

  @override
  String get eventHazardEarthquake => 'แผ่นดินไหว';

  @override
  String get eventHazardTsunami => 'สึนามิ';

  @override
  String get eventHazardWind => 'ลมแรง';

  @override
  String get eventHazardHeavyRain => 'ฝนตกหนัก';

  @override
  String get eventHazardFlood => 'น้ำท่วม';

  @override
  String get eventHazardRiverRise => 'ระดับน้ำในแม่น้ำ';

  @override
  String get eventHazardDamRelease => 'การระบายน้ำจากเขื่อน';

  @override
  String get eventHazardSwell => 'คลื่นสูง';

  @override
  String get eventHazardDebrisFlow => 'ดินโคลนถล่ม';

  @override
  String get eventHazardLandslideDam => 'เขื่อนธรรมชาติจากดินถล่ม';

  @override
  String get eventHazardThunderstorm => 'พายุฝนฟ้าคะนอง';

  @override
  String get eventHazardFog => 'หมอกหนา';

  @override
  String get eventHazardRoadClosure => 'ปิดถนน';

  @override
  String get eventHazardAnnouncement => 'ประกาศ';

  @override
  String get eventHazardClosure => 'หยุดงานและหยุดเรียน';

  @override
  String get eventHazardOther => 'อื่น ๆ';

  @override
  String get eventStatusCancelled => 'ยกเลิกแล้ว';

  @override
  String get eventStatusOpenEnded => 'ยังไม่กำหนดเวลาสิ้นสุด';

  @override
  String get eventStatusActive => 'มีผลอยู่';

  @override
  String get eventStatusEnded => 'สิ้นสุดแล้ว';

  @override
  String eventReportSerial(int serial) {
    return 'รายงาน $serial';
  }

  @override
  String get eventReportKindIssue => 'ออกประกาศ';

  @override
  String get eventReportKindUpdate => 'อัปเดต';

  @override
  String get eventReportKindCorrect => 'แก้ไขแล้ว';

  @override
  String get eventReportKindCancel => 'ยกเลิก';

  @override
  String get eventReportKindUnknown => 'ไม่ทราบ';

  @override
  String get eventDetailTitle => 'รายละเอียดเหตุการณ์';

  @override
  String get eventDetailReports => 'รายงานทั้งหมด';

  @override
  String eventDetailEnds(String time) {
    return 'สิ้นสุด: $time';
  }

  @override
  String get eventDetailEndsUndetermined => 'ยังไม่กำหนด';

  @override
  String get eventDetailShowOriginal => 'แสดงต้นฉบับ';

  @override
  String get eventDetailShowTranslation => 'แสดงคำแปล';

  @override
  String eventDetailShowAll(int count) {
    return 'แสดงทั้งหมด ($count)';
  }

  @override
  String get eventDetailShowLess => 'แสดงน้อยลง';

  @override
  String get eventDetailEewLatest => 'ค่าประมาณล่าสุด';

  @override
  String get eventDetailIntensityByArea => 'ความรุนแรงตามพื้นที่';

  @override
  String get eventDetailMissingStations => 'สถานีที่ไม่ส่งข้อมูล';

  @override
  String get eventDetailTsunamiByArea => 'การคาดการณ์ตามพื้นที่';

  @override
  String get eventDetailTsunamiObserved => 'ค่าที่ตรวจวัดได้';

  @override
  String get eventDetailAffectedAreas => 'พื้นที่ได้รับผลกระทบ';

  @override
  String get eventDetailStations => 'สถานีตรวจวัด';

  @override
  String get eventFactMagnitude => 'ขนาด';

  @override
  String get eventFactDepth => 'ความลึก';

  @override
  String get eventFactMaxIntensity => 'ความรุนแรงสูงสุด';

  @override
  String get eventFactEpicenter => 'จุดศูนย์กลาง';

  @override
  String get eventFactOriginTime => 'เวลาเกิดเหตุ';

  @override
  String get eventFactSerial => 'รายงานที่';

  @override
  String get eventFactWaveHeight => 'ความสูงคลื่น';

  @override
  String get eventFactArrivalTime => 'เวลาที่มาถึง';

  @override
  String get eventFactRainfall => 'ฝนรายชั่วโมง';

  @override
  String get eventFactWindSpeed => 'ความเร็วลม';

  @override
  String get eventFactGust => 'ลมกระโชก';

  @override
  String get eventFactVisibility => 'ทัศนวิสัย';

  @override
  String get eventFactWaterLevel => 'ระดับน้ำ';

  @override
  String get eventFactWarningLevel => 'ระดับเตือนภัย';

  @override
  String get eventFactLightningStrikes => 'จำนวนฟ้าผ่า';

  @override
  String get eventFactRoad => 'ถนน';

  @override
  String get eventFactLocation => 'สถานที่';

  @override
  String get eventFactStation => 'สถานี';

  @override
  String get eventUntranslatedTag => 'ยังไม่ได้แปล';

  @override
  String get eventUntranslatedNotice =>
      'เนื้อหานี้ยังไม่ได้แปลเป็นภาษาของคุณ จึงแสดงต้นฉบับภาษาจีนไว้ก่อน';

  @override
  String get liveUpdateChannelName => 'อัปเดตสดการเตือนแผ่นดินไหวล่วงหน้า';

  @override
  String get liveUpdateChannelDescription =>
      'แสดงรายงานล่าสุดและการนับถอยหลังก่อนแรงสั่นมาถึงไว้ในแถบสถานะ โดยไม่มีเสียง';

  @override
  String get liveUpdateKindWarning => 'การเตือนแผ่นดินไหวฉุกเฉิน';

  @override
  String get liveUpdateKindForecast => 'การเตือนแผ่นดินไหวล่วงหน้า';

  @override
  String get liveUpdateKindCancelled => 'รายงานยกเลิก';

  @override
  String liveUpdateSerialFinal(int serial) {
    return '#$serial (ฉบับสุดท้าย)';
  }

  @override
  String liveUpdateSerialCancelled(int serial) {
    return '#$serial (ยกเลิก)';
  }

  @override
  String get liveUpdateSourceCwa => 'CWA';

  @override
  String get liveUpdatePrecisionUsable => 'ความแม่นยำใช้ได้';

  @override
  String get liveUpdatePrecisionLow => 'ความแม่นยำต่ำ';

  @override
  String get liveUpdatePrecisionAssumed => 'จุดศูนย์กลางสมมติ';

  @override
  String get liveUpdateNoSourceParameters =>
      'ไม่มีการประมาณค่าพารามิเตอร์ของแหล่งกำเนิด';

  @override
  String get liveUpdateLocalRealtime => 'ตำแหน่งนี้ · เรียลไทม์';

  @override
  String get liveUpdateMaxEstimate => 'สูงสุดที่คาด';

  @override
  String get liveUpdateArrived => 'มาถึงแล้ว';

  @override
  String get liveUpdateCancelledChip => 'ยกเลิก';

  @override
  String get liveUpdateNotProvided => 'ไม่มี';

  @override
  String get liveUpdateNoteCancelled =>
      'การเตือนแผ่นดินไหวฉุกเฉินเมื่อสักครู่ถูกยกเลิกแล้ว';

  @override
  String get liveUpdateNoteFinal => 'โปรดติดตามข้อมูลต่อจากนี้';

  @override
  String get liveUpdateNoteSevere =>
      'การเตือนพิเศษของการเตือนแผ่นดินไหวฉุกเฉิน โปรดระวังความปลอดภัยของตนเอง';

  @override
  String get liveUpdateNoteFirstAlert =>
      'มีการออกการเตือนแผ่นดินไหวฉุกเฉินแล้ว โปรดระวังแรงสั่นสะเทือนรุนแรง';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return 'ตรวจพบความเร่งสูง จึงประมาณความรุนแรงไว้ที่ $intensity';
  }

  @override
  String get liveUpdateNoteDirect =>
      'ความรุนแรงที่ประมาณโดยตรงจากข้อมูลเรียลไทม์';

  @override
  String get liveUpdateNoteLowPrecision =>
      'ใช้สถานีตรวจวัดเพียงจำนวนจำกัด ความแม่นยำของจุดศูนย์กลางอาจต่ำ';

  @override
  String get liveUpdateDisclaimer => 'ผลสุดท้ายให้ยึดตามที่ CWA ประกาศ';

  @override
  String get liveUpdateIntensityLevelSuffix => '';

  @override
  String get liveUpdateIntensityLowerSuffix => '−';

  @override
  String get liveUpdateIntensityUpperSuffix => '+';

  @override
  String get liveUpdateArrivalLabel => 'การมาถึง';

  @override
  String get notifyVolumeSection => 'ระดับเสียง';

  @override
  String get notifyVolumeExplain =>
      'ระดับเสียงนาฬิกาปลุกมักยังดังแม้โทรศัพท์ปิดเสียงหรือตั้งเป็นสั่น ส่วนระดับเสียงการแจ้งเตือนจะเป็นไปตามระดับเสียงการแจ้งเตือนของโทรศัพท์ และไม่ดังเมื่อปิดเสียง';

  @override
  String get notifyVolumeChoiceAlarm => 'ระดับเสียงนาฬิกาปลุก';

  @override
  String get notifyVolumeChoiceNotification => 'ระดับเสียงการแจ้งเตือน';

  @override
  String get notifyVolumeChoiceByLevel => 'ตามระดับการเตือนภัย';

  @override
  String get notifyVolumeChoiceByLevelDetail =>
      'การเตือนภัยร้ายแรงใช้ระดับเสียงนาฬิกาปลุก ที่เหลือใช้ระดับเสียงการแจ้งเตือน';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume (ค่าเริ่มต้น)';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => 'จุดน้ำค้าง';

  @override
  String get homeDetailRainChance => 'โอกาสฝนตก';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return 'สูงสุด $pop% · ความชื้นเฉลี่ย $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return 'ฝนตกหนักสุด $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return 'ลมแรงสุด $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return 'รู้สึกเหมือน $min°–$max°';
  }

  @override
  String get homeDetailElevation => 'ระดับความสูง';

  @override
  String homeDetailBeaufort(String level) {
    return 'ระดับ $level';
  }

  @override
  String get moreSectionAccount => 'บัญชี';

  @override
  String get accountTitle => 'บัญชี ExpTech';

  @override
  String get accountSignedOut => 'ยังไม่ได้เข้าสู่ระบบ';

  @override
  String get accountOptional =>
      'ไม่จำเป็นต้องเข้าสู่ระบบ การเตือนแผ่นดินไหว สภาพอากาศ และการแจ้งเตือนใช้ได้โดยไม่ต้องมีบัญชี';

  @override
  String get accountSignIn => 'เข้าสู่ระบบหรือสมัคร';

  @override
  String get accountSigningIn => 'กำลังเข้าสู่ระบบ…';

  @override
  String get accountSignInHint =>
      'เบราว์เซอร์จะเปิดขึ้น กรอกอีเมลและรหัสยืนยันที่ได้รับ ไม่ต้องใช้รหัสผ่าน การเข้าสู่ระบบครั้งแรกจะสร้างบัญชีให้';

  @override
  String accountUserId(String id) {
    return 'รหัสผู้ใช้ $id';
  }

  @override
  String get accountManage => 'จัดการบัญชี';

  @override
  String get accountDelete => 'ลบบัญชี';

  @override
  String get accountDeleteHint => 'เปิดเว็บไซต์เพื่อลบบัญชีให้เสร็จสิ้น';

  @override
  String get accountSignOut => 'ออกจากระบบ';

  @override
  String get accountSignOutTitle => 'ออกจากระบบบัญชี ExpTech ไหม';

  @override
  String get accountSignOutBody =>
      'ข้อมูลการเข้าสู่ระบบจะถูกลบออกจากโทรศัพท์เครื่องนี้ และสิทธิ์การเข้าถึงจะถูกเพิกถอน';

  @override
  String get accountSignOutNotRevoked =>
      'ออกจากระบบบนโทรศัพท์เครื่องนี้แล้ว แต่ติดต่อเซิร์ฟเวอร์ไม่ได้ จึงเพิกถอนสิทธิ์การเข้าถึงไม่ได้ คุณสามารถลบโทเค็นชื่อ “DPIP” ในหน้าจัดการบัญชีได้';

  @override
  String get accountErrorNetwork =>
      'ติดต่อเซิร์ฟเวอร์เข้าสู่ระบบไม่ได้ โปรดตรวจสอบเครือข่ายแล้วลองอีกครั้ง';

  @override
  String get accountErrorServer =>
      'เซิร์ฟเวอร์เข้าสู่ระบบมีปัญหา โปรดลองอีกครั้งในภายหลัง';

  @override
  String get accountErrorRejected => 'การเข้าสู่ระบบไม่สำเร็จ โปรดลองอีกครั้ง';

  @override
  String get accountErrorTooManyTokens =>
      'บัญชีนี้มีโทเค็น API ครบจำนวนสูงสุดแล้ว โปรดลบโทเค็นที่ไม่ใช้ในหน้าจัดการบัญชี แล้วเข้าสู่ระบบอีกครั้ง';

  @override
  String get accountErrorNoBrowser => 'เปิดเบราว์เซอร์ไม่ได้';

  @override
  String get accountErrorStorage =>
      'โทรศัพท์เครื่องนี้จัดเก็บข้อมูลการเข้าสู่ระบบอย่างปลอดภัยไม่ได้ จึงยังไม่ได้เข้าสู่ระบบ';

  @override
  String get accountErrorExpired =>
      'การเข้าสู่ระบบใช้ไม่ได้แล้ว โปรดเข้าสู่ระบบอีกครั้ง';

  @override
  String get mapEventNoArea => 'เหตุการณ์นี้ไม่มีพื้นที่ให้แสดง';

  @override
  String get mapEventAreaFailed => 'โหลดพื้นที่ของเหตุการณ์ไม่ได้';

  @override
  String yearReviewTitle(int year) {
    return 'ย้อนดูปี $year ของคุณ';
  }

  @override
  String get yearReviewBannerSubtitle => 'ดูปีที่คุณใช้ DPIP ไปด้วยกัน';

  @override
  String get yearReviewClose => 'ปิด';

  @override
  String yearReviewIntroHeadline(int year) {
    return 'ย้อนดูปี $year ของคุณ';
  }

  @override
  String get yearReviewIntroBody =>
      'ตลอดปีนี้ DPIP อยู่เคียงข้างคุณทั้งเรื่องแผ่นดินไหวและอากาศ';

  @override
  String get yearReviewTapHint => 'แตะเพื่อไปต่อ';

  @override
  String get yearReviewPrivacyNote =>
      'ข้อมูลในเครื่องจะไม่ถูกอัปโหลดไปยังเซิร์ฟเวอร์';

  @override
  String get yearReviewUsageTitle => 'การใช้งานแอป';

  @override
  String get yearReviewUsageEmpty => 'ยังไม่มีบันทึกการใช้งาน แล้วพบกันปีหน้า';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return 'เริ่มบันทึกตั้งแต่ $date แล้วพบกันปีหน้า';
  }

  @override
  String get yearReviewUsageOpens => 'จำนวนครั้งที่เปิด';

  @override
  String get yearReviewUsageActiveDays => 'จำนวนวันที่ใช้งาน';

  @override
  String get yearReviewUsageMinutes => 'เวลาใช้งาน';

  @override
  String get yearReviewUsageBusiestHour => 'ช่วงเวลาที่เปิดบ่อยที่สุด';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => 'หน้าจอที่เปิดบ่อยที่สุด';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count วัน',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count นาที',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => 'สถานที่ที่ไปมา';

  @override
  String get yearReviewTrackEmpty =>
      'ระบบจะบันทึกเส้นทางเมื่อเปิดตำแหน่งเบื้องหลัง';

  @override
  String get yearReviewTrackKmLabel => 'ระยะทาง (กม.)';

  @override
  String yearReviewTrackLoop(String laps) {
    return 'เทียบเท่าเดินรอบไต้หวัน $laps รอบ';
  }

  @override
  String get yearReviewTrackPlaces => 'สถานที่ที่ไป';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count แห่ง',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => 'จุดพิกัด';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count จุด',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => 'เดือนที่ออกเดินทางมากที่สุด';

  @override
  String yearReviewTrackMonth(int month) {
    return 'เดือน $month';
  }

  @override
  String get yearReviewTrackNorth => 'เหนือสุด';

  @override
  String get yearReviewTrackSouth => 'ใต้สุด';

  @override
  String get yearReviewTrackEast => 'ตะวันออกสุด';

  @override
  String get yearReviewTrackWest => 'ตะวันตกสุด';

  @override
  String yearReviewCoordinate(String lat, String lng) {
    return '$lat°N $lng°E';
  }

  @override
  String get yearReviewQuakesTitle => 'แผ่นดินไหวที่รู้สึกได้';

  @override
  String get yearReviewQuakesEmpty => 'ตั้งตำแหน่งที่อยู่เพื่อดูข้อมูลนี้';

  @override
  String get yearReviewQuakesFelt => 'จำนวนครั้งที่ความรุนแรง 1 ขึ้นไป';

  @override
  String get yearReviewQuakesNone => 'ปีนี้ไม่มีแผ่นดินไหวที่รู้สึกได้';

  @override
  String get yearReviewQuakesMaxIntensity => 'ความรุนแรงสูงสุด';

  @override
  String get yearReviewQuakesStrongest => 'ครั้งที่แรงที่สุด';

  @override
  String get yearReviewQuakesMagnitudeLabel => 'ขนาด';

  @override
  String yearReviewQuakesCity(String city) {
    return 'คำนวณสำหรับ$city';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return '$year ของคุณกับ DPIP';
  }

  @override
  String get yearReviewSummaryOpens => 'จำนวนครั้งที่เปิด';

  @override
  String get yearReviewSummaryDistance => 'ระยะทาง';

  @override
  String get yearReviewSummaryQuakes => 'แผ่นดินไหวที่รู้สึกได้';

  @override
  String get yearReviewSummaryNoData => 'ยังไม่มีข้อมูล';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ครั้ง',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km กม.';
  }

  @override
  String get yearReviewShare => 'แชร์';

  @override
  String get yearReviewShareFailed => 'แชร์ไม่สำเร็จ ลองอีกครั้ง';

  @override
  String yearReviewShareSubject(int year) {
    return 'ย้อนดูปี $year ของฉัน';
  }

  @override
  String get yearReviewPlacesTitle => 'สถานที่ที่คุณอยู่';

  @override
  String get yearReviewPlacesTowns => 'ตำบลที่ไปมา';

  @override
  String get yearReviewPlacesTopTitle => 'อยู่ที่นานที่สุด';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours ชม.';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town ($city)';
  }

  @override
  String get yearReviewPlacesOvernight => 'ค้างคืนบ่อยที่สุด';

  @override
  String get yearReviewPlacesEmpty =>
      'ระบบจะบันทึกสถานที่ที่ไปเมื่อเปิดตำแหน่งเบื้องหลัง';

  @override
  String get yearReviewWeatherTitle => 'อากาศ ณ ที่อยู่ของคุณ';

  @override
  String get yearReviewWeatherHottest => 'ร้อนที่สุด';

  @override
  String get yearReviewWeatherColdest => 'หนาวที่สุด';

  @override
  String get yearReviewWeatherWettest => 'ฝนสูงสุดในหนึ่งชั่วโมง (มม.)';

  @override
  String get yearReviewWeatherDays => 'จำนวนวันที่บันทึก';

  @override
  String get yearReviewWeatherEmpty => 'ยังไม่มีบันทึกอากาศ';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return 'เริ่มบันทึกตั้งแต่ $date แล้วพบกันปีหน้า';
  }

  @override
  String get yearReviewQuakeMonthsTitle => 'แผ่นดินไหวที่รู้สึกได้รายเดือน';

  @override
  String get yearReviewQuakeMonthsByMonth => 'จำนวนรายเดือน';

  @override
  String get yearReviewQuakeDistribution => 'การกระจายตามความรุนแรง';

  @override
  String get yearReviewQuakeLatest => 'ครั้งล่าสุด';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => 'เลือกรูปภาพ';

  @override
  String get yearReviewPictureSummary => 'ภาพรวม';

  @override
  String get yearReviewPictureUsage => 'การใช้แอป';

  @override
  String get yearReviewPicturePlaces => 'สถานที่';

  @override
  String get yearReviewPictureTrack => 'เส้นทาง';

  @override
  String yearReviewPictureTrackNote(int month) {
    return 'รูปนี้แสดงเส้นทางคร่าวๆ ของคุณในเดือนที่ $month ละเอียดประมาณ 1 กม. ผู้ที่เห็นอาจเดาได้ว่าคุณมักอยู่ที่ไหน';
  }

  @override
  String get yearReviewPictureFailed => 'สร้างรูปภาพไม่สำเร็จ ลองอีกครั้ง';

  @override
  String get yearReviewPictureSummaryCaption => 'ทั้งปีของคุณในรูปเดียว';

  @override
  String get yearReviewPictureUsageCaption => 'ช่วงเวลาที่คุณเปิด DPIP';

  @override
  String get yearReviewPicturePlacesCaption => 'ตำบลที่คุณไป บนแผนที่';

  @override
  String get yearReviewTaiwanQuakesTitle => 'แผ่นดินไหวในไต้หวันในปีนี้';

  @override
  String get yearReviewTaiwanQuakesCount =>
      'แผ่นดินไหวระดับความรุนแรง 4.0 ขึ้นไป';

  @override
  String get yearReviewTaiwanQuakesLegend =>
      'สีของแต่ละเขตแสดงความรุนแรงสูงสุดในปีนี้ ✕ คือจุดเหนือศูนย์กลางแผ่นดินไหว ยิ่งรุนแรงยิ่งใหญ่';

  @override
  String get yearReviewTaiwanQuakesByMonth =>
      'แผ่นดินไหวระดับ 4.0 ขึ้นไปตามเดือน';

  @override
  String get yearReviewTaiwanQuakesEmpty =>
      'ไม่สามารถ取得ข้อมูลแผ่นดินไหวทั่วประเทศ';

  @override
  String get yearReviewTaiwanQuakesNone =>
      'ไม่มีแผ่นดินไหวระดับ 4.0 ขึ้นไปในปีนี้';
}
