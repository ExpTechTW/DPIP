// coverage:ignore-file

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String typhoonValueLat(String lat) {
    return '北緯 $lat 度';
  }

  @override
  String get onboardingSkipBody =>
      '位置情報と通知を許可しないと、DPIP はお近くの地震や災害をリアルタイムでお知らせできません。設定から後で許可することもできます。';

  @override
  String get rainInterval24h => '24時間';

  @override
  String homeRainTrendHeavyStopping(int minutes) {
    return '$minutes分後に大雨が止む見込みです';
  }

  @override
  String get mapTimelineObserved => '観測';

  @override
  String get mapTimelineScrubPaused =>
      '操作が速すぎるため、フレーム更新を一時停止しました。速度を落とすと再開します。';

  @override
  String get regionSelectTitle => '地域を選択';

  @override
  String get skyTimeNoon => '正午';

  @override
  String get radarCountyOutlineSubtitle => 'レーダーエコーの下でも県市境界が見えるようにします。';

  @override
  String get mapLayerSatelliteB03 => 'ひまわり 可視赤(B03)';

  @override
  String get reportFilterIntensity => '震度';

  @override
  String get mapLayerLightning => '雷';

  @override
  String get restroomTypeMale => '男性用トイレ';

  @override
  String get meshtasticLastReceived => '最終受信';

  @override
  String get reportDetailSortByCounty => '地域順に並べ替え';

  @override
  String get onboardingPermUnusedApp => 'アプリを有効に保つ';

  @override
  String get onboardingPermUnusedAppDesc =>
      'Android はしばらく開いていないアプリを一時停止し、権限を取り消します。その結果、災害警報が現在地に届かなくなります。';

  @override
  String get onboardingPermBackgroundExec => 'バックグラウンド動作';

  @override
  String get onboardingPermBackgroundExecDesc =>
      'オフにすると、位置を報告するためのアプリ起動が行われません。';

  @override
  String get onboardingPermVendorPower => 'メーカーの電池設定';

  @override
  String onboardingPermVendorPowerDesc(String brand) {
    return '$brand は最近開いていないアプリのバックグラウンド動作を停止します。アプリからは検出も変更もできないため、手動で許可してください。';
  }

  @override
  String get homeRainTrendScattered => 'にわか雨の可能性があります';

  @override
  String get meshtasticUptime => '稼働時間';

  @override
  String get weatherRankingTempExtremes => '気温極値';

  @override
  String get themeLight => 'ライト';

  @override
  String get mapTerrainReliefHint => 'ベースマップに地形の陰影を表示';

  @override
  String get meshtasticEmptyMessage => '(空メッセージ)';

  @override
  String get moreSectionRegion => '地域';

  @override
  String get mapLayerSatellite => 'ひまわり 赤外線(B13)';

  @override
  String get aedHoursSaturday => '土曜の開館時間';

  @override
  String get moonPhaseNew => '新月';

  @override
  String get notifySectionEew => '緊急地震速報';

  @override
  String get mapResetNorth => '北を上にする';

  @override
  String get rainInterval2d => '2日';

  @override
  String get mapTownLabelsHint => '拡大すると郷鎮名を表示';

  @override
  String get commonCancel => 'キャンセル';

  @override
  String get notifyOptTsunamiWarning => '津波警報のみ';

  @override
  String get mapLayerSatelliteBtdFog => 'ひまわり 夜間霧';

  @override
  String get moreSectionAdvanced => '詳細設定';

  @override
  String get moreSectionMesh => 'メッシュネットワーク';

  @override
  String get weatherRankingExtremeRange => '日較差';

  @override
  String get permissionsTitle => '権限チェック';

  @override
  String get permissionsAttention => '権限の確認が必要です';

  @override
  String get permissionsBody =>
      'DPIP がすぐに通知するには、これらの権限が必要です。通知が届かない場合、たいていはいずれかが未許可です。';

  @override
  String get notifySettingsMenu => '通知設定';

  @override
  String mapAppDefault(String app) {
    return '$app（デフォルト）';
  }

  @override
  String get trendRange24h => '24時間';

  @override
  String get mapLayerStyleJmaTooltip => 'グレースケールをベースに −40 °C 以下を着色し、雲頂高度を強調';

  @override
  String get mapLayerRain => '降水量';

  @override
  String get mapLayerQpesums => '1時間降水量予報';

  @override
  String get mapOverlaySectionMap => '地図';

  @override
  String get mapTerrainRelief => '地形の立体感';

  @override
  String get mapLegendCollapse => '凡例を閉じる';

  @override
  String get updateAvailableTitle => '新しいバージョン';

  @override
  String updateAvailableBody(String version) {
    return 'バージョン $version が公開されました。';
  }

  @override
  String get updateAvailableStoreBody => 'ストアで新しいアップデートが利用できます。';

  @override
  String get updateSkip => '今回はスキップ';

  @override
  String get updateViewChangelog => '更新内容を見る';

  @override
  String get updateOpenAppStore => 'App Store';

  @override
  String get updateOpenTestFlight => 'TestFlight';

  @override
  String get updateOpenPlayStore => 'Play ストア';

  @override
  String get updateDownload => 'ダウンロード';

  @override
  String get updateNow => '今すぐアップデート';

  @override
  String get updateSourceGitHub => 'GitHub';

  @override
  String updateVersionChange(String from, String to) {
    return '$from から $to へ';
  }

  @override
  String get changelogShowSnapshots => 'スナップショットを表示';

  @override
  String get changelogTitle => '更新履歴';

  @override
  String get reportFilterOrderDesc => '降順';

  @override
  String get meshtasticExcludeMqttSubtitle =>
      'インターネット経由で橋渡しされたノード(無線では受信していません)';

  @override
  String get reportFilterIntensityInfoTitle => '震度の新制と旧制';

  @override
  String get mapLayerTyphoon => '台風';

  @override
  String get radarOverlayMenuTooltip => 'レーダーレイヤー設定';

  @override
  String get meshtasticNodes => 'ノード';

  @override
  String get meshtasticSend => '送信';

  @override
  String get typhoonOverlayStormL7Tooltip => '強風域 + 平均円（紫）';

  @override
  String get aedType => '種類';

  @override
  String get termsOfService => '利用規約';

  @override
  String get typhoonLegendCircle25 => '暴風域（50kt）';

  @override
  String get sponsorTitle => 'DPIP を支援';

  @override
  String get mapNavSatellite => '衛星';

  @override
  String homeRainTrendUpdated(String time) {
    return '更新 $time';
  }

  @override
  String get onboardingNext => '次へ';

  @override
  String get weatherRankingMergeTown => '町村';

  @override
  String get mapLayerMonitor => '強震モニタ';

  @override
  String get moreYoutube => 'YouTube';

  @override
  String get moreThreads => 'DPIP 公式 Threads';

  @override
  String get moreInstagram => 'DPIP 公式 Instagram';

  @override
  String get moreFacebook => 'DPIP 公式 Facebook ページ';

  @override
  String get sponsorSubscriptions => 'サブスクリプション';

  @override
  String typhoonValueLon(String lon) {
    return '東経 $lon 度';
  }

  @override
  String get skyTime => '空の時刻';

  @override
  String get weatherModeCloudy => '曇り';

  @override
  String get skyTimeDusk => '薄暮';

  @override
  String get meshtasticFirmware => 'ファームウェア';

  @override
  String get reportFilterDateEndNote => '終了日：当日 24:00（台北時間）';

  @override
  String get reportFilterSortMagnitude => '規模';

  @override
  String get meshtasticSilent => 'サイレント';

  @override
  String get mapLayerCategoryEarthquake => '地震と津波';

  @override
  String get mapLayerSatelliteB12 => 'ひまわり オゾン(B12)';

  @override
  String get restroomCategoryOther => 'その他';

  @override
  String homeForecastHighLow(String high, String low) {
    return '最高 $high°C · 最低 $low°C';
  }

  @override
  String homeForecastAxisTemp(String temp) {
    return '$temp°C';
  }

  @override
  String get locationBannerFix => '設定を開く';

  @override
  String get mapLegendExpand => '凡例';

  @override
  String get monitorIntensityRanking => '各地の震度順位';

  @override
  String get eewNone => '現在、緊急地震速報はありません';

  @override
  String typhoonTyNo(String no) {
    return 'TY $no';
  }

  @override
  String get notifyOptTsunamiAll => '津波情報・津波警報';

  @override
  String get meshtasticLayerOptions => 'ノードオプション';

  @override
  String get onboardingAgreeContinue => '同意して続行';

  @override
  String get commonRetry => '再試行';

  @override
  String get meshtasticNodeId => 'ノード ID';

  @override
  String reportDetailNumbered(String number) {
    return 'No.$number 顕著有感地震';
  }

  @override
  String get typhoonOverlayStormBandSubtitle => '平均円付き';

  @override
  String get disasterMapOverlayRestroomTooltip => 'トイレを表示';

  @override
  String get weatherRankingTitle => '観測ランキング';

  @override
  String get homeRainTrendHeavySustained => '今後1時間は大雨が続きます';

  @override
  String get notifySectionTsunami => '津波';

  @override
  String get restroomCategoryPark => '公園';

  @override
  String get moreLinkOpenFailed => 'リンクを開けませんでした';

  @override
  String get themeDark => 'ダーク';

  @override
  String get sponsorRestore => '購入を復元';

  @override
  String get meshtasticChannelWorking => 'DPIP チャンネルを設定中…';

  @override
  String get meshtasticRegionSwitch => 'TW 地域に切り替え';

  @override
  String get meshtasticTraffic => 'トラフィック';

  @override
  String get mapLayerStyleBdTooltip => 'Dvorak BD カーブ——熱帯低気圧の強度解析に使う階段グレースケール';

  @override
  String get disasterMapOverlayAedTooltip => 'AEDの位置を表示';

  @override
  String get mapLayerHumidity => '湿度';

  @override
  String get mapLayerSatelliteTransparentNight => '夜間 = 透明、地図が透ける';

  @override
  String get meshtasticScanning => 'スキャン中…';

  @override
  String regionSelectFull(int max) {
    return '地域は最大 $max 件まで登録できます';
  }

  @override
  String get meshtasticNewMessages => '新着';

  @override
  String get meshtasticBatteryHistory => 'バッテリー履歴';

  @override
  String get meshtasticStatAvg => '平均';

  @override
  String get meshtasticStatPeak => 'ピーク';

  @override
  String get meshtasticStatDrain => '消費';

  @override
  String get meshtasticStatEta => '残り目安';

  @override
  String get meshtasticStatFull => '満充電まで';

  @override
  String get meshtasticStatTrend => '傾向';

  @override
  String get meshtasticStatCharging => '充電中';

  @override
  String get meshtasticStatStable => '安定';

  @override
  String get meshtasticNodesTotal => '既知';

  @override
  String get meshtasticNodesOnline => 'オンライン';

  @override
  String get meshtasticRx => '受信';

  @override
  String get meshtasticTx => '送信';

  @override
  String get meshtasticNodesHistory => 'ノード数履歴';

  @override
  String get meshtasticTrafficHistory => 'トラフィック履歴';

  @override
  String meshtasticEtaHours(int n) {
    return '約$n時間';
  }

  @override
  String meshtasticEtaDays(int n) {
    return '約$n日';
  }

  @override
  String get meshtasticTitle => 'Meshtastic';

  @override
  String get moreWebsiteTitle => 'ExpTech 公式サイト';

  @override
  String get navMore => 'その他';

  @override
  String get meshtasticDpipChannel => 'DPIP チャンネル';

  @override
  String get disasterMapOverlaySectionLayers => 'レイヤー';

  @override
  String get mapLayerSatelliteB05 => 'ひまわり 近赤外(B05)';

  @override
  String get typhoonLabelNe => '北東';

  @override
  String get meshtasticCopied => 'メッセージをコピーしました';

  @override
  String get reportListEmpty => '地震報告はありません';

  @override
  String get reportListEnd => 'これ以上ありません';

  @override
  String get mapLayerSatelliteTruecolor => 'ひまわり トゥルーカラー';

  @override
  String get typhoonOverlaySectionExtra => 'オーバーレイ';

  @override
  String get eewSWave => 'S波';

  @override
  String get meshtasticBusyTitle => '別のアプリがこの無線機を使用中です';

  @override
  String get restroomCategoryCultural => '文化・娯楽施設';

  @override
  String get typhoonLabelWind => '中心付近の最大風速';

  @override
  String get radarGlobalOutlineHint => '各国の国境外枠';

  @override
  String get notifyEvacuation => '防災情報';

  @override
  String get typhoonLegendCircle15 => '強風域（30kt）';

  @override
  String get dataSectionAstronomy => '天文';

  @override
  String get homeRainTrendLightSustained => '今後1時間は小雨が続きます';

  @override
  String get commonError => '問題が発生しました';

  @override
  String get moonPhaseWaningCrescent => '下弦の月';

  @override
  String get meshtasticPower => '電源';

  @override
  String get mapTimelineNow => '現在';

  @override
  String reportFilterRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get reportDetailOpenReport => 'レポートページ';

  @override
  String get trendRange7d => '7日間';

  @override
  String typhoonWarningAreas(String areas) {
    return '対象地域：$areas';
  }

  @override
  String get rainIntervalSection => '集計時間';

  @override
  String get notifyTitle => '通知';

  @override
  String get meshtasticTxPower => 'TX 出力';

  @override
  String get restroomCategoryLabel => '区分';

  @override
  String get sponsorRestoring => '購入を復元しています…';

  @override
  String get sponsorIntro =>
      'DPIP はリアルタイムの防災情報の提供に取り組んでおり、広告やその他の収益モデルはありません。皆さまのご支援はサーバーの運用と継続的な開発に役立ちます。';

  @override
  String get typhoonLabelStormAvg => '暴風域の平均半径';

  @override
  String get restroomCategoryCommercial => '商業・営業施設';

  @override
  String get aedRegion => '地域';

  @override
  String homeRainTrendLightStopping(int minutes) {
    return '$minutes分後に小雨が止む見込みです';
  }

  @override
  String get reportDetailInfo => '詳細情報';

  @override
  String get mapNavWind => '風向';

  @override
  String get windForecastOverlayMenuTooltip => '風予報レイヤー設定';

  @override
  String homeRainTrendMinute(int minute) {
    return '$minute分';
  }

  @override
  String get rainInterval6h => '6時間';

  @override
  String get restroomTypeUnspecified => '未設定';

  @override
  String get typhoonOverlayProbabilityHint => '予報円を隠します';

  @override
  String get mapLayerSatelliteGlobalOutline => '国境線';

  @override
  String get mapNavTemperature => '気温';

  @override
  String get typhoonLegendForecastPoint => '予報点';

  @override
  String get reportListYesterday => '昨日';

  @override
  String get moreSectionLinks => '関連リンク';

  @override
  String get feedOffline => '接続が切断されました';

  @override
  String freshnessSavedCopy(String age) {
    return '接続できません・$age前のデータを表示中';
  }

  @override
  String get freshnessSavedCopyUnknownAge => '接続できません・保存済みのデータを表示中';

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count分',
    );
    return '$_temp0';
  }

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count時間',
    );
    return '$_temp0';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count日',
    );
    return '$_temp0';
  }

  @override
  String get feedReplaying => '再生中';

  @override
  String get mapLayerStyleBd => 'Dvorak BD';

  @override
  String get moreSectionDisplay => '表示';

  @override
  String get rainInterval3d => '3日';

  @override
  String get defaultMapLayerSubtitle =>
      '地図タブを開いたときに表示するレイヤーです。下部ナビのアイコンとラベルもこれに合わせます。';

  @override
  String get aedDescription => '備考';

  @override
  String get typhoonOverlayWeatherRadarTooltip => '通報時刻に最も近いレーダー';

  @override
  String get onboardingPermLocationDesc => 'あなたの所在地に合わせて警報を配信します。';

  @override
  String get mapLayerSatelliteB16 => 'ひまわり 二酸化炭素(B16)';

  @override
  String get homeActiveEventsEmpty => '発生中の事象はありません';

  @override
  String get typhoonLabelPosition => '中心位置';

  @override
  String get weatherRankingBy => '並び';

  @override
  String get typhoonIntensityMild => '弱い台風';

  @override
  String get windForecastGlobalOutlineHint => '各国の国境外枠';

  @override
  String get rainInterval1h => '1時間';

  @override
  String get eewLocalIntensity => '現在地の推定';

  @override
  String get mapLayerRadar => 'レーダー合成エコー図';

  @override
  String get restroomCategoryReligious => '宗教・礼拝施設';

  @override
  String get meshtasticRole => 'ロール';

  @override
  String get mapLayerSatelliteCloudCloudy => '雲';

  @override
  String get skyTimeSunrise => '日の出';

  @override
  String get meshtasticJumpToLatest => '最新へ移動';

  @override
  String get meshtasticNoMessages => 'まだメッセージがありません';

  @override
  String get onboardingPermNotifyDesc => '地震、天気、災害の発生時に、警報をすぐお届けします。';

  @override
  String get radarTownOutline => '市町村境界';

  @override
  String get mapLayerStyleSection => '色調';

  @override
  String get disasterMapOverlayMenuTooltip => '防災マップのレイヤー';

  @override
  String get moreGooglePlay => 'Google Play';

  @override
  String get meshtasticOnline => '最近受信あり';

  @override
  String get typhoonLabelSw => '南西';

  @override
  String typhoonForecastLead(String hours) {
    return '予報 +$hours 時間';
  }

  @override
  String get changelogTypeStable => '正式';

  @override
  String get mapLayerSatelliteTransparentClear => '晴れ = 透明、地図が透ける';

  @override
  String get mapOverlaySectionReference => '参照レイヤー';

  @override
  String get mapLayerSatelliteB02 => 'ひまわり 可視緑(B02)';

  @override
  String get weatherRankingEmpty => '並べ替え可能な観測がありません';

  @override
  String get notifySectionOther => 'その他';

  @override
  String get weatherRankingCurrent => '現在';

  @override
  String get weatherRankingLatest => '最新';

  @override
  String get weatherRankingPickTime => 'データ時刻を選択';

  @override
  String get weatherRankingRainMissingAt => 'この時刻の雨量データはありません';

  @override
  String weatherRankingMeta(String time, int count) {
    return 'データ時刻：$time\n観測点 $count';
  }

  @override
  String get onboardingTermsAgree => 'サービス利用規約を読み、同意します';

  @override
  String get mapLayerSatelliteTransparentNoVegetation => '< 0.1 = 透明(植生なし)';

  @override
  String get notifyOptLocalIntensity4 => '所在地の震度4以上';

  @override
  String get eewArrived => '到達';

  @override
  String get meshtasticNoDevices => 'Meshtastic デバイスが見つかりません';

  @override
  String get mapLayerCategoryLife => '生活';

  @override
  String get reportFilterSortIntensity => '震度';

  @override
  String get meshtasticStateDisconnected => '切断済み';

  @override
  String get typhoonIntensityIntense => '強い台風';

  @override
  String get mapLayerOrderTitle => 'レイヤーの順番';

  @override
  String get mapLayerShow => 'レイヤーを表示';

  @override
  String get mapLayerHide => 'レイヤーを非表示';

  @override
  String get mapLayerShowAll => 'すべて表示';

  @override
  String get mapLayerHideAll => 'すべて非表示';

  @override
  String get dpmYes => 'はい';

  @override
  String get meshtasticNoHistory => '履歴がまだ足りません';

  @override
  String get reportDetailLocalIntensityUnavailable => '震度情報なし';

  @override
  String get mapLayerWindForecastGfs => 'GFS';

  @override
  String get reportFilterDepth => '深さ';

  @override
  String get onboardingScrollHint => '下にスクロールして続行してください';

  @override
  String get mapNavQpesums => '予報';

  @override
  String get notifyAdvisory => '気象警報・注意報';

  @override
  String get reportFilterReset => 'リセット';

  @override
  String get mapLayerSatelliteMndwi => 'ひまわり MNDWI';

  @override
  String get typhoonOverlaySectionStorm => '暴風域';

  @override
  String get moonPhaseFull => '満月';

  @override
  String meshtasticBinaryPayload(String size) {
    return 'バイナリデータ · $size';
  }

  @override
  String get moonPhaseWaningGibbous => '下弦の月(虧)';

  @override
  String get replayEewWaiting => 'この時点の速報はまだありません';

  @override
  String get replayEewRetrying => '速報データを読み込めませんでした。再試行中';

  @override
  String get replayEewUnavailable => '速報データを一時的に取得できません';

  @override
  String get replayEewNone => 'このリプレイでは速報を検出できませんでした';

  @override
  String get replayEewNoneDetail => 'イベントの開始・中間・終了をサンプリング済み';

  @override
  String get reportFilterIntensityInfoModernTitle => '新制（2020 年以降）';

  @override
  String typhoonDataTime(String time) {
    return '資料時刻\n$time';
  }

  @override
  String get restroomTypeAccessible => 'バリアフリートイレ';

  @override
  String get moreSectionAbout => '情報';

  @override
  String get meshtasticSelectDevice => '無線機を選択';

  @override
  String get onboardingIntroBody =>
      'DPIP はあなたと共にある防災パートナーです。緊急地震速報、地震報告、天気、各種災害情報を統合し、重要な瞬間にすぐお知らせします。\n\n• 地震:緊急地震速報、震度速報、地震報告\n• 天気:雷雨即時情報、気象警報・注意報\n• 津波・防災情報\n\n次に、サービス利用規約をご確認いただき、DPIP がリアルタイムであなたを守れるよう、いくつかの権限の許可をお願いします。';

  @override
  String get shelterCapacityLabel => '収容人数';

  @override
  String get reportShareTitle => '地震の共有画像';

  @override
  String get reportSharePreview => '地震画像のプレビュー';

  @override
  String get reportSharePreviewUpdating => '画像プレビューを更新中';

  @override
  String get reportShareFormat => '形式';

  @override
  String get reportShareStoryFormat => 'ストーリーズ';

  @override
  String get reportSharePostFormat => 'SNS投稿';

  @override
  String get reportShareLandscapeFormat => '横長の画像';

  @override
  String get reportShareMapMode => '地図';

  @override
  String get reportShareTheme => '外観';

  @override
  String get reportShareFollowApp => 'アプリに合わせる';

  @override
  String get reportShareNoMap => '地図なし';

  @override
  String get reportShareCluster => 'クラスタ';

  @override
  String get reportShareStations => '観測点';

  @override
  String get reportShareTowns => '市区町村';

  @override
  String get reportDetailImageSaveSettingsRequired =>
      '設定で写真へのアクセスを許可してから、もう一度保存してください。';

  @override
  String get reportDetailImageSaveRestricted => 'この端末では写真へのアクセスが制限されています。';

  @override
  String get reportDetailImageSaveUnavailable => 'この端末では写真に保存できません。';

  @override
  String get reportShareInstagram => 'Instagramストーリーズ';

  @override
  String get reportShareInstagramAccessibility => 'Instagramストーリーズにシェア';

  @override
  String get reportShareInstagramUnavailable =>
      'この端末では現在、Instagramストーリーズを利用できません。';

  @override
  String get reportShareInstagramOpened =>
      'Instagramを開きました。ストーリーズの編集画面で画像を確認してください。';

  @override
  String get reportShareInstagramLaunchFailed =>
      'Instagramストーリーズを開けませんでした。もう一度お試しください。';

  @override
  String get reportShareOtherMethods => 'その他の共有方法';

  @override
  String get reportShareExporting => '画像を書き出し中';

  @override
  String get reportShareSend => '共有';

  @override
  String get reportShareCopy => 'コピー';

  @override
  String get reportShareSave => '保存';

  @override
  String get reportShareCopied => '画像をコピーしました';

  @override
  String get reportShareCopyFailed => '画像をコピーできませんでした';

  @override
  String get reportShareUnsupportedLanguage =>
      '地震の共有画像は現在、繁体字中国語（台湾）のみに対応しています。';

  @override
  String get reportShareUnsupportedReport =>
      '確認済みのデータが不足しているため、この地震情報の共有画像を作成できません。';

  @override
  String get reportShareRendererUnavailable => 'このバージョンではネイティブ画像ライブラリを読み込めません。';

  @override
  String get reportShareRendererIncompatible => 'ネイティブレンダラーがこの形式に対応していません。';

  @override
  String get reportShareCoverageTitle => '地図の対応範囲外';

  @override
  String get reportShareCoverageMessage =>
      'この地震情報の地図範囲は現在の対応範囲外です。情報カードで地震情報を共有できます。';

  @override
  String get reportShareSwitchToInformationCard => '4:5 の情報カードに切り替える';

  @override
  String get reportShareTimeout => '画像の作成がタイムアウトしました。もう一度お試しください。';

  @override
  String get reportShareRenderFailed => '地震の共有画像を作成できませんでした。もう一度お試しください。';

  @override
  String get reportShareExportFailed => 'システムの共有画面を開けませんでした。もう一度お試しください。';

  @override
  String get reportDetailImage => '地震レポート画像';

  @override
  String get reportDetailIntensityMap => '等震度線図';

  @override
  String get reportDetailPgaMap => '最大地動加速度分布図';

  @override
  String get reportDetailPgvMap => '最大地動速度分布図';

  @override
  String get reportDetailIntensityMapUnavailable => '等震度線図はまだ提供されていません';

  @override
  String get reportDetailPgaMapUnavailable => '最大地動加速度分布図はまだ提供されていません';

  @override
  String get reportDetailPgvMapUnavailable => '最大地動速度分布図はまだ提供されていません';

  @override
  String get reportDetailImageLoadFailed => '画像を読み込めませんでした。もう一度お試しください。';

  @override
  String get reportDetailImageRetry => '再試行';

  @override
  String get meshtasticStateConfiguring => '設定中…';

  @override
  String get typhoonLabelGaleAvg => '強風域の平均半径';

  @override
  String get onboardingPermNotify => '通知';

  @override
  String get meshtasticClearMessages => 'メッセージを消去';

  @override
  String get meshtasticNotifyMessages => '新しいメッセージで通知';

  @override
  String get defaultMapLayerSettings => '地図の初期レイヤー';

  @override
  String get mapRecenterTaiwanTitle => '台湾を中央に表示';

  @override
  String get mapRecenterTaiwanSubtitle => '地図を開くたびに台湾全体を表示します';

  @override
  String get eewSourceSettings => '緊急地震速報の情報源';

  @override
  String get eewSourceSubtitle => '表示する緊急地震速報の発表機関を選択します。';

  @override
  String get eewSourceAll => 'すべての情報源';

  @override
  String get eewSourceAllDescription => 'すべての発表機関の緊急地震速報を表示します。';

  @override
  String get eewSourceCwaOnly => '中央気象署のみ';

  @override
  String get eewSourceCwaOnlyDescription => '台湾中央気象署（CWA）が発表した緊急地震速報のみを表示します。';

  @override
  String get moreSectionNotify => '通知';

  @override
  String get notifyUnavailable => 'プッシュ通知はまだ準備できていません。しばらくしてから再度お試しください。';

  @override
  String get mapLayerOrderReset => '既定の順序に戻す';

  @override
  String get weatherRankingMergeCounty => '県市';

  @override
  String get moreSectionApp => 'アプリを入手';

  @override
  String get moreSectionBeta => 'テスト版';

  @override
  String get moreAndroidBeta => 'Android テスト版';

  @override
  String get moreTestFlight => 'iOS テスト版（TestFlight）';

  @override
  String get moreSectionPartners => 'パートナー';

  @override
  String get morePartnersNote =>
      '提携順に表示しています。防災への貢献で DPIP を支えてくださった個人・企業の皆様に感謝します。';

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
      '震度は 0–7 のみ。5弱／5強／6弱／6強の区分はありません。';

  @override
  String get mapLayerSatelliteSst => 'ひまわり 海面水温';

  @override
  String get qpesumsOverlayMenuTooltip => '定量降水予報レイヤー設定';

  @override
  String get mapTimelineFuture => '未来';

  @override
  String get typhoonLegendCircleAvg => '平均円';

  @override
  String reportFilterDepthKm(String depth) {
    return '$depth km';
  }

  @override
  String get typhoonLabelSe => '南東';

  @override
  String get radarTownOutlineHint => 'より細かい区分';

  @override
  String eewCountdown(int seconds) {
    return 'あと $seconds 秒';
  }

  @override
  String get typhoonLabelGust => '最大瞬間風速';

  @override
  String get mapAppGoogleMaps => 'Google Maps';

  @override
  String get sponsorTerms => '利用規約';

  @override
  String get restroomTypeGenderNeutral => 'ジェンダーニュートラルトイレ';

  @override
  String get notifyThunderstorm => '雷雨情報';

  @override
  String get skyTimeGolden => 'ゴールデンアワー';

  @override
  String get moonAge => '月齢';

  @override
  String get meshtasticRadioSettings => 'LoRa';

  @override
  String get moreGithub => 'ExpTech GitHub';

  @override
  String get homeForecastUnavailable => '地域を選ぶと予報を表示します';

  @override
  String get mapLayers => 'レイヤー';

  @override
  String get mapImmersive => '没入型マップ';

  @override
  String get mapImmersiveExit => '全画面表示を終了';

  @override
  String get meshtasticHardware => 'ハードウェア';

  @override
  String get languageSettings => '言語設定';

  @override
  String get language => '言語';

  @override
  String homeForecastFeelsLike(String temp) {
    return '体感 $temp°';
  }

  @override
  String get typhoonOverlayWeatherHint => '通報時刻に合わせる';

  @override
  String get skyTimeDawn => '夜明け前';

  @override
  String get skyTimeAfternoon => '午後';

  @override
  String get meshtasticLastHeard => '最終受信';

  @override
  String get typhoonWarningTitle => '台風警報';

  @override
  String get moreSourceCode => 'ソースコード';

  @override
  String get mapLayerCategoryWeather => '気象観測';

  @override
  String get mapLayerSatelliteB09 => 'ひまわり 中層水蒸気(B09)';

  @override
  String get windForecastTownOutlineHint => 'より細かいメッシュ';

  @override
  String get mapLayerSatelliteCloudmask => 'ひまわり 雲マスク';

  @override
  String get mapAppCopyCoordinates => '座標をコピー';

  @override
  String get reportFilterIntensityInfoIntro =>
      '気象署は 2020 年 1 月 1 日（台北時間）から新制震度を採用しています。';

  @override
  String get mapNavEarthquake => '地震';

  @override
  String get restroomGradeAverage => '普通';

  @override
  String get mapLayerSatelliteBtdCo2 => 'ひまわり 巻雲/雲頂高度';

  @override
  String get onboardingPermBackgroundDesc =>
      '「常に許可」を選択すると、アプリを閉じていても所在地に合わせて警報を配信できます。';

  @override
  String get mapTimelineForecast => '予報';

  @override
  String get restroomTypeLabel => '種別';

  @override
  String get navEarthquake => '地震';

  @override
  String get typhoonOverlayStormL10Tooltip => '暴風域 + 平均円（黄）';

  @override
  String get moonPhaseWaxingGibbous => '上弦の月(盈)';

  @override
  String get reportDetailTitle => '地震レポート';

  @override
  String get moreTremReport => 'TREM 検知レポート';

  @override
  String weatherDataTime(String station, String time) {
    return '$station · データ時刻 $time';
  }

  @override
  String get meshtasticNoNodes => 'まだノードを検出していません';

  @override
  String get meshtasticViaMqtt => 'MQTT 経由(インターネット)';

  @override
  String get radarCountyOutline => '県市境界';

  @override
  String get commonClose => '閉じる';

  @override
  String get restroomGradeLabel => '等級';

  @override
  String get rainIntervalNow => '今日';

  @override
  String get changelogCurrentVersion => '現行';

  @override
  String get typhoonLabelPressure => '中心気圧';

  @override
  String get typhoonOverlayForecastCalloutsTooltip => '拡大時に予報点の詳細カードを表示';

  @override
  String get aedOpenRemark => '開館時間メモ';

  @override
  String get onboardingPermsBody =>
      '災害が発生した瞬間に DPIP がお知らせできるよう、以下の権限を許可してください。これらはシステム設定でいつでも変更できます。';

  @override
  String get typhoonOverlaySectionWeather => '天気下敷き';

  @override
  String get notifyOptWeatherLocal => '現在地のみ';

  @override
  String get mapNavRain => '雨量';

  @override
  String get moonDays => '日';

  @override
  String mapLegendUnit(String unit) {
    return '単位：$unit';
  }

  @override
  String get weatherModeClear => '晴れ';

  @override
  String get meshtasticRadio => '無線機';

  @override
  String get commonEmpty => '表示する項目がありません';

  @override
  String get mapLayerSatelliteB01 => 'ひまわり 可視青(B01)';

  @override
  String get meshtasticExternalPower => '外部電源';

  @override
  String get moonPhaseLastQuarter => '下弦';

  @override
  String get reportFilterOrderAsc => '昇順';

  @override
  String get reportFilterApply => '適用';

  @override
  String get reportDetailImageUnavailable => 'レポート画像はまだありません';

  @override
  String get reportDetailImageSave => '画像を保存';

  @override
  String get reportDetailImageSaved => '写真に保存しました';

  @override
  String get reportDetailImageSaveFailed => '画像を保存できませんでした';

  @override
  String get reportDetailImageSavePermissionDenied => '写真へのアクセスを許可すると保存できます';

  @override
  String get reportDetailReplay => 'リプレイ';

  @override
  String get mapLayerRestroom => 'トイレ';

  @override
  String get restroomCategoryWelfare => '社会福祉施設・集会所';

  @override
  String get restroomGradeExcellent => '最上級';

  @override
  String get meshtasticLastSent => '最終送信';

  @override
  String get meshtasticName => '名前';

  @override
  String get meshtasticScan => 'スキャン';

  @override
  String get mapLayerCategoryForecast => '数値予報';

  @override
  String get meshtasticChannelFailed => 'DPIP チャンネルの設定に失敗しました';

  @override
  String get themeSystem => 'システム';

  @override
  String get mapLayerSatelliteNdvi => 'ひまわり NDVI';

  @override
  String get typhoonLegendForecast => '予報経路';

  @override
  String typhoonValueHpa(String n) {
    return '$n hPa';
  }

  @override
  String get weatherPrecipitation => '降水量';

  @override
  String get moonNextFullMoon => '次の満月';

  @override
  String get dpmSheetEmpty => '地図上のマーカーをタップして詳細を表示';

  @override
  String get onboardingSkipLeave => 'このままスキップ';

  @override
  String get aedPlaceDesc => '設置場所';

  @override
  String get onboardingSkipTitle => '権限が許可されていません';

  @override
  String get restroomTypeFamily => '親子トイレ';

  @override
  String typhoonValueKm(String n) {
    return '$n km';
  }

  @override
  String get onboardingPermBattery => 'バッテリー最適化の除外';

  @override
  String get typhoonLabelNw => '北西';

  @override
  String get moonPhaseWaxingCrescent => '上弦';

  @override
  String get restroomCategoryLeisure => 'レジャー・娯楽施設';

  @override
  String get mapLayerTemperature => '気温';

  @override
  String get aedCategory => '分類';

  @override
  String get meshtasticChannels => 'チャンネル';

  @override
  String get monitorSpectrogramHint => '地震？スペクトログラムで確認';

  @override
  String get monitorWaiting => 'データ待機中…';

  @override
  String get typhoonOverlayForecastCallouts => '予報点の情報';

  @override
  String get reportDetailEpicenter => '震央座標';

  @override
  String get meshtasticVoltage => '電圧';

  @override
  String get mapLayerMeshtasticSubtitle => '無線機で受信した LoRa メッシュノード';

  @override
  String get mapLayerWind => '風向';

  @override
  String get reportDetailMagnitude => '地震規模';

  @override
  String get reportDetailAreaIntensity => '地域別震度';

  @override
  String get rainInterval12h => '12時間';

  @override
  String reportListMagnitude(String magnitude) {
    return 'M$magnitude';
  }

  @override
  String get notifyMonitor => '強震モニタ';

  @override
  String get onboardingStart => 'はじめる';

  @override
  String sponsorPerMonth(String price) {
    return '$price / 月';
  }

  @override
  String get mapLayerPressure => '気圧';

  @override
  String get mapLayerSatelliteB04 => 'ひまわり 近赤外(B04)';

  @override
  String get mapLayerSatelliteTransparentZero => '差ゼロ = 透明(信号なし)';

  @override
  String get shelterIndoorLabel => '屋内収容';

  @override
  String get notifyOptOff => 'オフ';

  @override
  String get reportFilterSortTime => '時間';

  @override
  String get mapLayerSatelliteCloudProbablyClear => 'おそらく晴れ';

  @override
  String get weatherModeThunderstorm => '雷雨';

  @override
  String get homeViewOnMap => '地図で見る';

  @override
  String get reportFilterIntensityInfoLegacyTitle => '旧制（2020 年より前）';

  @override
  String get typhoonLabelSpeed => 'これまでの移動速度';

  @override
  String mapAppOpenFailed(String app) {
    return '$app を開けませんでした';
  }

  @override
  String get mapLayerSatelliteRgbComposite => 'RGB 合成(JMA レシピ)';

  @override
  String get meshtasticReceived => '受信';

  @override
  String get weatherRankingExtremeLow => '今日の最低';

  @override
  String get mapLayerSatelliteB10 => 'ひまわり 下層水蒸気(B10)';

  @override
  String get mapLayerSatelliteCloudProbablyCloudy => 'おそらく雲';

  @override
  String get mapLayerSatelliteTransparentNoWater => '≤ 0 = 透明(水域なし)';

  @override
  String get shelterCategoryLabel => '対象災害';

  @override
  String get meshtasticStateConnecting => '接続中…';

  @override
  String get moonTitle => '月';

  @override
  String get weatherRankingGust => '突風';

  @override
  String get moreAppStore => 'App Store';

  @override
  String get moreServerStatus => 'サーバー状態';

  @override
  String get notifySectionWeather => '天気';

  @override
  String get meshtasticPreset => 'モデムプリセット';

  @override
  String get dataSectionSeismic => '地震';

  @override
  String get changelogBodyEmpty => 'このリリースの説明はありません。';

  @override
  String get changelogOpenOnGitHub => 'GitHub で見る';

  @override
  String get radarGlobalOutline => '国境線';

  @override
  String get notifyEew => '緊急地震速報';

  @override
  String get regionNationwide => '全国';

  @override
  String get regionCurrent => '現在地';

  @override
  String get meshtasticNotConnected => '無線機に接続されていません';

  @override
  String get weatherModeSnow => '雪';

  @override
  String get mapLayerMeshtastic => 'Meshtastic ノード';

  @override
  String get moreDeveloper => 'デバッグ情報';

  @override
  String get mapLayerSatelliteB14 => 'ひまわり 長波長赤外線(B14)';

  @override
  String get meshtasticChannelUse => 'チャンネル使用率';

  @override
  String get mapNavLightning => '稲妻';

  @override
  String get homeForecastEmpty => '予報データがありません';

  @override
  String get sponsorOneTime => '一回限りの支援';

  @override
  String get mapLayerSatelliteBtdSplit => 'ひまわり スプリットウィンドウ';

  @override
  String get onboardingPermBackground => 'バックグラウンドの位置情報';

  @override
  String get aedEmergencyPhone => '緊急連絡先';

  @override
  String get dpmOpenInMaps => '地図アプリで開く';

  @override
  String get meshtasticNotifyNodes => '新しいノードで通知';

  @override
  String get onboardingPermCriticalDesc =>
      '生命に関わる緊急地震速報を、消音モードやおやすみモードでも鳴らせるようにします。';

  @override
  String get mapLayerSatelliteTransparentWarm => '晴れ(暖域) = 透明、地図が透ける';

  @override
  String get meshtasticSent => '送信済み';

  @override
  String get homeForecastTitle => '24時間予報';

  @override
  String get typhoonLegendWarningAreas => '警報区域';

  @override
  String meshtasticExcludeMqttHidden(int count) {
    return '$count 件を非表示';
  }

  @override
  String get notifyOptLocalIntensity1 => '所在地の震度1以上';

  @override
  String get mapTimelinePast => '過去';

  @override
  String get restroomTypeFemale => '女性用トイレ';

  @override
  String get reportListToday => '今日';

  @override
  String get meshtasticTapNode => 'ノードをタップして詳細を表示';

  @override
  String get commonLoading => '読み込み中…';

  @override
  String get typhoonIntensityModerate => '並の台風';

  @override
  String get mapLayerSatelliteAsh => 'ひまわり 火山灰';

  @override
  String get rainInterval3h => '3時間';

  @override
  String get mapLayerCategorySatellite => '衛星';

  @override
  String get meshtasticChannelReady => 'DPIP チャンネルの準備ができました';

  @override
  String get mapLayerSatelliteNightmicrophysics => 'ひまわり 夜間微物理';

  @override
  String get typhoonIntensityTd => '熱帯低気圧';

  @override
  String get reportFilterDate => '日付';

  @override
  String get sponsorRestoreUnavailable => 'ストアに接続できません。しばらくしてからもう一度お試しください。';

  @override
  String homeForecastPop(String pop) {
    return '$pop%';
  }

  @override
  String get regionEmpty => '登録地域がありません';

  @override
  String get onboardingPermBatteryDesc =>
      'DPIP がバックグラウンドで動作し続けられるようにして、警報の遅延や取りこぼしを防ぎます。';

  @override
  String get mapNavDisaster => '防災';

  @override
  String get radarScanRangeSubtitle => '4基のレーダーが実際に観測する範囲を示します。';

  @override
  String get aedHoursSunday => '日曜の開館時間';

  @override
  String get reportDetailOriginTime => '発震時刻';

  @override
  String get trendNoData => 'トレンドデータがありません';

  @override
  String get onboardingPermLocation => '位置情報';

  @override
  String get moreDiscord => 'Discord コミュニティ';

  @override
  String get mapNavPressure => '気圧';

  @override
  String get mapLayerSatelliteB13 => 'ひまわり 赤外線(B13)';

  @override
  String typhoonTdNo(String no) {
    return 'TD $no';
  }

  @override
  String get changelogEmpty => 'リリースノートはまだありません';

  @override
  String get reportFilterDateStartNote => '開始日：当日 00:00（台北時間）';

  @override
  String get eewTitle => '緊急地震速報';

  @override
  String get mapLayerWindForecastEcmwf => 'ECMWF';

  @override
  String regionSelectCount(int count, int max) {
    return '$count/$max 件選択中';
  }

  @override
  String get mapLayerSatelliteBtdSo2 => 'ひまわり 二酸化硫黄/雲相';

  @override
  String get meshtasticStateError => 'エラー';

  @override
  String get weatherModeOvercast => '本曇り';

  @override
  String get reportDetailDepth => '震源の深さ';

  @override
  String get typhoonOverlayWarningTooltip => '台風警報対象の県を強調';

  @override
  String get reportFilterDatePick => '日付を選択';

  @override
  String get onboardingSkipStay => '戻って許可';

  @override
  String get commonFetchFailed => 'データを取得できませんでした。しばらくしてから再度お試しください。';

  @override
  String get shelterOutdoorLabel => '屋外収容';

  @override
  String get meshtasticStateConnected => '接続済み';

  @override
  String get mapNavRadar => 'レーダー';

  @override
  String get mapLayerSatelliteCloudClear => '晴れ';

  @override
  String eewSummary(String magnitude, String depth) {
    return 'M$magnitude・深さ $depth km';
  }

  @override
  String get locationBannerPermission => '位置情報の許可がオフです。所在地に合わせた警報を配信できません。';

  @override
  String get typhoonOverlayWeatherNoneTooltip => 'レーダー／赤外線なし';

  @override
  String get radarCountyOutlineHint => 'エコーの上に描画';

  @override
  String get windForecastCountyOutlineHint => '風場の上に描画';

  @override
  String get homeRainTrendTitle => '今後1時間の雨';

  @override
  String get moonPhaseFirstQuarter => '上弦の月';

  @override
  String get mapLayerCategoryTyphoon => '台風';

  @override
  String get meshtasticUtilization => 'エアタイム(24h)';

  @override
  String get restroomTypeMixed => '男女共用トイレ';

  @override
  String get restroomGradeGood => '優良';

  @override
  String get notifyTsunami => '津波情報';

  @override
  String get navData => 'データ';

  @override
  String get mapLayerSatelliteBtdWvirw => 'ひまわり オーバーシューティングトップ';

  @override
  String get meshtasticReadingAge => '計測時刻';

  @override
  String get mapAppCallFailed => 'この端末では通話できません';

  @override
  String get reportFilterAny => '指定なし';

  @override
  String get weatherRankingMergeTo => '統合';

  @override
  String get notifyIntensity => '震度速報';

  @override
  String get rainIntervalMenu => '累積期間';

  @override
  String get reportDetailLocalFelt => '局地的な有感地震';

  @override
  String get meshtasticDevice => 'デバイス';

  @override
  String get onboardingGrant => '許可';

  @override
  String get weatherModeRain => '雨';

  @override
  String get shelterVulnerableOkLabel => '要配慮者向け収容';

  @override
  String get stationSheetEmpty => '観測点をタップして値を表示';

  @override
  String get typhoonLegendProbability => '接近確率';

  @override
  String get reportFilterMagnitude => 'マグニチュード';

  @override
  String get skyTimeMorning => '午前';

  @override
  String get experimentalFeatures => '実験的機能';

  @override
  String experimentalUnlockTapsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'あと $count 回タップすると「実験的機能」に隠しオプションが表示されます',
    );
    return '$_temp0';
  }

  @override
  String get experimentalUnlockDone => '「実験的機能」に隠しオプションを表示しました';

  @override
  String get experimentalUnlockAlready => '「実験的機能」の隠しオプションはすでに表示されています';

  @override
  String get onboardingTermsBody =>
      'DPIP をご利用になる前に、以下の注意事項を必ずお読みください:\n\n• すべての情報は、台湾中央気象署(CWA)が発表する内容を優先してください。\n\n• ネットワーク、サーバー、アプリ、上流のデータソースの状態によっては、情報を受信できない場合があります。可能な限り回避に努めますが、決して発生しないことを保証するものではありません。\n\n• 強い揺れが、通知より先にあなたの所在地へ到達する場合があります。\n\n• 緊急地震速報は高速に計算された結果であり、大きな誤差を含む可能性があります。この点を理解したうえで、慎重にご利用ください。\n\n• 公的機関に認められていない行為には法的リスクが伴う可能性があります。関連する規定を必ずお守りください。\n\nまた、地域に応じた警報を提供するため、本サービスは、どの警報をあなたに送信するかを判断する目的にのみ、あなたのおおよその位置情報とプッシュ識別子を、フォアグラウンドおよびバックグラウンドで収集・アップロードします。\n\n下部の「同意して続行」をタップすることで、上記を読み、理解し、同意したものとみなされます。';

  @override
  String get reportFilterTitle => '絞り込み';

  @override
  String get onboardingPermCritical => '重大な通知';

  @override
  String get onboardingPermUrgentAndroid => 'おやすみモード中の重大通知';

  @override
  String get onboardingPermUrgentAndroidDesc =>
      '重大通知の各チャンネルを確認し、Android でおやすみモード中の通知を許可します。消音、音量、現在のモード設定は引き続き適用されます。';

  @override
  String get permissionGuideUrgentAndroid =>
      'チャンネル設定で、この通知がおやすみモードを中断できるかを選択してから、DPIP に戻ってください。';

  @override
  String get urgentNotificationBypassesDnd => 'おやすみモード中も許可';

  @override
  String get urgentNotificationFollowsDnd => 'おやすみモードに従う';

  @override
  String trendCumulativeTotal(String total) {
    return '累計 $total mm';
  }

  @override
  String get languageName => '日本語';

  @override
  String get reportListEmptyFiltered => '条件に一致する地震報告はありません';

  @override
  String get meshtasticExcludeMqtt => 'MQTT ノードを隠す';

  @override
  String get mapNavTyphoon => '台風';

  @override
  String get weatherModeSand => '砂じん';

  @override
  String get notifyReport => '地震報告';

  @override
  String get mapAppCoordinatesCopied => '座標をコピーしました';

  @override
  String get skyTimeNight => '夜';

  @override
  String get sponsorRecommended => 'おすすめ';

  @override
  String get mapLayerSatelliteB15 => 'ひまわり 長波長赤外線(B15)';

  @override
  String get weatherRankingWind => '風速';

  @override
  String get feedStale => 'データが最新でない可能性があります';

  @override
  String homeForecastWind(String direction, String level) {
    return '$direction · 風力$level';
  }

  @override
  String get navHome => 'ホーム';

  @override
  String get meshtasticRegionLabel => '地域';

  @override
  String get mapLayerSatelliteCloudtop => 'ひまわり 雲頂温度';

  @override
  String get moonTimelineCaption => '月相';

  @override
  String get openSourceLicenses => 'オープンソースライセンス';

  @override
  String get reportFilterSortDepth => '深さ';

  @override
  String mapTimelineDataTime(String time) {
    return 'データ時刻 $time';
  }

  @override
  String get mapTimelineSemanticsLabel => 'タイムライン';

  @override
  String mapTimelineSemanticsValue(String era, String time, String date) {
    return '$era $time、$date';
  }

  @override
  String get radarScanRange => '走査範囲を表示';

  @override
  String get meshtasticHopLimit => 'ホップ数上限';

  @override
  String get weatherRankingExtremeHigh => '今日の最高';

  @override
  String get sponsorPrivacy => 'プライバシーポリシー';

  @override
  String get reportDetailLocalIntensity => '現在地の震度';

  @override
  String get mapLayerSatelliteNaturalcolor => 'ひまわり ナチュラルカラー';

  @override
  String get meshtasticAirtime => 'エアタイム(TX)';

  @override
  String shelterCapacityValue(int n) {
    return '$n 人';
  }

  @override
  String lightningLegendCc(int minutes) {
    return '雲間 · $minutes 分以内';
  }

  @override
  String get meshtasticSendHint => '送信するメッセージ';

  @override
  String monitorDelay(String value) {
    return '遅延 $value ms';
  }

  @override
  String get dpmNo => 'いいえ';

  @override
  String get mapLayerSatelliteB08 => 'ひまわり 上層水蒸気(B08)';

  @override
  String get meshtasticReconnecting => '再接続中…';

  @override
  String get radarTownOutlineSubtitle => 'レーダーエコーの下でも市町村境界が見えるようにします。';

  @override
  String get typhoonOverlayWeatherSatelliteTooltip => '通報時刻に最も近い赤外線';

  @override
  String get radarScanRangeHint => '枠外の空白は未観測';

  @override
  String typhoonPickerTd(String no) {
    return '熱帯低気圧 TD $no';
  }

  @override
  String get mapLayerSatelliteWatervapor => 'ひまわり 水蒸気';

  @override
  String get regionAddButton => '地域を追加';

  @override
  String get regionSearchHint => '県市・町村を検索';

  @override
  String get regionSearchEmpty => '一致する地域がありません';

  @override
  String get regionSearchTownHint => '町村を検索';

  @override
  String get regionSearchTownEmpty => '該当する町村がありません';

  @override
  String get regionSearchTownsHeader => '町村';

  @override
  String get displaySettings => '表示';

  @override
  String get restroomGradePoor => '不合格';

  @override
  String get restroomCategoryTourist => '観光地・景勝地';

  @override
  String get locationBannerServiceOff => '位置情報サービスがオフです。所在地に合わせた警報を配信できません。';

  @override
  String get mapLayerStyleTooltip => '色調';

  @override
  String lightningLegendCg(int minutes) {
    return '対地 · $minutes 分以内';
  }

  @override
  String get skyTimeAuto => '自動';

  @override
  String get appLogs => 'アプリログ';

  @override
  String get feedConnecting => '接続中…';

  @override
  String get notifyBannerDisabled => '通知がオフです — 災害警報を受け取れません。';

  @override
  String get weatherHumidity => '湿度';

  @override
  String typhoonValueMs(String n) {
    return '毎秒 $n m';
  }

  @override
  String homeForecastHumidity(String value) {
    return '湿度 $value%';
  }

  @override
  String get meshtasticBusyBody =>
      '先に別の Meshtastic アプリで無線機を切断してください。1 台の無線機を 2 つのアプリで使うと互いのメッセージを奪い合い、一部が失われます。';

  @override
  String get meshtasticChannelNoSlot => '空きチャンネルがありません — 無線機で1つ空けてください';

  @override
  String get restroomCategoryTransport => '交通';

  @override
  String get meshtasticBattery => 'バッテリー';

  @override
  String get meshtasticDistance => '距離';

  @override
  String get meshtasticSnrTrend => '信号トレンド (SNR)';

  @override
  String get meshtasticBatteryTrend => 'バッテリー推移';

  @override
  String get typhoonOverlayMenuTooltip => '台風オーバーレイ設定';

  @override
  String get mapLayerSatelliteBtdOzone => 'ひまわり 対流圏界面';

  @override
  String meshtasticRegionMismatch(String region) {
    return '無線機の地域は $region です — DPIP は TW が必要です';
  }

  @override
  String get notifySectionEarthquake => '地震';

  @override
  String get mapLayerDisasterMap => '防災マップ';

  @override
  String get weatherModeFog => '霧';

  @override
  String typhoonPickerNamed(String no, String name) {
    return '$name TY $no';
  }

  @override
  String get mapLayerStyleGrayTooltip => '気象庁の赤外画像の慣例：温度が低いほど白';

  @override
  String get moreAnnouncements => 'お知らせ';

  @override
  String get moreTagline => '防災情報統合プラットフォーム';

  @override
  String get moreVersionStable => '正式版';

  @override
  String get moreVersionNotes => '今回の更新';

  @override
  String get moreVersionNotesHighlightsSubtitle => 'このバージョンでの変更点';

  @override
  String releaseHighlightsTitle(Object train) {
    return '$train まとめ';
  }

  @override
  String get releaseHighlightsTabNormal => '変更点';

  @override
  String get releaseHighlightsTabAdvanced => '技術詳細';

  @override
  String get releaseHighlightsEmpty => 'まだコンテンツがありません。';

  @override
  String get releaseHighlightsPrev => '前へ';

  @override
  String get releaseHighlightsNext => '次へ';

  @override
  String get releaseHighlightsDone => '完了';

  @override
  String get releaseHighlightsSeeNotes => '完全なリリースノート';

  @override
  String get moreVersionNotesEmpty => 'このビルドの更新履歴が見つかりません';

  @override
  String get reportNotFound => 'この地震報告は見つかりませんでした';

  @override
  String get moreVersionSnapshot => 'テスト版';

  @override
  String get mapLayerSatelliteTransparentNoData => 'データなし(陸上) = 透明';

  @override
  String get restroomCategoryGovernment => '行政サービス施設';

  @override
  String get typhoonLegendCurrent => '現在中心';

  @override
  String get aedAddress => '住所';

  @override
  String get mapLayerAed => 'AED';

  @override
  String get changelogTypePrerelease => 'ベータ';

  @override
  String get reportFilterIntensityInfoModernBody =>
      '震度は 0–4、5弱、5強、6弱、6強、7。フィルタは新制に準拠し、それ以前の地震はリストで旧制表記になります。';

  @override
  String get typhoonOverlayWeatherNone => 'なし';

  @override
  String get mapLayerStyleGray => 'グレースケール（JMA）';

  @override
  String get weatherModeAuto => '自動';

  @override
  String autoResolved(String auto, String mode) {
    return '$auto（$mode）';
  }

  @override
  String get typhoonLabelProbCircle => '70%確率円';

  @override
  String get notifyOptAll => 'すべて受信';

  @override
  String get displayTheme => 'テーマ';

  @override
  String get mapLayerSatelliteB07 => 'ひまわり 短波長赤外(B07)';

  @override
  String get typhoonLabelDirection => 'これまでの進行方向';

  @override
  String get regionManageTitle => '登録地域';

  @override
  String get regionSaveNote =>
      '通知は GPS または手動で設定した現在地に基づいて送信されます。登録地域は情報の閲覧用で、通知の送信には影響しません。地域の通知を見逃さないよう、手動の現在地は実際の位置に合わせてください。';

  @override
  String get typhoonLegendCone => '予報円';

  @override
  String get moreCwaEew => '中央気象署 緊急地震速報';

  @override
  String get onboardingPermsTitle => '権限の許可';

  @override
  String get mapLayerStyleJma => '雲頂強調（JMA）';

  @override
  String get rainInterval10m => '10分';

  @override
  String get meshtasticConnectAnyway => '接続する';

  @override
  String reportListDayCount(int count) {
    return '$count';
  }

  @override
  String get mapLayerSatelliteB06 => 'ひまわり 近赤外(B06)';

  @override
  String get mapLayerSatelliteTransparentReflectance => '低反射率・夜間 = 透明、地図が透ける';

  @override
  String chartHourLabel(int hour) {
    return '$hour時';
  }

  @override
  String get mapLayerShelter => '避難所';

  @override
  String get typhoonOverlayProbabilityTooltip => '接近確率を表示（予報円を隠す）';

  @override
  String get mapLayerSatelliteNdwi => 'ひまわり NDWI';

  @override
  String get disasterMapOverlayShelterTooltip => '避難所を表示';

  @override
  String get mapNavHumidity => '湿度';

  @override
  String get reportDetailSortByIntensity => '震度順に並べ替え';

  @override
  String get homeRainTrendNoData => 'データなし';

  @override
  String get mapLayerCategoryRadar => 'レーダー';

  @override
  String get meshtasticShortName => '短縮名';

  @override
  String get mapLayerSatelliteAirmass => 'ひまわり エアマス';

  @override
  String get dataSectionWeather => '気象';

  @override
  String get aedHoursWeekday => '平日の開館時間';

  @override
  String get homeActiveEventsTitle => '発生中の事象';

  @override
  String get faq => 'よくある質問';

  @override
  String eewSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get reportFilterSort => '並び替え';

  @override
  String get meshtasticRegionConfirm =>
      'この無線機を TW 地域に切り替えますか?再起動して一時的に切断され、他のチャンネルも移動します。';

  @override
  String get dataEarthquakeSubtitle => '地震報告';

  @override
  String get typhoonNoActive => '発生中の台風なし';

  @override
  String get mapLayerSatelliteB11 => 'ひまわり 二酸化硫黄/雲相(B11)';

  @override
  String get navEvents => 'イベント';

  @override
  String get onboardingTermsTitle => 'サービス利用規約';

  @override
  String get mapOsmOverlay => '詳細地図';

  @override
  String get mapOsmOverlayHint => '道路、建物、地名をより詳しく表示';

  @override
  String get mapOsmDetails => '詳細地図のレイヤー';

  @override
  String get moreDataSources => 'データ提供元';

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
    return '$enabled / $total レイヤーを有効化';
  }

  @override
  String get mapOsmSurface => '地表';

  @override
  String get mapOsmParks => '公園';

  @override
  String get mapOsmLandUse => '土地利用';

  @override
  String get mapOsmAirportAreas => '空港エリア';

  @override
  String get mapOsmWater => '水域';

  @override
  String get mapOsmRivers => '河川';

  @override
  String get mapOsmBoundaries => '境界';

  @override
  String get mapOsmBuildings => '建物';

  @override
  String get mapOsmRoads => '道路';

  @override
  String get mapOsmRoadNames => '道路名';

  @override
  String get mapOsmWaterNames => '水域名';

  @override
  String get mapOsmPeaks => '山頂';

  @override
  String get mapOsmAirportNames => '空港名';

  @override
  String get mapOsmPlaceNames => '地名';

  @override
  String get mapOsmPoi => '注目施設';

  @override
  String get mapOsmHouseNumbers => '住居表示';

  @override
  String get mapOsmRestoreAll => 'すべて復元';

  @override
  String get mapOsmSectionNatural => '自然地物';

  @override
  String get mapOsmSectionRoadsAndBuildings => '道路と建物';

  @override
  String get mapOsmSectionLabelsAndPlaces => 'ラベルと場所';

  @override
  String get mapTownLabels => '郷鎮名';

  @override
  String get mapSettingsPanel => '地図設定パネル';

  @override
  String get notifySetFailed => '設定を保存できませんでした。もう一度お試しください。';

  @override
  String get meshtasticDisconnect => '切断';

  @override
  String get meshtasticUndecoded => '復号されていません';

  @override
  String get notifyAnnouncement => 'お知らせ';

  @override
  String get onboardingIntroTitle => 'DPIP へようこそ';

  @override
  String get regionCurrentUnavailable => '現在地はサービス対象地域外です';

  @override
  String get languageSystem => 'システムの既定';

  @override
  String get skyTimeSunset => '日の入り';

  @override
  String get mapLayerSatelliteDust => 'ひまわり 黄砂';

  @override
  String get mapAppAppleMaps => 'Apple Maps';

  @override
  String get regionEdit => '変更';

  @override
  String get weatherDynamicState => '天気アニメーション';

  @override
  String get moonNow => '現在';

  @override
  String get moonSectionAppearance => '見え方';

  @override
  String get moonSectionRiseSet => '月の出・月の入り';

  @override
  String get moonSectionUpcoming => '次の月相';

  @override
  String get moonSectionCalendar => '月齢カレンダー';

  @override
  String get moonDistance => '距離';

  @override
  String get moonKilometres => 'km';

  @override
  String get moonApparentSize => '視直径';

  @override
  String get moonRise => '月の出';

  @override
  String get moonSet => '月の入り';

  @override
  String get moonNextNewMoon => '次の新月';

  @override
  String get moonAlwaysUp => '終日地平線上';

  @override
  String get moonNoEvent => 'この日はなし';

  @override
  String get sunTitle => '太陽';

  @override
  String get sunSectionDaylight => '日照';

  @override
  String get sunSectionTwilight => '薄明';

  @override
  String get sunSectionLight => '光';

  @override
  String get sunSectionSundial => '日時計';

  @override
  String get sunSectionTerms => '二十四節気';

  @override
  String get sunRise => '日の出';

  @override
  String get sunSet => '日の入り';

  @override
  String get sunNoon => '南中';

  @override
  String get sunDayLength => '昼の長さ';

  @override
  String get sunTwilightCivil => '市民';

  @override
  String get sunTwilightNautical => '航海';

  @override
  String get sunTwilightAstronomical => '天文';

  @override
  String get sunGoldenHourMorning => '朝のゴールデンアワー';

  @override
  String get sunGoldenHourEvening => '夕のゴールデンアワー';

  @override
  String get sunBlueHour => 'ブルーアワー';

  @override
  String get sunEquationOfTime => '均時差';

  @override
  String get sunMinutes => '分';

  @override
  String get solarTermNext => '次の節気';

  @override
  String get planetsTitle => '惑星';

  @override
  String get planetsSectionTonight => '現在';

  @override
  String get planetUp => '地平線上';

  @override
  String get planetDown => '地平線下';

  @override
  String get planetInGlare => '太陽に近い';

  @override
  String get planetMagnitude => '等級';

  @override
  String get planetElongation => '離角';

  @override
  String get planetSky => '時間帯';

  @override
  String get planetEvening => '宵の明星';

  @override
  String get planetMorning => '明けの明星';

  @override
  String get planetDistance => '距離';

  @override
  String get planetAu => 'au';

  @override
  String get planetAltitude => '高度';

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
  String get solarTermGrainFull => '小満';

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
  String get solarTermEndOfHeat => '処暑';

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
  String get solarTermAwakeningOfInsects => '啓蟄';

  @override
  String get tonightTitle => '今夜';

  @override
  String get tonightSectionDark => '観測ウィンドウ';

  @override
  String get tonightAstronomicalNight => '天文薄明終了';

  @override
  String get tonightNeverDark => '完全に暗くならない';

  @override
  String get tonightDarkWindow => '暗夜の時間帯';

  @override
  String get tonightMoonAllNight => '月が一晩中出ている';

  @override
  String get tonightDarkTotal => '暗夜合計';

  @override
  String get tonightMoonlight => '月明かり';

  @override
  String get tonightSectionShowers => '流星群';

  @override
  String get tonightRadiantDown => '放射点が昇らない';

  @override
  String get tonightPerHour => '個/時';

  @override
  String get tonightSectionSatellites => '衛星の通過';

  @override
  String get tonightSectionTargets => '今見られる天体';

  @override
  String get showerQuadrantids => 'しぶんぎ座';

  @override
  String get showerLyrids => 'こと座';

  @override
  String get showerEtaAquariids => 'みずがめ座η';

  @override
  String get showerDeltaAquariids => 'みずがめ座δ';

  @override
  String get showerPerseids => 'ペルセウス座';

  @override
  String get showerOrionids => 'オリオン座';

  @override
  String get showerSouthernTaurids => 'おうし座南';

  @override
  String get showerLeonids => 'しし座';

  @override
  String get showerGeminids => 'ふたご座';

  @override
  String get showerUrsids => 'こぐま座';

  @override
  String get deepSkyOpenCluster => '散開星団';

  @override
  String get deepSkyGlobularCluster => '球状星団';

  @override
  String get deepSkySpiralGalaxy => '渦巻銀河';

  @override
  String get deepSkyEllipticalGalaxy => '楕円銀河';

  @override
  String get deepSkyIrregularGalaxy => '不規則銀河';

  @override
  String get deepSkyPlanetaryNebula => '惑星状星雲';

  @override
  String get deepSkySupernovaRemnant => '超新星残骸';

  @override
  String get deepSkyEmissionNebula => '散光星雲';

  @override
  String get deepSkyReflectionNebula => '反射星雲';

  @override
  String get deepSkyAsterism => 'アステリズム';

  @override
  String get almanacTitle => '暦';

  @override
  String get almanacSectionToday => '今日';

  @override
  String get almanacGregorian => '西暦';

  @override
  String get almanacLunar => '旧暦';

  @override
  String get almanacYear => '歳次';

  @override
  String get almanacMonthLength => '月の大小';

  @override
  String get almanacLongMonth => '30日';

  @override
  String get almanacShortMonth => '29日';

  @override
  String get almanacLeapPrefix => '閏';

  @override
  String get almanacSectionLunarEclipses => '月食';

  @override
  String get almanacSectionSolarEclipses => '日食';

  @override
  String get almanacNoSolarEclipse => '範囲内になし';

  @override
  String get eclipseTotal => '皆既';

  @override
  String get eclipsePartial => '部分';

  @override
  String get eclipseAnnular => '金環';

  @override
  String get eclipsePenumbral => '半影';

  @override
  String get zodiacRat => '子';

  @override
  String get zodiacOx => '丑';

  @override
  String get zodiacTiger => '寅';

  @override
  String get zodiacRabbit => '卯';

  @override
  String get zodiacDragon => '辰';

  @override
  String get zodiacSnake => '巳';

  @override
  String get zodiacHorse => '午';

  @override
  String get zodiacGoat => '未';

  @override
  String get zodiacMonkey => '申';

  @override
  String get zodiacRooster => '酉';

  @override
  String get zodiacDog => '戌';

  @override
  String get zodiacPig => '亥';

  @override
  String get tideTitle => '潮汐';

  @override
  String get tideDisclaimer => '天文起潮力のみで、港湾の潮汐表ではありません。潮位は気象庁の公表値をご覧ください。';

  @override
  String get tideSectionNow => '現在';

  @override
  String get tidePhase => '周期';

  @override
  String get tideSpring => '大潮';

  @override
  String get tideNeap => '小潮';

  @override
  String get tideMiddling => '中潮';

  @override
  String get tideLunarDistanceFactor => '月の引力';

  @override
  String get tideEquilibrium => '平衡潮位';

  @override
  String get tideMetres => 'm';

  @override
  String get tidePerigeanSpring => '次の近地点大潮';

  @override
  String get tideSectionTurningPoints => '転換点';

  @override
  String get tideHigh => '高';

  @override
  String get tideLow => '低';

  @override
  String get skyChartTitle => '星図';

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
    return '軌道要素 $days 日前';
  }

  @override
  String almanacLunarDate(String leap, int month, int day) {
    return '$leap$month 月 $day 日';
  }

  @override
  String get tonightNoShowers => '流星群なし';

  @override
  String get tonightNoPasses => '48 時間以内に可視通過なし';

  @override
  String get tonightSatellitesUnavailable => '軌道データを読み込めません';

  @override
  String get tonightNoTargets => '十分な高度の天体なし';

  @override
  String get skyChartUnavailable => '星表を読み込めません';

  @override
  String get permissionSettingsTitle => '設定から許可してください';

  @override
  String get permissionSettingsHint => 'アプリに戻ると自動で再確認します。';

  @override
  String get permissionOpenSettings => '設定を開く';

  @override
  String permissionSettingsMessage(String what) {
    return '「$what」は拒否されており、システムは再度確認しません。設定から許可してください。';
  }

  @override
  String get permissionGuideNotification => 'システム設定から通知を許可してください。';

  @override
  String get permissionGuideForegroundLocation => 'システム設定から正確な位置情報を許可してください。';

  @override
  String permissionGuideBackgroundLocation(Object option) {
    return '「$option」で「常に許可」を選択してください。';
  }

  @override
  String get permissionGuideBackgroundExecution =>
      'システム設定でバックグラウンド実行を許可し、通知が停止されないようにしてください。';

  @override
  String get permissionGuideUnusedPause =>
      'アプリが「未使用」と表示される場合は、システム設定で「許可」を選択してください。';

  @override
  String get permissionGuideUnusedFreeSpace =>
      'ストレージ不足で一時停止された場合は、キャッシュを削除して再度開いてください。';

  @override
  String get permissionGuideUnusedRevoke =>
      'アプリの権限が取り消された場合は、システム設定で再度許可してください。';

  @override
  String get permissionGuideUnusedPlayProtect =>
      'Play プロテクトが一時停止した場合は、Google Play でアプリの状態を確認してください。';

  @override
  String permissionGuideVendorPower(Object vendor) {
    return '「$vendor」の省電力設定で、このアプリを「制限なし」に設定してください。';
  }

  @override
  String get permissionLiveActivities => 'ライブアクティビティ';

  @override
  String get permissionLiveActivitiesDesc =>
      '緊急地震速報の発表中、ロック画面とダイナミックアイランドに最新の情報を表示し続けます。オフでも通知は通常どおり届きます。';

  @override
  String get permissionGuideLiveActivities =>
      'iOS ではこのスイッチを直接開けません。「設定」の DPIP のページが開くので、そこで「ライブアクティビティ」をオンにしてください。';

  @override
  String get permissionTurnOff => 'オフにする';

  @override
  String get permissionLiveUpdate => 'Live Update';

  @override
  String get permissionLiveUpdateDesc =>
      '緊急地震速報の発表中、ステータスバーと通知シェードにカウントダウンと最新の情報を表示し続けます。オフでも通知は通常どおり届きます。';

  @override
  String get permissionGuideLiveActivitiesOff =>
      'iOS ではこのスイッチを直接開けません。「設定」の DPIP のページが開くので、そこで「ライブアクティビティ」をオフにしてください。';

  @override
  String get permissionGuideLiveUpdate =>
      '次に開くシステム設定のページで、DPIP の Live Update を許可してください。';

  @override
  String get permissionGuideLiveUpdateOff =>
      '次に開くシステム設定のページで、DPIP の Live Update をオフにしてください。';

  @override
  String get permissionSwitchOnTitle => '設定からオンにしてください';

  @override
  String get permissionSwitchOffTitle => '設定からオフにしてください';

  @override
  String permissionSwitchOnMessage(String what) {
    return '「$what」はシステム設定でのみオンにできます。';
  }

  @override
  String permissionSwitchOffMessage(String what) {
    return '「$what」はシステム設定でのみオフにできます。オフでも通知は通常どおり届きます。';
  }

  @override
  String get notifyLivePresentationOn => 'オン ― タップして設定でオフにする';

  @override
  String get notifyLivePresentationOff => 'オフ ― タップして設定でオンにする';

  @override
  String get permissionStillRequired => 'まだ必要です。設定から有効にしてください。';

  @override
  String get permissionVerifyManually => 'システム設定でこの権限が有効かどうか手動で確認してください。';

  @override
  String get permissionBackgroundLocationOption => '「常に許可」';

  @override
  String get displayTextSize => '文字サイズ';

  @override
  String get displayTextSizeDesc => 'アプリの画面にのみ適用され、地図のラベルの大きさは変わりません。';

  @override
  String get displayTextWeight => '文字の太さ';

  @override
  String get displayTextWeightDesc => '文字を太くすると読みやすくなることがあります。';

  @override
  String get displayContrast => 'コントラスト';

  @override
  String get displayContrastDesc => 'コントラストを上げると、文字と背景の区別がはっきりします。';

  @override
  String get displayColorVision => '色覚調整';

  @override
  String get displayColorVisionDesc => '地図の色を含め、アプリ全体の配色を調整します。';

  @override
  String get displayColorVisionNone => 'なし';

  @override
  String get displayColorVisionProtan => '1型（赤）';

  @override
  String get displayColorVisionDeutan => '2型（緑）';

  @override
  String get displayColorVisionTritan => '3型（青黄）';

  @override
  String get displayPreviewSample => '地震情報のサンプル';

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
  String get displayWeightMedium => 'やや太い';

  @override
  String get displayWeightBold => '太い';

  @override
  String get displayContrastStandard => '標準';

  @override
  String get displayContrastMedium => '中';

  @override
  String get displayContrastHigh => '高';

  @override
  String get meshtasticDirect => '直接';

  @override
  String meshtasticHopsAway(int n) {
    return '$nホップ';
  }

  @override
  String get meshtasticStatRelayShare => '他ノードの中継';

  @override
  String get meshtasticStatRelayShareHint => '送信量に占める割合';

  @override
  String get meshtasticStatRelayValue => '中継の完了率';

  @override
  String get meshtasticStatRelaySolePath => '唯一の経路になりがち — メッシュがこのノードに依存';

  @override
  String get meshtasticStatRelayRedundant => '他ノードも同じ経路を担う';

  @override
  String get meshtasticStatRedundancy => '重複受信';

  @override
  String get meshtasticStatThinEdge => '予備経路が少ない — 中継1つの停止で孤立の恐れ';

  @override
  String get meshtasticStatWellCovered => '複数の経路が届いている';

  @override
  String get meshtasticStatErrorRate => '受信エラー率';

  @override
  String get meshtasticStatErrorRateHint => '送信時間が横ばいで上昇＝混信';

  @override
  String get meshtasticTraceRoute => 'ルート追跡';

  @override
  String get meshtasticTracing => '追跡中…';

  @override
  String get meshtasticTraceUnreadable => '応答を解読できません';

  @override
  String get meshtasticTraceOffline => '無線機に未接続';

  @override
  String get meshtasticTraceCooldown => '無線機は30秒に1回まで';

  @override
  String get meshtasticTraceNoReply => '応答なし — 圏外または別のキー';

  @override
  String get meshtasticTraceDirect => '直接到達 — 中継なし';

  @override
  String meshtasticTraceHops(int n) {
    return '$n ホップ';
  }

  @override
  String get moreDumpDiagnostics => 'デバッグ情報とログを送信';

  @override
  String get moreDumpDiagnosticsHint => 'アップロードしてリンクをコピーします';

  @override
  String get dumpIncludeSensitive => '正確な位置情報を含める';

  @override
  String get dumpIncludeSensitiveHint =>
      'ログとバックグラウンド位置情報の座標を含めます。未選択の場合は null に置き換えます';

  @override
  String get dumpUpload => 'アップロード';

  @override
  String get dumpUploaded => 'アップロードしました';

  @override
  String get dumpLinkCopied => 'リンクをクリップボードにコピーしました';

  @override
  String get dumpCopyAgain => 'もう一度コピー';

  @override
  String get dumpUploadFailed => 'アップロードに失敗しました';

  @override
  String get rainScaleSection => '色階の間隔';

  @override
  String get rainScaleFine => '細かい';

  @override
  String get rainScaleCoarse => '粗い';

  @override
  String get notifyTestTitle => '通知テスト';

  @override
  String get notifyTestIntro =>
      '行をタップすると、そのアラートが実際に送信されます。重大な警報は最大音量で鳴り、消音スイッチとおやすみモードを貫通します。';

  @override
  String get notifyTestCriticalDenied =>
      'この端末では「緊急アラート」が許可されていないため、重大な警報も消音時には音が鳴りません。';

  @override
  String get notifyTestPermissionOff => '通知がオフのため、テストしても何も表示されません。';

  @override
  String get notifyTestBehaviourOverrides => '消音・おやすみモードを貫通';

  @override
  String get notifyTestBehaviourAlerts => '音とバナー（消音中は鳴りません）';

  @override
  String get notifyTestBehaviourSounds => '音のみ、バナーなし（消音中は鳴りません）';

  @override
  String get notifyTestBehaviourSilent => '無音 — 通知センターのみ';

  @override
  String get notifyTestFailed => 'テスト通知を送信できませんでした。';

  @override
  String get notifyTestLiveActivityIos => 'ライブアクティビティ';

  @override
  String get notifyTestLiveActivityAndroid => 'Live Update';

  @override
  String get notifyTestLiveActivityHint =>
      'タップすると約30秒のテスト地震を再生します。カードが表示されてから、ロック画面またはダイナミックアイランドで確認してください。震央には「（測試）」と表示されます。';

  @override
  String get notifyTestLiveActivityBackground =>
      'アプリがバックグラウンドにある間は新しいライブアクティビティを開始できません。カードがすべて表示されるまでアプリ内でお待ちください。';

  @override
  String get notifyTestLiveUpdateHint =>
      'タップすると約30秒のテスト地震を再生します。ステータスバーか通知シェードで確認してください。震央には「（測試）」と表示されます。';

  @override
  String get notifyTestScenarioCwaReports => '気象署 地震速報';

  @override
  String get notifyTestScenarioCwaUpgrade => '気象署 緊急地震速報への切り替え';

  @override
  String get notifyTestScenarioTremPrecision => 'TREM 精度の向上';

  @override
  String get notifyTestScenarioTremLocalOverride => 'TREM 現在地をリアルタイムデータで推定';

  @override
  String get notifyTestScenarioTremNoSource => 'TREM 震源要素の推定なし';

  @override
  String get notifyTestScenarioTremFinal => 'TREM 強い地震から最終報まで';

  @override
  String get notifyTestScenarioTremCancel => 'TREM 取消報';

  @override
  String get notifyTestScenarioTremTwoQuakes => 'TREM 同時に2つの地震';

  @override
  String get moreBugReports => '報告済みのバグ';

  @override
  String get bugTrackerEmpty => '報告されたバグはまだありません';

  @override
  String get bugTrackerReplies => '返信';

  @override
  String get bugTrackerGoToDiscord => '見つからない問題はDiscordで報告してください！';

  @override
  String get bugTrackerNoMatch => '選択したタグに一致する報告はありません';

  @override
  String get bugTrackerDeveloper => '開発者';

  @override
  String get bugTrackerCannotDisplay => 'この内容は表示できません — Discord でご確認ください';

  @override
  String get bugTrackerJoinDiscussion => 'Discord で議論に参加する';

  @override
  String get bugTrackerSortLast => '最新の返信';

  @override
  String get bugTrackerSortMostDiscussed => '返信が多い順';

  @override
  String get bugTrackerStaff => 'スタッフ';

  @override
  String eewSpokenLocalIntensity(String intensity) {
    return '現在地の予想震度、$intensity。';
  }

  @override
  String eewSpokenMaxIntensity(String intensity) {
    return '予想最大震度、$intensity。';
  }

  @override
  String get eewSpokenAnnouncementTitle => '予想震度を読み上げる';

  @override
  String get eewSpokenAnnouncementDescription =>
      '強震モニタを開いているとき、警報音の前に予想震度を音声で読み上げます。';

  @override
  String get mapOverlaySectionData => 'データレイヤー';

  @override
  String get radarLightningOverlay => '雷を表示';

  @override
  String get radarLightningOverlayHint => '表示中のエコーと同時刻の落雷';

  @override
  String get radarLightningOverlaySubtitle => '表示中のレーダーエコーと同じ時刻の落雷を重ねて表示します。';

  @override
  String get radarWindOverlay => '風向を表示';

  @override
  String get radarWindOverlayHint => '表示中のエコーと同時刻の観測風向';

  @override
  String get radarWindOverlaySubtitle => '表示中のレーダーエコーと同じ時刻の観測所の風向・風速を重ねて表示します。';

  @override
  String get moreSectionAccessibility => 'アクセシビリティ';

  @override
  String get eewSpokenAnnouncementOn => 'オン';

  @override
  String get eewSpokenAnnouncementOnDescription =>
      '予想震度を音声で読み上げてから警報音を鳴らします。その分、警報音は読み上げの長さだけ遅れます。';

  @override
  String get eewSpokenAnnouncementOff => 'オフ';

  @override
  String get mapLayerTsunami => '津波警報';

  @override
  String get tsunamiCurrent => '現在';

  @override
  String get tsunamiHistory => '履歴';

  @override
  String get tsunamiLegendEpicenter => '震央';

  @override
  String get tsunamiEarthquake => '地震情報';

  @override
  String get tsunamiPredictions => '予想される津波の到達時刻と高さ';

  @override
  String get tsunamiObservations => '各地で観測された津波';

  @override
  String get tsunamiBandOver3m => '3 m 超';

  @override
  String get tsunamiBand1To3m => '1〜3 m';

  @override
  String get tsunamiBand30cmTo1m => '0.3〜1 m';

  @override
  String get tsunamiBandUnder30cm => '0.3 m 未満';

  @override
  String get tsunamiEmpty => '現在、津波に関する情報はありません';

  @override
  String get tsunamiEvent => '津波';

  @override
  String get tsunamiHistoryEmpty => '過去の津波情報はありません';

  @override
  String get tsunamiNoCurrent => '過去 7 日間に津波警報の事象はありません';

  @override
  String tsunamiReportNumber(int n) {
    return '第 $n 報';
  }

  @override
  String tsunamiWaveHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String get mapLayerLocationTrack => '移動履歴';

  @override
  String get mapLayerLocationTrackSubtitle => 'この端末の移動記録（端末内にのみ保存）';

  @override
  String get locationTrackRangeToday => '今日';

  @override
  String get locationTrackRangeDay => '1日';

  @override
  String get locationTrackRangeWeek => '7日間';

  @override
  String get locationTrackRangeMonth => '30日間';

  @override
  String get locationTrackRangeAll => 'すべて';

  @override
  String locationTrackRangePoints(String count) {
    return '$count 地点';
  }

  @override
  String get locationTrackRangeEmpty => 'この期間の記録はありません';

  @override
  String get locationTrackLocalOnly =>
      'この端末にのみ保存され、アップロードされることはありません。アプリを削除するか、アプリのデータを消去すると失われます。';

  @override
  String get locationTrackEmpty => 'まだ記録がありません';

  @override
  String get locationTrackEmptyBody =>
      'バックグラウンドでの位置情報を許可すると、この端末の移動が自動的に記録されます。';

  @override
  String get locationTrackStorage => 'ストレージ';

  @override
  String locationTrackStored(String count, String size) {
    return '保存済み $count 地点 · $size';
  }

  @override
  String locationTrackOldest(String date) {
    return '最も古い地点：$date';
  }

  @override
  String locationTrackLatest(String time) {
    return '最新の地点：$time';
  }

  @override
  String get locationTrackCapacity =>
      '上限は 50 MB で、およそ 300 万地点以上を保存できます。1 日 100〜300 地点の一般的なペースなら、数十年分が目安です。上限に達すると古い地点から削除されます。';

  @override
  String locationTrackGapNote(int hours) {
    return '$hours 時間以上離れた地点は線で結びません。';
  }

  @override
  String get locationTrackClear => '履歴を消去';

  @override
  String get locationTrackClearConfirm =>
      'この端末に記録されたすべての移動履歴が削除されます。元に戻すことはできません。';

  @override
  String get locationTrackCleared => '履歴を消去しました';

  @override
  String get locationTrackLegendNewer => '新しい';

  @override
  String get locationTrackLegendOlder => '古い';

  @override
  String get locationTrackLegendLatest => '最新の位置';

  @override
  String get locationTrackLegendStay => '滞在場所';

  @override
  String get locationTrackTimelineSection => 'タイムライン';

  @override
  String get locationTrackMetricDistance => '移動距離';

  @override
  String get locationTrackMetricPlaces => '滞在場所';

  @override
  String get locationTrackMetricMoving => '移動時間';

  @override
  String get locationTrackStayLabel => '滞在場所';

  @override
  String locationTrackStayDuration(String duration) {
    return '$duration 滞在';
  }

  @override
  String get locationTrackTripWalking => '徒歩';

  @override
  String get locationTrackTripCycling => '自転車';

  @override
  String get locationTrackTripDriving => '移動';

  @override
  String get locationTrackPrevDay => '前日';

  @override
  String get locationTrackNextDay => '翌日';

  @override
  String get locationTrackPickDate => '日付を選択';

  @override
  String get locationTrackRecenter => '全体を表示';

  @override
  String locationTrackDurationHoursMinutes(int hours, int minutes) {
    return '$hours時間$minutes分';
  }

  @override
  String locationTrackDurationHours(int hours) {
    return '$hours時間';
  }

  @override
  String locationTrackDurationMinutes(int minutes) {
    return '$minutes分';
  }

  @override
  String get locationTrackDurationUnderMinute => '1分未満';

  @override
  String get locationTrackDayEmptyAction => '直近7日間を表示';

  @override
  String get locationTrackMoreActions => 'その他のオプション';

  @override
  String get locationTrackExportCsvGz => '軌跡をエクスポート (.csv.gz)';

  @override
  String get locationTrackImportMerge => '軌跡をインポートして統合';

  @override
  String get locationTrackExportFailed => '軌跡をエクスポートできませんでした';

  @override
  String locationTrackImportMerged(String added, String total) {
    return '$added 件の新しい地点を統合しました（合計 $total 件）';
  }

  @override
  String get locationTrackImportEmpty => 'ファイル内に有効な軌跡データが見つかりませんでした';

  @override
  String get locationTrackImportFailed => '軌跡をインポートできませんでした';

  @override
  String get eewCancelled => '取り消し';

  @override
  String get eewCancelledNotice => '発表元がこの速報を取り消しました';

  @override
  String get eewFeedDown => '緊急地震速報の接続が切れています。再接続中…';

  @override
  String get notifyPresetSection => 'プリセット';

  @override
  String get notifyPresetRecommended => 'おすすめ';

  @override
  String get notifyPresetRecommendedDescription =>
      '所在地の地震・気象・防災の警報に加え、津波情報とお知らせ。震度速報と重複する地震報告は除きます';

  @override
  String get notifyPresetAll => 'すべて';

  @override
  String get notifyPresetAllDescription => 'すべてのチャンネルですべて受信。台湾全域の地震も含みます';

  @override
  String get notifyPresetEmergencyOnly => '緊急のみ';

  @override
  String get notifyPresetEmergencyOnlyDescription =>
      '安全に関わるときだけ通知：所在地の震度4以上の緊急地震速報、所在地の気象・防災の警報、津波警報';

  @override
  String get notifyPresetCustom => 'カスタム';

  @override
  String get notifyPresetCustomDescription => '下で各チャンネルを個別に設定';

  @override
  String notifyPresetConfirmTitle(String preset) {
    return '「$preset」を適用しますか？';
  }

  @override
  String get notifyPresetConfirmBody =>
      '下の各チャンネルがこの組み合わせに変わり、個別に選んだ設定は置き換えられます。';

  @override
  String get notifyPresetApply => '適用';

  @override
  String get notifyPresetApplying => '適用しています…';

  @override
  String get onboardingNotifyTitle => '通知の受け取り方';

  @override
  String get onboardingNotifyBody =>
      'まずは出発点を選んでください。各チャンネルは「通知設定」でいつでも個別に調整でき、どの選択肢でも緊急地震速報は受け取れます。';

  @override
  String get onboardingNotifySkip => 'あとで設定する';

  @override
  String get seismometerTitle => '地震計';

  @override
  String get seismometerIntensity => '計測震度';

  @override
  String seismometerCalibrating(int seconds) {
    return '校正中です。スマートフォンを動かさないでください（残り$seconds秒）';
  }

  @override
  String seismometerBuffering(int percent) {
    return 'データを収集中 $percent%';
  }

  @override
  String get seismometerMeasuring => '計測中';

  @override
  String get seismometerUnavailable => 'この端末には使える加速度センサーがありません';

  @override
  String get seismometerSessionMax => '最大震度';

  @override
  String get seismometerAcceleration => '加速度';

  @override
  String get seismometerPeakAcceleration => '最大加速度';

  @override
  String get seismometerSampleRate => 'サンプリングレート';

  @override
  String get seismometerReset => 'リセット';

  @override
  String get seismometerDisclaimer =>
      'スマートフォンを安定した平らな面に置いてください。端末のセンサー精度には限界があるため、この値は参考であり、中央気象署が発表する震度ではありません。';

  @override
  String get seismometerAlgorithm => 'ES-Net が用いる気象庁の計測震度の方法で計算しています';

  @override
  String get waveformLayerSubtitle => '観測点のリアルタイム波形とスペクトログラム（直近5分間）';

  @override
  String get waveformBand => '上下動の速度、1～10 Hz';

  @override
  String waveformBehind(int seconds) {
    return '$seconds秒遅れ';
  }

  @override
  String waveformSite(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'YOJ': '与那国島',
      'ISG': '石垣島',
      'JMJ2': '宮古島',
      'JOW': '沖縄',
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
  String get waveformMore => 'QuakeNekoでもっと見る';

  @override
  String get waveformTrace => '波形';

  @override
  String get waveformSpectrogram => 'スペクトログラム';

  @override
  String get waveformQuiet => '弱';

  @override
  String get waveformStrong => '強';

  @override
  String get waveformUsual => '平常';

  @override
  String get waveformDotEmpty => 'データなし';

  @override
  String waveformPlotSemanticsLabel(String plot, String station) {
    return '$stationの$plot、直近5分間';
  }

  @override
  String waveformNewest(String time) {
    return '最新データ $time';
  }

  @override
  String get waveformNoData => 'この観測点は現在データを送信していません';

  @override
  String get waveformNoStations => '現在データを送信している観測点はありません';

  @override
  String get waveformDisclaimer => '計器の観測データで、参考用です。公式の地震情報や警報ではありません。';

  @override
  String get trendRainPastHour => '過去1時間の雨量';

  @override
  String get trendRainHourLastReading => 'この時間帯の最終観測までの1時間雨量';

  @override
  String get experimentalCategorySound => 'サウンド';

  @override
  String get experimentalCategoryGraphics => 'グラフィック';

  @override
  String get experimentalCategoryTools => 'ツール';

  @override
  String get experimentalSeismometer => '地震計';

  @override
  String get experimentalSeismometerSubtitle => 'データタブに地震計を表示します';

  @override
  String get experimentalMeshtastic => 'Meshtastic';

  @override
  String get experimentalMeshtasticSubtitle => 'LoRa オフグリッド通信（開発中）';

  @override
  String get experimentalMeshtasticWarningTitle => 'Meshtastic は開発中です';

  @override
  String get experimentalMeshtasticWarningBody =>
      'まだ未完成の機能です。問題が起きたり、使えない場合があります。オンにすると「その他」に Mesh の項目が現れ、地図にも Mesh レイヤーが追加されます。';

  @override
  String get experimentalMeshtasticWarningConfirm => 'それでもオンにする';

  @override
  String get aiChatTitle => 'AIアシスタント';

  @override
  String get aiChatNew => '新しい会話';

  @override
  String get aiChatAbout => '説明';

  @override
  String get aiChatInputHint => '地震・天気・台風について質問…';

  @override
  String get aiChatSend => '送信';

  @override
  String get aiChatStop => '停止';

  @override
  String get aiChatDisclaimer => 'AIは間違えることがあります。緊急時は公式の警報に従ってください。';

  @override
  String get aiChatEmptyTitle => '何を知りたいですか？';

  @override
  String get aiChatSuggestionQuakes => '最近地震はありましたか？';

  @override
  String get aiChatSuggestionRain => '今日ここは雨が降りますか？';

  @override
  String get aiChatSuggestionTyphoon => '今、台風はありますか？';

  @override
  String get aiChatSuggestionAlerts => '現在出ている災害情報は？';

  @override
  String get aiChatThinking => '考え中…';

  @override
  String get aiChatWaiting => '応答を待っています…';

  @override
  String get aiChatStopped => '停止しました';

  @override
  String get aiChatOpenSettings => '設定を開く';

  @override
  String get aiChatCopied => 'コピーしました';

  @override
  String get aiChatSetupTitle => 'AIサービスが未設定です';

  @override
  String get aiChatSetupBody => '自分のAIサービスのURL、APIキー、モデルを入力すると使えます。';

  @override
  String get aiChatSetupAction => '設定する';

  @override
  String get aiIntroTitle => 'AIアシスタント';

  @override
  String get aiIntroBody =>
      '最近の地震、明日の天気、台風の進路などを質問できます。AIはまずDPIPのデータをリアルタイムで調べてから、あなたの言語で答えます。';

  @override
  String get aiIntroOwnKeyTitle => '自分のAIサービスを使います';

  @override
  String get aiIntroOwnKeyBody =>
      'ツール呼び出しに対応した OpenAI 互換の AI サービス（OpenAI、Google Gemini、Anthropic、OpenRouter など）の URL と API キーを入力します。利用量と料金はそのサービス側で計算されます。';

  @override
  String get aiIntroLocalTitle => 'キーはこの端末にだけ保存され、会話は保存されません';

  @override
  String get aiIntroLocalBody =>
      'APIキーはシステムのキー保管庫（iOSのキーチェーン、AndroidのKeystore）に保存され、ExpTechにアップロードされることはなく、バックアップで別の端末に移ることもありません。会話は保存されず、アプリを閉じると消えます。';

  @override
  String get aiIntroDataTitle => 'データの流れ';

  @override
  String get aiIntroDataBody =>
      '質問はこの端末から、設定したAIサービスへ直接送られ、ExpTechを経由しません。AIがデータを必要とするときは、アプリがDPIPの公開データサーバーに問い合わせますが、送るのは検索条件（地域コードや日付など）だけで、キーや会話は含みません。「ここ」がどこかを伝えるため、アプリに登録した現在地と保存した郷鎮（名称とコードのみ）もAIに伝えます。';

  @override
  String get aiIntroCautionTitle => 'AIは間違えることがあります';

  @override
  String get aiIntroCautionBody =>
      '回答は参考情報です。危険がありそうなときは、まず身の安全を確保し、中央気象署や政府の公式の警報・指示に従ってください。';

  @override
  String get aiIntroMcpTitle => '自分で作る';

  @override
  String get aiIntroMcpBody =>
      'DPIPのデータはMCPサーバーとしても公開されています（読み取り専用、キー不要）。Claude、ChatGPT など MCP 対応ツールにつないで、自分だけの使い方ができます。';

  @override
  String get aiIntroStart => '設定を始める';

  @override
  String get aiMcpTitle => 'DPIP MCPサーバー';

  @override
  String get aiMcpBody => 'Streamable HTTP に対応した MCP クライアントなら、このアドレスをそのまま使えます。';

  @override
  String get aiMcpCopyUrl => 'URLをコピー';

  @override
  String get aiMcpCopyConfig => '設定例をコピー';

  @override
  String get aiMcpCopied => 'コピーしました';

  @override
  String get aiSettingsTitle => 'AI設定';

  @override
  String get aiSettingsService => 'AIサービス';

  @override
  String get aiSettingsServiceBody =>
      'ツール呼び出しに対応した OpenAI 互換サービス（/chat/completions）なら使えます。下のサービスをタップすると URL が入力されます。';

  @override
  String get aiSettingsBaseUrl => 'API の URL';

  @override
  String get aiSettingsBaseUrlHelper => 'APIのベースURL。通常は /v1 で終わります。';

  @override
  String get aiSettingsUrlEmpty => 'URLを入力してください';

  @override
  String get aiSettingsUrlInvalid => '有効なURLではありません';

  @override
  String get aiSettingsUrlInsecure =>
      'https:// を使ってください。http:// はこの端末自身（localhost）にだけ使えます。';

  @override
  String get aiSettingsApiKey => 'APIキー';

  @override
  String get aiSettingsApiKeyHelper =>
      'この端末のキー保管庫にのみ保存されます。キーが不要なサービスでは空欄のままにしてください。';

  @override
  String get aiSettingsApiKeySaved =>
      'キーは保存済みです。空欄のままにすると今のキーを使い続けます。サービス URL を変えると削除されます。';

  @override
  String get aiSettingsShowKey => 'キーを表示';

  @override
  String get aiSettingsHideKey => 'キーを隠す';

  @override
  String get aiSettingsRemoveKey => '保存したキーを削除';

  @override
  String get aiSettingsKeyRemoved => 'キーを削除しました';

  @override
  String get aiSettingsModel => 'モデル';

  @override
  String get aiSettingsModelHelper =>
      'ツール呼び出し（function calling）に対応したモデルが必要です。右のボタンでモデル一覧を取得できます。';

  @override
  String get aiSettingsModelEmpty => 'モデルを入力または選択してください';

  @override
  String get aiSettingsFetchModels => 'モデル一覧を取得';

  @override
  String get aiSettingsFilterModels => 'モデルを検索';

  @override
  String get aiSettingsNoModels => 'このサービスはモデルを公開していません。モデル名を直接入力してください。';

  @override
  String get aiSettingsSave => '保存';

  @override
  String get aiSettingsSaved => '保存しました';

  @override
  String get aiSettingsSaveFailed => '設定を保存できませんでした。もう一度お試しください。';

  @override
  String get aiSettingsPrivacy => 'プライバシー';

  @override
  String get aiSettingsPrivacyBody =>
      'キーはこの端末のキー保管庫にのみ保存され、ExpTechにアップロードされることはありません。会話はこの端末とあなたのAIサービスの間だけでやり取りされ、保存されません。AIがデータを調べるときは、検索条件だけがDPIPのデータサーバーに送られます。';

  @override
  String get aiSettingsForget => 'AI設定をすべて消去';

  @override
  String get aiSettingsForgetTitle => 'AI設定を消去しますか？';

  @override
  String get aiSettingsForgetBody => 'URL、モデル、キーがこの端末から削除されます。';

  @override
  String get aiSettingsForgetConfirm => '消去';

  @override
  String get aiSettingsForgotten => 'AI設定を消去しました';

  @override
  String get aiToolEarthquake => '地震情報';

  @override
  String get aiToolWeather => '気象情報';

  @override
  String get aiToolTyphoon => '台風情報';

  @override
  String get aiToolTsunami => '津波情報';

  @override
  String get aiToolNotices => '災害情報';

  @override
  String get aiToolPlaces => '地点';

  @override
  String get aiToolTimeline => 'データの時刻';

  @override
  String get aiToolOther => 'データ';

  @override
  String aiToolRunning(String subject) {
    return '$subjectを調べています…';
  }

  @override
  String aiToolDone(String subject) {
    return '$subjectを調べました';
  }

  @override
  String aiToolFailed(String subject) {
    return '$subjectを取得できませんでした';
  }

  @override
  String get aiErrorUnauthorized => 'APIキーが無効か期限切れ、またはこのモデルを使う権限がありません。';

  @override
  String get aiErrorNotFound => 'APIまたはモデルが見つかりません。URLとモデル名を確認してください。';

  @override
  String get aiErrorRateLimited =>
      'AIサービスのレート制限または利用枠の上限に達しました。しばらくしてから再試行するか、プランを確認してください。';

  @override
  String get aiErrorRejected =>
      'AIサービスがリクエストを拒否しました。モデルがツール呼び出しに対応していない可能性があります。';

  @override
  String get aiErrorServer => 'AIサービスで一時的なエラーが発生しました。しばらくしてから再試行してください。';

  @override
  String get aiErrorNetwork => 'AIサービスに接続できません。ネットワークを確認してください。';

  @override
  String get aiErrorTimeout => 'AIサービスの応答に時間がかかりすぎています。';

  @override
  String get aiErrorBadResponse =>
      'AIサービスの応答を読み取れませんでした。このURLはOpenAI互換のAPIではない可能性があります。';

  @override
  String get aiErrorToolsUnavailable =>
      'DPIPのデータサーバーに接続できません。しばらくしてから再試行してください。';

  @override
  String get aiErrorTooManySteps =>
      'AIがデータを何度も調べましたが答えが出ませんでした。もっと具体的に質問してください。';

  @override
  String aiErrorServiceSaid(String detail) {
    return 'サービスからのメッセージ：$detail';
  }

  @override
  String get locationModeTitle => '現在地と通知エリア';

  @override
  String get locationModeAuto => '自動（GPS）';

  @override
  String get locationModeAutoSubtitle =>
      'スマートフォンの位置から現在地と通知エリアを決め、移動すると自動で更新します。おすすめです。';

  @override
  String get locationModeManual => '町村を手動で指定';

  @override
  String get locationModeManualSubtitle => '選んだ町村を常に使い、GPS をオフにします。';

  @override
  String locationModeManualSummary(String place) {
    return '手動：$place';
  }

  @override
  String locationModeManualBanner(String place) {
    return '手動で設定中です。現在地とすべての通知は$placeに固定され、GPS はオフです。そこにいないときは、現在地の緊急警報を受け取れないことがあります。';
  }

  @override
  String get locationModeSwitchToAuto => '自動（GPS）に戻す';

  @override
  String get locationModeChangeTown => '町村を変更';

  @override
  String get locationModeWarningTitle => '必要な場合を除き、手動で設定しないでください';

  @override
  String get locationModeWarningGpsOff => 'GPS がオフになり、現在地はあなたの移動に追従しなくなります';

  @override
  String get locationModeWarningFixedTown =>
      '緊急地震速報、津波、各種警報・注意報など、すべての通知は選んだ町村だけを対象に届きます';

  @override
  String get locationModeWarningMayMiss => 'その町村にいないときは、現在地の緊急警報を受け取れないことがあります';

  @override
  String get locationModeWarningHint => 'スマートフォンで位置を取得できない場合を除き、自動のままにしてください。';

  @override
  String get locationModeWarningAcknowledge =>
      '手動設定では現在地の緊急警報を受け取れないことがあると理解しました';

  @override
  String get locationModeWarningContinue => 'それでも手動で設定';

  @override
  String get locationModeKeepAuto => '自動のままにする';

  @override
  String get locationModePickTownTitle => '町村を選択';

  @override
  String get locationModeSwitchedToAuto => '自動に戻しました。GPS で位置を取得します';

  @override
  String get homeManualLocationHint => '現在地は手動設定です。タップすると自動に戻せます';

  @override
  String locationModeWarningDismiss(int days) {
    return '閉じる（$days 日後に再表示）';
  }

  @override
  String get locationModeManualBadge => '現在地を手動で設定中';

  @override
  String get eventHazardEarthquake => '地震';

  @override
  String get eventHazardTsunami => '津波';

  @override
  String get eventHazardWind => '強風';

  @override
  String get eventHazardHeavyRain => '大雨';

  @override
  String get eventHazardFlood => '浸水';

  @override
  String get eventHazardRiverRise => '河川水位';

  @override
  String get eventHazardDamRelease => 'ダム放流';

  @override
  String get eventHazardSwell => '高波';

  @override
  String get eventHazardDebrisFlow => '土石流';

  @override
  String get eventHazardLandslideDam => '天然ダム';

  @override
  String get eventHazardThunderstorm => '雷雨';

  @override
  String get eventHazardFog => '濃霧';

  @override
  String get eventHazardRoadClosure => '通行止め';

  @override
  String get eventHazardAnnouncement => 'お知らせ';

  @override
  String get eventHazardClosure => '休業・休校';

  @override
  String get eventHazardOther => 'その他';

  @override
  String get eventStatusCancelled => '取り消し済み';

  @override
  String get eventStatusOpenEnded => '終了時刻未定';

  @override
  String get eventStatusActive => '発表中';

  @override
  String get eventStatusEnded => '終了';

  @override
  String eventReportSerial(int serial) {
    return '第 $serial 報';
  }

  @override
  String get eventReportKindIssue => '発表';

  @override
  String get eventReportKindUpdate => '更新';

  @override
  String get eventReportKindCorrect => '訂正済み';

  @override
  String get eventReportKindCancel => '取り消し';

  @override
  String get eventReportKindUnknown => '不明';

  @override
  String get eventDetailTitle => 'イベント詳細';

  @override
  String get eventDetailReports => 'すべての報';

  @override
  String eventDetailEnds(String time) {
    return '終了時刻：$time';
  }

  @override
  String get eventDetailEndsUndetermined => '未定';

  @override
  String get eventDetailShowOriginal => '原文を表示';

  @override
  String get eventDetailShowTranslation => '翻訳を表示';

  @override
  String eventDetailShowAll(int count) {
    return 'すべて表示（$count）';
  }

  @override
  String get eventDetailShowLess => '閉じる';

  @override
  String get eventDetailEewLatest => '最新の推定';

  @override
  String get eventDetailIntensityByArea => '各地の震度';

  @override
  String get eventDetailMissingStations => '未受信の観測点';

  @override
  String get eventDetailTsunamiByArea => '地域ごとの予想';

  @override
  String get eventDetailTsunamiObserved => '観測値';

  @override
  String get eventDetailAffectedAreas => '影響地域';

  @override
  String get eventDetailStations => '観測点';

  @override
  String get eventFactMagnitude => 'マグニチュード';

  @override
  String get eventFactDepth => '深さ';

  @override
  String get eventFactMaxIntensity => '最大震度';

  @override
  String get eventFactEpicenter => '震央';

  @override
  String get eventFactOriginTime => '発生時刻';

  @override
  String get eventFactSerial => '報数';

  @override
  String get eventFactWaveHeight => '波の高さ';

  @override
  String get eventFactArrivalTime => '到達時刻';

  @override
  String get eventFactRainfall => '1時間雨量';

  @override
  String get eventFactWindSpeed => '風速';

  @override
  String get eventFactGust => '最大瞬間風速';

  @override
  String get eventFactVisibility => '視程';

  @override
  String get eventFactWaterLevel => '水位';

  @override
  String get eventFactWarningLevel => '警戒水位';

  @override
  String get eventFactLightningStrikes => '落雷数';

  @override
  String get eventFactRoad => '道路';

  @override
  String get eventFactLocation => '場所';

  @override
  String get eventFactStation => '観測所';

  @override
  String get eventUntranslatedTag => '未翻訳';

  @override
  String get eventUntranslatedNotice => 'まだお使いの言語に翻訳されていないため、中国語の原文を表示しています。';

  @override
  String get liveUpdateChannelName => '緊急地震速報ライブアップデート';

  @override
  String get liveUpdateChannelDescription =>
      '最新の報と揺れが届くまでのカウントダウンをステータスバーに表示し続けます。音は鳴りません。';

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
  String get liveUpdateSourceCwa => '気象署';

  @override
  String get liveUpdatePrecisionUsable => '精度良好';

  @override
  String get liveUpdatePrecisionLow => '精度低';

  @override
  String get liveUpdatePrecisionAssumed => '仮定震源';

  @override
  String get liveUpdateNoSourceParameters => '震源要素の推定なし';

  @override
  String get liveUpdateLocalRealtime => '現在地・リアルタイム';

  @override
  String get liveUpdateMaxEstimate => '最大予想';

  @override
  String get liveUpdateArrived => '到達';

  @override
  String get liveUpdateCancelledChip => '取消';

  @override
  String get liveUpdateNotProvided => '提供なし';

  @override
  String get liveUpdateNoteCancelled => '先ほどの緊急地震速報は取り消されました';

  @override
  String get liveUpdateNoteFinal => '今後の情報に注意してください。';

  @override
  String get liveUpdateNoteSevere => '緊急地震速報の特別警報です。身の安全を確保してください。';

  @override
  String get liveUpdateNoteFirstAlert => '緊急地震速報が発表されました。強い揺れに警戒してください。';

  @override
  String liveUpdateNoteNsspe(String intensity) {
    return '大きな加速度を検知したため、予想震度を$intensityとしています。';
  }

  @override
  String get liveUpdateNoteDirect => 'リアルタイムのデータから直接推定した予想震度です。';

  @override
  String get liveUpdateNoteLowPrecision =>
      '限られた数の観測点のみを使用しているため、震源の精度が低い可能性があります。';

  @override
  String get liveUpdateDisclaimer => '最終的な結果は気象署の発表内容をご確認ください';

  @override
  String get liveUpdateIntensityLevelSuffix => '';

  @override
  String get liveUpdateIntensityLowerSuffix => '弱';

  @override
  String get liveUpdateIntensityUpperSuffix => '強';

  @override
  String get liveUpdateArrivalLabel => '到達';

  @override
  String get notifyVolumeSection => '音量';

  @override
  String get notifyVolumeExplain =>
      'アラームの音量は、マナーモードやバイブレーションのときも通常は鳴ります。通知の音量は端末の通知音量に従い、消音中は鳴りません。';

  @override
  String get notifyVolumeChoiceAlarm => 'アラームの音量';

  @override
  String get notifyVolumeChoiceNotification => '通知の音量';

  @override
  String get notifyVolumeChoiceByLevel => '警報のレベルに応じて';

  @override
  String get notifyVolumeChoiceByLevelDetail => '重大な警報はアラームの音量、それ以外は通知の音量';

  @override
  String notifyVolumeChoiceDefault(String volume) {
    return '$volume（デフォルト）';
  }

  @override
  String notifyOptionWithVolume(String option, String volume) {
    return '$option · $volume';
  }

  @override
  String get homeDetailDewPoint => '露点';

  @override
  String get homeDetailRainChance => '降水確率';

  @override
  String homeDetailRainSummary(String pop, String humidity) {
    return '最高 $pop% · 平均湿度 $humidity%';
  }

  @override
  String homeDetailRainPeakTime(String time) {
    return '降水のピーク $time';
  }

  @override
  String homeDetailPeakWind(String wind) {
    return '最大風 $wind';
  }

  @override
  String homeDetailFeelsLikeRange(String min, String max) {
    return '体感 $min°–$max°';
  }

  @override
  String get homeDetailElevation => '標高';

  @override
  String homeDetailBeaufort(String level) {
    return '風力 $level';
  }

  @override
  String get moreSectionAccount => 'アカウント';

  @override
  String get accountTitle => 'ExpTech アカウント';

  @override
  String get accountSignedOut => 'ログインしていません';

  @override
  String get accountOptional => 'ログインは任意です。地震速報、天気、通知はアカウントがなくても使えます。';

  @override
  String get accountSignIn => 'ログインまたは登録';

  @override
  String get accountSigningIn => 'ログイン中…';

  @override
  String get accountSignInHint =>
      'ブラウザが開きます。メールアドレスと届いた確認コードを入力してください。パスワードは不要です。初めてログインするとアカウントが作成されます。';

  @override
  String accountUserId(String id) {
    return 'ユーザー ID $id';
  }

  @override
  String get accountManage => 'アカウントを管理';

  @override
  String get accountDelete => 'アカウントを削除';

  @override
  String get accountDeleteHint => 'ウェブサイトを開いて削除を完了します。';

  @override
  String get accountSignOut => 'ログアウト';

  @override
  String get accountSignOutTitle => 'ExpTech アカウントからログアウトしますか？';

  @override
  String get accountSignOutBody => 'このスマートフォンからログイン情報を削除し、アクセス権を取り消します。';

  @override
  String get accountSignOutNotRevoked =>
      'このスマートフォンからログアウトしましたが、サーバーに接続できず、アクセス権を取り消せませんでした。アカウント管理ページで「DPIP」という名前のトークンを削除できます。';

  @override
  String get accountErrorNetwork => 'ログインサーバーに接続できません。ネットワークを確認して、もう一度お試しください。';

  @override
  String get accountErrorServer => 'ログインサーバーで問題が発生しています。しばらくしてからお試しください。';

  @override
  String get accountErrorRejected => 'ログインが完了しませんでした。もう一度お試しください。';

  @override
  String get accountErrorTooManyTokens =>
      'このアカウントの API トークン数が上限に達しています。アカウント管理ページで不要なトークンを削除してから、もう一度ログインしてください。';

  @override
  String get accountErrorNoBrowser => 'ブラウザを開けませんでした。';

  @override
  String get accountErrorStorage => 'このスマートフォンにログイン情報を安全に保存できないため、ログインしていません。';

  @override
  String get accountErrorExpired => 'ログインが無効になりました。もう一度ログインしてください。';

  @override
  String get mapEventNoArea => 'このイベントには表示できる範囲がありません';

  @override
  String get mapEventAreaFailed => 'イベントの範囲を読み込めませんでした';

  @override
  String yearReviewTitle(int year) {
    return '$year年のふりかえり';
  }

  @override
  String get yearReviewBannerSubtitle => 'DPIPと過ごした一年を見てみよう';

  @override
  String get yearReviewClose => '閉じる';

  @override
  String yearReviewIntroHeadline(int year) {
    return '$year年のふりかえり';
  }

  @override
  String get yearReviewIntroBody => 'この一年、地震も天気もDPIPと一緒に見守ってきました。';

  @override
  String get yearReviewTapHint => 'タップして次へ';

  @override
  String get yearReviewPrivacyNote => 'ローカルデータがサーバーにアップロードされることはありません。';

  @override
  String get yearReviewUsageTitle => 'アプリの使い方';

  @override
  String get yearReviewUsageEmpty => 'まだ利用記録がありません。また来年。';

  @override
  String yearReviewUsageEmptyDate(String date) {
    return '$dateから記録しています。また来年。';
  }

  @override
  String get yearReviewUsageOpens => '起動回数';

  @override
  String get yearReviewUsageActiveDays => '利用日数';

  @override
  String get yearReviewUsageMinutes => '利用時間';

  @override
  String get yearReviewUsageBusiestHour => 'よく使う時間帯';

  @override
  String yearReviewUsageHour(int hour) {
    return '$hour:00';
  }

  @override
  String get yearReviewUsageTopScreen => 'よく開いた画面';

  @override
  String yearReviewDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count日',
    );
    return '$_temp0';
  }

  @override
  String yearReviewMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count分',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackTitle => '歩いた場所';

  @override
  String get yearReviewTrackEmpty => 'バックグラウンド位置情報をオンにすると記録されます。';

  @override
  String get yearReviewTrackKmLabel => '移動距離（km）';

  @override
  String yearReviewTrackLoop(String laps) {
    return '台湾一周 $laps 周分';
  }

  @override
  String get yearReviewTrackPlaces => '訪れた場所';

  @override
  String yearReviewPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countか所',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackFixes => '位置情報の記録';

  @override
  String yearReviewFixes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String get yearReviewTrackBusiestMonth => 'よく出かけた月';

  @override
  String yearReviewTrackMonth(int month) {
    return '$month月';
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
    return '北緯$lat° 東経$lng°';
  }

  @override
  String get yearReviewQuakesTitle => '震度1以上の地震';

  @override
  String get yearReviewQuakesEmpty => '所在地を設定すると表示されます';

  @override
  String get yearReviewQuakesFelt => '震度1以上の回数';

  @override
  String get yearReviewQuakesNone => '今年は揺れを感じた地震がありません';

  @override
  String get yearReviewQuakesMaxIntensity => '最大震度';

  @override
  String get yearReviewQuakesStrongest => '最も強い地震';

  @override
  String get yearReviewQuakesMagnitudeLabel => 'マグニチュード';

  @override
  String yearReviewQuakesCity(String city) {
    return '$cityの記録';
  }

  @override
  String yearReviewSummaryTitle(int year) {
    return 'DPIPと過ごした$year年';
  }

  @override
  String get yearReviewSummaryOpens => '起動回数';

  @override
  String get yearReviewSummaryDistance => '移動距離';

  @override
  String get yearReviewSummaryQuakes => '感じた地震';

  @override
  String get yearReviewSummaryNoData => 'データなし';

  @override
  String yearReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count回',
    );
    return '$_temp0';
  }

  @override
  String yearReviewTrackKm(String km) {
    return '$km km';
  }

  @override
  String get yearReviewShare => '共有';

  @override
  String get yearReviewShareFailed => '共有できませんでした。もう一度お試しください。';

  @override
  String yearReviewShareSubject(int year) {
    return '私の$year年のふりかえり';
  }

  @override
  String get yearReviewPlacesTitle => 'いた場所';

  @override
  String get yearReviewPlacesTowns => '訪れた市区町村';

  @override
  String get yearReviewPlacesTopTitle => '長くいた場所';

  @override
  String yearReviewPlacesHours(String hours) {
    return '$hours 時間';
  }

  @override
  String yearReviewPlacesRow(String town, String city) {
    return '$town（$city）';
  }

  @override
  String get yearReviewPlacesOvernight => '最も泊まった場所';

  @override
  String get yearReviewPlacesEmpty => 'バックグラウンド位置情報をオンにすると、訪れた場所が記録されます。';

  @override
  String get yearReviewWeatherTitle => '現在地の天気';

  @override
  String get yearReviewWeatherHottest => '最高気温';

  @override
  String get yearReviewWeatherColdest => '最低気温';

  @override
  String get yearReviewWeatherWettest => '最大1時間雨量（mm）';

  @override
  String get yearReviewWeatherDays => '記録日数';

  @override
  String get yearReviewWeatherEmpty => 'まだ天気の記録がありません';

  @override
  String yearReviewWeatherEmptyDate(String date) {
    return '$dateから記録しています。また来年。';
  }

  @override
  String get yearReviewQuakeMonthsTitle => '月別の地震回数';

  @override
  String get yearReviewQuakeMonthsByMonth => '月別回数';

  @override
  String get yearReviewQuakeDistribution => '震度の分布';

  @override
  String get yearReviewQuakeLatest => '最近の地震';

  @override
  String yearReviewMonthNumber(int month) {
    return '$month';
  }

  @override
  String get yearReviewPictureTitle => '画像を選ぶ';

  @override
  String get yearReviewPictureSummary => 'まとめ';

  @override
  String get yearReviewPictureUsage => 'アプリの利用';

  @override
  String get yearReviewPicturePlaces => '行った場所';

  @override
  String get yearReviewPictureTrack => '移動の軌跡';

  @override
  String yearReviewPictureTrackNote(int month) {
    return 'この画像には$month月のおおよその移動経路（精度は約1km）が描かれます。見た人に普段いる場所を推測される可能性があります。';
  }

  @override
  String get yearReviewPictureFailed => '画像を作成できませんでした。もう一度お試しください。';

  @override
  String get yearReviewPictureSummaryCaption => '1年をまるごと1枚に';

  @override
  String get yearReviewPictureUsageCaption => 'DPIPを開いた時間帯';

  @override
  String get yearReviewPicturePlacesCaption => '行った市区町村を地図に';

  @override
  String get yearReviewTaiwanQuakesTitle => '台湾における今年の地震';

  @override
  String get yearReviewTaiwanQuakesCount => 'マグニチュード4.0以上の地震';

  @override
  String get yearReviewTaiwanQuakesLegend =>
      '県と市の色はこの1年の最大震度、✕は震央です。震度が大きいほど大きく表示します。';

  @override
  String get yearReviewTaiwanQuakesByMonth => '月別のマグニチュード4.0以上の地震';

  @override
  String get yearReviewTaiwanQuakesEmpty => '全国の地震データを取得できません';

  @override
  String get yearReviewTaiwanQuakesNone => '今年はマグニチュード4.0以上の地震はありません';
}
