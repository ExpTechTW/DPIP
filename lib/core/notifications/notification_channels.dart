import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/notifications/alert_volume_category.dart';
import 'package:dpip/core/notifications/plain_channels.dart';
import 'package:material_ui/material_ui.dart';

/// The DPIP notification channel + group catalogue.
///
/// Ported from the legacy app: 21 alert channels across 5 groups (EEW,
/// earthquake, weather, tsunami, other) — each with its own importance, critical-
/// alert flag, sound (`resource://raw/<name>` — Android `.mp3` / iOS `.aiff`),
/// and vibration — plus a standalone `background` service channel. Android caches
/// a channel's settings after first creation, so [version] is bumped whenever a
/// definition changes to force a re-create on next launch. (Adding a brand-new
/// channel needs no bump — `initialize` creates it without touching the others.)
///
/// On Android every audible alert channel also has a twin on the other volume
/// ([volumeTwins]), so that the volume an alert plays on can be chosen at all;
/// [androidChannels] is the two together. And every audible channel has a
/// replacement on its own volume ([replacementOf]), which exists only on an
/// install an older build gave the wrong one: Android freezes a channel's
/// volume, so the app moves such a channel to its replacement instead
/// (`PlainChannels.replacedAmong`, [androidChannelsReplacing]).
///
/// Renaming or dropping a channel is not finished here: Android keeps the old
/// one on every upgraded device until the app deletes it, so its key goes into
/// `RetiredChannels.keys` (`retired_channels.dart`). **Renaming one is not
/// harmless either**, even keeping its key: awesome answers a new name on an
/// existing channel by creating `<key>_<digest>` beside it, on the notification
/// volume, and then posts there (`ChannelManager.saveAndroidChannel` in
/// AndroidAwnCore 0.12.1). That is why the catalogue's own names never carry
/// the volume, and only the twins' and the replacements' do.
abstract final class NotificationChannels {
  const NotificationChannels._();

  /// Bump when any channel definition below changes, to force a re-create.
  ///
  /// **The bump is not optional paperwork.** Android resolves
  /// `resource://raw/<name>` to a numeric resource ID when a channel is first
  /// created and caches that number system-side; the docs forbid changing a
  /// created channel's behaviour, so the only repair is delete + re-create.
  /// Resource IDs are re-assigned whenever the resource set changes — and when
  /// the sound files were re-encoded in place (#525) with no bump, upgraded
  /// installs kept channels pointing at numbers from an older APK: crossed or
  /// silent sounds on every device that had seen the previous build. Bumping
  /// this counter is what makes [NotificationService] force-update them.
  static const int version = 5;

  /// Default status-bar icon (Android) — a monochrome drawable.
  static const String icon = 'resource://drawable/ic_stat_name';

  /// The channel groups shown in the OS notification settings.
  static final List<NotificationChannelGroup> groups = [
    NotificationChannelGroup(
      channelGroupKey: 'group_eew',
      channelGroupName: '地震速報',
    ),
    NotificationChannelGroup(
      channelGroupKey: 'group_eq',
      channelGroupName: '地震',
    ),
    NotificationChannelGroup(
      channelGroupKey: 'group_info',
      channelGroupName: '天氣',
    ),
    NotificationChannelGroup(
      channelGroupKey: 'group_tsunami',
      channelGroupName: '海嘯',
    ),
    NotificationChannelGroup(
      channelGroupKey: 'group_mesh',
      channelGroupName: 'LoRa 網狀網路',
    ),
    NotificationChannelGroup(
      channelGroupKey: 'group_other',
      channelGroupName: '其他',
    ),
  ];

  /// Every alert channel, in display order.
  static final List<NotificationChannel> channels = [
    NotificationChannel(
      channelGroupKey: 'group_eew',
      channelKey: 'eew_alert-important-v2',
      channelName: '緊急地震速報(重大)',
      channelDescription: '最大震度 5 弱以上以及所在地(鄉鎮)預估震度 4 以上',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      criticalAlerts: true,
      playSound: true,
      soundSource: 'resource://raw/eew_alert',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: highVibrationPattern,
      locked: true,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eew',
      channelKey: 'eew_alert-general-v2',
      channelName: '緊急地震速報(一般)',
      channelDescription: '最大震度 5 弱以上以及所在地(鄉鎮)預估震度 2 以上',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/eew',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eew',
      channelKey: 'eew_alert-silent-v2',
      channelName: '緊急地震速報(無聲通知)',
      channelDescription: '最大震度 5 弱以上以及所在地(鄉鎮)預估震度 1 以上',
      importance: NotificationImportance.Low,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: false,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: lowVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eew',
      channelKey: 'eew-important-v2',
      channelName: '地震速報(重大)',
      channelDescription: '所在地(鄉鎮)預估震度 4 以上',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      criticalAlerts: true,
      playSound: true,
      soundSource: 'resource://raw/eew',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: highVibrationPattern,
      locked: true,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eew',
      channelKey: 'eew-general-v2',
      channelName: '地震速報(一般)',
      channelDescription: '所在地(鄉鎮)預估震度 2 以上',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/eew',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eew',
      channelKey: 'eew-silence-v2',
      channelName: '地震速報 (無聲通知)',
      channelDescription: '所在地(鄉鎮)預估震度 1 以上',
      importance: NotificationImportance.Low,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: false,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: lowVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eq',
      channelKey: 'int_report-general-v2',
      channelName: '震度速報(一般)',
      channelDescription: '所在地(鄉鎮)實測震度 3 以上',
      importance: NotificationImportance.High,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/report',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eq',
      channelKey: 'int_report-silence-v2',
      channelName: '震度速報 (無聲通知)',
      channelDescription: '所在地(鄉鎮)實測震度 1 以上',
      importance: NotificationImportance.Low,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: false,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: lowVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eq',
      channelKey: 'eq-v2',
      channelName: '強震監視器(一般)',
      channelDescription: '偵測到晃動',
      importance: NotificationImportance.High,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/eq',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eq',
      channelKey: 'report-general-v2',
      channelName: '地震報告(一般)',
      channelDescription: '地震報告所在地震度 3 以上',
      importance: NotificationImportance.Default,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/report',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: lowVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_eq',
      channelKey: 'report-silence-v2',
      channelName: '地震報告 (無聲通知)',
      channelDescription: '地震報告所在地震度 1 以上',
      groupAlertBehavior: GroupAlertBehavior.Children,
      importance: NotificationImportance.Min,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: false,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: false,
    ),
    NotificationChannel(
      channelGroupKey: 'group_info',
      channelKey: 'thunderstorm-important-v2',
      channelName: '山區暴雨(重大)',
      channelDescription: '所在地(鄉鎮)發布山區暴雨時',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      criticalAlerts: true,
      playSound: true,
      soundSource: 'resource://raw/rain',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: highVibrationPattern,
      locked: true,
    ),
    NotificationChannel(
      channelGroupKey: 'group_info',
      channelKey: 'thunderstorm-general-v2',
      channelName: '雷雨即時訊息(一般)',
      channelDescription: '所在地(鄉鎮)發布雷雨即時訊息時',
      importance: NotificationImportance.High,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/rain',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_info',
      channelKey: 'weather_major-important-v2',
      channelName: '天氣警特報(重大)',
      channelDescription: '所在地(鄉鎮)發布紅色燈號之天氣警特報',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      criticalAlerts: true,
      playSound: true,
      soundSource: 'resource://raw/weather',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: highVibrationPattern,
      locked: true,
    ),
    NotificationChannel(
      channelGroupKey: 'group_info',
      channelKey: 'weather_minor-general-v2',
      channelName: '天氣警特報(一般)',
      channelDescription: '所在地(鄉鎮)發布上述除外燈號之天氣警特報',
      importance: NotificationImportance.Default,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/weather',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_info',
      channelKey: 'evacuation_major-important-v2',
      channelName: '防災資訊(重大)',
      channelDescription: '所在地(鄉鎮)發布土石流、淹水或堰塞湖防災警訊時',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      criticalAlerts: true,
      playSound: true,
      soundSource: 'resource://raw/warn',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: highVibrationPattern,
      locked: true,
    ),
    NotificationChannel(
      channelGroupKey: 'group_info',
      channelKey: 'evacuation_minor-general-v2',
      channelName: '防災資訊(一般)',
      channelDescription: '所在地(鄉鎮)發布土石流、淹水或堰塞湖防災資訊時',
      importance: NotificationImportance.High,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/normal',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: mediumVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_tsunami',
      channelKey: 'tsunami-important-v2',
      channelName: '海嘯資訊(重大)',
      channelDescription: '海嘯警報發布時',
      importance: NotificationImportance.Max,
      defaultPrivacy: NotificationPrivacy.Public,
      criticalAlerts: true,
      playSound: true,
      soundSource: 'resource://raw/tsunami',
      defaultRingtoneType: DefaultRingtoneType.Alarm,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: highVibrationPattern,
      locked: true,
    ),
    NotificationChannel(
      channelGroupKey: 'group_tsunami',
      channelKey: 'tsunami-general-v2',
      channelName: '海嘯資訊(一般)',
      channelDescription: '海嘯消息發布時',
      importance: NotificationImportance.Default,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/normal',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: lowVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_tsunami',
      channelKey: 'tsunami-silent-v2',
      channelName: '太平洋海嘯消息 (無聲通知)',
      channelDescription: '太平洋海嘯消息發布時',
      groupAlertBehavior: GroupAlertBehavior.Children,
      importance: NotificationImportance.Min,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: false,
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: false,
    ),
    NotificationChannel(
      channelGroupKey: 'group_other',
      channelKey: 'announcement-general-v2',
      channelName: '其他通知',
      channelDescription: '發送公告時',
      importance: NotificationImportance.Default,
      defaultPrivacy: NotificationPrivacy.Public,
      playSound: true,
      soundSource: 'resource://raw/info',
      defaultColor: Colors.red,
      ledColor: Colors.red,
      enableVibration: true,
      vibrationPattern: lowVibrationPattern,
    ),
    // Locally raised, never pushed: the mesh is an off-grid path, so these two
    // are posted by the app itself from the BLE link (see `MeshAlerts`) — there
    // is no server involved and no internet needed for them to arrive.
    NotificationChannel(
      channelGroupKey: 'group_mesh',
      channelKey: 'mesh_message',
      channelName: 'Meshtastic 訊息',
      channelDescription: '從 LoRa 網狀網路收到的訊息',
      importance: NotificationImportance.High,
      defaultColor: const Color(0xFF4CAF50),
      ledColor: const Color(0xFF4CAF50),
      playSound: true,
      vibrationPattern: lowVibrationPattern,
    ),
    NotificationChannel(
      channelGroupKey: 'group_mesh',
      channelKey: 'mesh_node',
      channelName: 'Meshtastic 新節點',
      channelDescription: '第一次聽到某個節點時通知',
      importance: NotificationImportance.Low,
      defaultColor: const Color(0xFF4CAF50),
      channelShowBadge: false,
      playSound: false,
      enableVibration: false,
      enableLights: false,
    ),
    // Standalone (no group): a low-importance, silent channel for any background
    // service notice. Kept for parity with the legacy catalogue; the rewrite's
    // background location is geofence-based (no persistent notification), so it
    // isn't actively posted to today.
    NotificationChannel(
      channelKey: 'background',
      channelName: '自動定位',
      channelDescription: '背景定位服務通知',
      importance: NotificationImportance.Low,
      defaultColor: const Color(0xFF2196F3),
      channelShowBadge: false,
      enableVibration: false,
      enableLights: false,
      playSound: false,
      locked: true,
    ),
  ];

  /// What a twin or a replacement appends to its channel's key: the volume it
  /// plays on.
  ///
  /// A `.`, never a `_`. awesome looks a channel up by its key and, failing
  /// that, by any id that starts `<key>_` (`ChannelManager.getAndroidChannel`),
  /// so a twin named `<key>_…` could answer for the channel it twins.
  static String twinSuffix(ChannelAudioUsage usage) => switch (usage) {
    ChannelAudioUsage.alarm => '.alarm',
    ChannelAudioUsage.notification => '.notify',
  };

  /// Every alert channel with a volume choice ([AlertVolumeCategory]), again,
  /// on the other volume — Android only.
  ///
  /// The catalogue channel keeps its key and the volume it has always had, so
  /// nothing an install already has is re-created; the twin is the new
  /// channel. It is the same channel in every other respect except two: its
  /// name says which volume it is on (`地震速報(重大)・通知音量`), and
  /// `criticalAlerts` follows the volume, so that on Android, as in the
  /// catalogue, exactly the alarm-volume channels carry it, and [behaviourOf]
  /// describes a twin by the volume it is really on.
  static final List<NotificationChannel> volumeTwins = List.unmodifiable(
    _twinByKey.values,
  );

  /// Everything an Android install registers when nothing has been replaced:
  /// [channels], then [volumeTwins].
  static final List<NotificationChannel> androidChannels = List.unmodifiable([
    ...channels,
    ...volumeTwins,
  ]);

  /// Everything an Android install registers once each catalogue channel in
  /// [replaced] has been moved to its [replacementOf]: [channels] with each of
  /// those in its place, then [volumeTwins].
  ///
  /// A replaced channel must never be registered again, by anyone: Android
  /// answers a deleted id created again with the deleted channel, frozen
  /// volume and all, so registering it would bring back the very channel the
  /// replacement exists to retire.
  static List<NotificationChannel> androidChannelsReplacing(
    Set<String> replaced,
  ) => replaced.isEmpty
      ? androidChannels
      : List.unmodifiable([
          for (final channel in channels)
            if (replaced.contains(channel.channelKey))
              _replacementByKey[channel.channelKey] ?? channel
            else
              channel,
          ...volumeTwins,
        ]);

  /// The twin of the catalogue channel [channelKey], or null when it has none.
  static NotificationChannel? twinOf(String channelKey) =>
      _twinByKey[channelKey];

  /// The channel that takes over from the catalogue channel [channelKey] on an
  /// install whose [channelKey] plays on another volume than the catalogue
  /// gives it, or null for a channel that plays nothing.
  ///
  /// Android freezes a channel's volume when the channel is created, and
  /// deleting it and creating the same id again brings the old one back — so
  /// an install whose plain ids an older build created keeps that build's
  /// volumes through every update: every audible one on the notification
  /// volume up to 26.1 (awesome created them), every one with a sound file
  /// on the alarm volume from 26.2 to 26w49c (the first plain-channel
  /// mirror). The only channel
  /// that can play on the catalogue's volume there is a new one: this, named
  /// like a twin (`<key>.alarm` or `<key>.notify`, `…・鬧鐘音量` or `…・通知音量`)
  /// and built like one, but on the catalogue's own volume. It never collides
  /// with a twin, which is on the other volume of the same channel.
  ///
  /// Only an install that needs one ever has one: it is created by the
  /// migration alone (`PlainChannels.replacedAmong`), so its existence is what
  /// marks the catalogue channel as replaced for good.
  static NotificationChannel? replacementOf(String channelKey) =>
      _replacementByKey[channelKey];

  /// Every replacement there can be, one per audible catalogue channel. An
  /// install has only those [androidChannelsReplacing] named.
  static final List<NotificationChannel> replacements = List.unmodifiable(
    _replacementByKey.values,
  );

  /// The catalogue channel [channelKey] stands for: itself, or the channel a
  /// twin twins or a replacement replaces. Anything that keys on what an
  /// alert *is* — a tap's destination, its sample, its test id — keys on this.
  static String logicalKeyOf(String channelKey) =>
      _logicalByDerived[channelKey] ?? channelKey;

  /// The channel named [channelKey], catalogue, twin or replacement.
  static NotificationChannel? byKey(String channelKey) => _byKey[channelKey];

  static final Map<String, NotificationChannel> _twinByKey = {
    for (final channel in channels) channel.channelKey!: ?_twinFor(channel),
  };

  static final Map<String, NotificationChannel> _replacementByKey = {
    for (final channel in channels)
      channel.channelKey!: ?_replacementFor(channel),
  };

  static final Map<String, String> _logicalByDerived = {
    for (final MapEntry(:key, :value) in _twinByKey.entries)
      value.channelKey!: key,
    for (final MapEntry(:key, :value) in _replacementByKey.entries)
      value.channelKey!: key,
  };

  static final Map<String, NotificationChannel> _byKey = {
    for (final channel in androidChannels) channel.channelKey!: channel,
    for (final channel in replacements) channel.channelKey!: channel,
  };

  static NotificationChannel? _twinFor(NotificationChannel channel) {
    final key = channel.channelKey;
    if (key == null || AlertVolumeCategory.of(key) == null) return null;
    return switch (PlainChannels.usageOf(channel)) {
      ChannelAudioUsage.alarm => _onVolume(
        channel,
        ChannelAudioUsage.notification,
      ),
      ChannelAudioUsage.notification => _onVolume(
        channel,
        ChannelAudioUsage.alarm,
      ),
      null => null,
    };
  }

  /// Every audible channel, the ones without a volume choice included: an
  /// older build put the mesh's message channel on the wrong volume as
  /// readily as an alert.
  static NotificationChannel? _replacementFor(NotificationChannel channel) {
    if (channel.channelKey == null) return null;
    return switch (PlainChannels.usageOf(channel)) {
      final usage? => _onVolume(channel, usage),
      null => null,
    };
  }

  /// [channel] again on [usage], under `<key><twinSuffix>`: a twin, or a
  /// replacement.
  static NotificationChannel _onVolume(
    NotificationChannel channel,
    ChannelAudioUsage usage,
  ) {
    final alarm = usage == ChannelAudioUsage.alarm;
    return NotificationChannel(
      channelKey: '${channel.channelKey}${twinSuffix(usage)}',
      // Chinese like every other name here: Android shows them as they were
      // created, in whatever language the device is in.
      channelName: '${channel.channelName}・${alarm ? '鬧鐘音量' : '通知音量'}',
      channelDescription: channel.channelDescription,
      channelGroupKey: channel.channelGroupKey,
      channelShowBadge: channel.channelShowBadge,
      importance: channel.importance,
      playSound: true,
      soundSource: channel.soundSource,
      // What `PlainChannels.usageOf` reads to pick the volume.
      defaultRingtoneType: alarm
          ? DefaultRingtoneType.Alarm
          : DefaultRingtoneType.Notification,
      enableVibration: channel.enableVibration,
      vibrationPattern: channel.vibrationPattern,
      enableLights: channel.enableLights,
      ledColor: channel.ledColor,
      ledOnMs: channel.ledOnMs,
      ledOffMs: channel.ledOffMs,
      groupKey: channel.groupKey,
      groupSort: channel.groupSort,
      groupAlertBehavior: channel.groupAlertBehavior,
      icon: channel.icon,
      defaultColor: channel.defaultColor,
      locked: channel.locked,
      onlyAlertOnce: channel.onlyAlertOnce,
      defaultPrivacy: channel.defaultPrivacy,
      criticalAlerts: alarm,
    );
  }

  /// Android channels whose system settings should be reviewed for Do Not
  /// Disturb bypass — the major alerts only. The general EEW channels sound at
  /// Max importance but are not major alerts, so they carry no
  /// `criticalAlerts` and must not appear here either.
  static const Set<String> urgentChannelKeys = {
    'eew_alert-important-v2',
    'eew-important-v2',
    'thunderstorm-important-v2',
    'weather_major-important-v2',
    'evacuation_major-important-v2',
    'tsunami-important-v2',
  };

  /// What [channel] will actually do when it fires.
  ///
  /// Derived from the definition rather than written out beside it, so a
  /// channel whose importance or sound changes cannot end up described by a
  /// sentence that used to be true. Coarse on purpose: the question this
  /// answers is "will I hear this at three in the morning", and the four
  /// outcomes below are the only distinctions that change that answer.
  static NotificationBehaviour behaviourOf(NotificationChannel channel) {
    // Checked before sound and importance because it outranks both: a critical
    // alert sounds at a volume the user does not control, through a silent
    // switch and through Do Not Disturb.
    if (channel.criticalAlerts ?? false) return NotificationBehaviour.overrides;
    if (!(channel.playSound ?? true)) return NotificationBehaviour.silent;
    // High is the threshold at which Android shows a heads-up banner, and the
    // enum is declared in Android's own IMPORTANCE_* order, so comparing
    // indices is comparing the platform constants.
    final importance = channel.importance ?? NotificationImportance.Default;
    return importance.index >= NotificationImportance.High.index
        ? NotificationBehaviour.alerts
        : NotificationBehaviour.sounds;
  }
}

/// The coarse outcome of a channel firing — see
/// [NotificationChannels.behaviourOf].
enum NotificationBehaviour {
  /// Sounds through the silent switch and Do Not Disturb — an iOS critical
  /// alert, or Android's alarm stream at Max importance.
  ///
  /// On iOS this is a promise the channel alone cannot keep: it also needs the
  /// critical-alert grant, which the user can refuse. A caller showing this to
  /// the user should check [NotificationService.criticalAllowed] before
  /// presenting it as fact.
  overrides,

  /// Sound, and a banner over whatever is on screen — **while the phone is
  /// not silenced**.
  ///
  /// That caveat is the whole difference from [overrides] and it is not
  /// cosmetic. awesome maps importance to an iOS interruption level in
  /// `NotificationBuilder.setImportance` — High/Max become `.timeSensitive`
  /// (which iOS honours only because the Runner entitlements carry
  /// `usernotifications.time-sensitive`; without it the level silently drops
  /// to `.active` and a Focus holds the alert), Default becomes `.active` —
  /// and only the `.critical` level a
  /// `criticalAlerts` channel gets bypasses the mute switch. The code that
  /// attaches the sound is otherwise the *same branch* for both, so a channel
  /// in this tier is not missing its sound on a muted phone: the sound is
  /// attached and the OS declines to play it.
  ///
  /// Anything showing this to a user has to say so. Reported once as "震度速報
  /// and 地震報告 have no sound" against a muted phone, and every static check
  /// — the asset, its format, the bundling, the channel definition — came back
  /// clean, because nothing was wrong.
  alerts,

  /// Sound but no banner — it waits in the notification list. Silenced with
  /// the phone, exactly as [alerts] is.
  sounds,

  /// No sound at all.
  silent,
}
