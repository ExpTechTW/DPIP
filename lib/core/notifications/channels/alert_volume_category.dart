/// The alert categories whose volume an Android user chooses.
///
/// Android fixes a notification channel's audio usage — the alarm volume or
/// the notification volume — when the channel is created, and neither the app
/// nor the user can change it afterwards. So a choice of volume is a choice of
/// channel: every channel listed here has a twin on the other volume
/// (`NotificationChannels.volumeTwins`), and the choice decides which of the
/// two an alert is posted to.
library;

/// One category of alerts that share a volume choice: one per row of the
/// notification settings page, in that page's order, and only the rows whose
/// alerts make a sound.
///
/// The names follow the page's own categories one for one, so the page maps
/// its rows here with a switch the compiler checks.
enum AlertVolumeCategory {
  /// 緊急地震速報 and 地震速報, the major and the general one of each.
  eew({
    'eew_alert-important-v2',
    'eew_alert-general-v2',
    'eew-important-v2',
    'eew-general-v2',
  }),

  /// 強震監視器.
  monitor({'eq-v2'}),

  /// 地震報告.
  report({'report-general-v2'}),

  /// 震度速報.
  intensity({'int_report-general-v2'}),

  /// 山區暴雨 (major) and 雷雨即時訊息 (general).
  thunderstorm({'thunderstorm-important-v2', 'thunderstorm-general-v2'}),

  /// 天氣警特報, the red-level one and the rest.
  weatherAdvisory({'weather_major-important-v2', 'weather_minor-general-v2'}),

  /// 防災資訊, the warnings and the information.
  evacuation({'evacuation_major-important-v2', 'evacuation_minor-general-v2'}),

  /// 海嘯資訊, the warning and the bulletin.
  tsunami({'tsunami-important-v2', 'tsunami-general-v2'}),

  /// 公告.
  announcement({'announcement-general-v2'});

  const AlertVolumeCategory(this.channelKeys);

  /// The catalogue channels this category's choice moves — the ones with a
  /// sound. A silent channel has no volume to choose, so `*-silent-v2` and
  /// `*-silence-v2` are left out; so are the mesh channels, which the app
  /// raises itself and which are not alerts.
  final Set<String> channelKeys;

  /// The category [channelKey] belongs to, or null for a channel without a
  /// volume choice. Takes catalogue keys, not their twins.
  static AlertVolumeCategory? of(String channelKey) {
    for (final category in values) {
      if (category.channelKeys.contains(channelKey)) return category;
    }
    return null;
  }
}
