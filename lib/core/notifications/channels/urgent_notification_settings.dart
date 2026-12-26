/// Reads Android Do Not Disturb bypass status for DPIP's urgent notification
/// channels and opens their system settings.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:flutter/services.dart';

enum UrgentNotificationChannelState {
  missing,
  doesNotBypass,
  bypasses,
  unavailable,
}

class UrgentNotificationChannelStatus {
  const UrgentNotificationChannelStatus({
    required this.requestedId,
    required this.channelId,
    required this.name,
    required this.state,
  });

  final String requestedId;
  final String? channelId;
  final String? name;
  final UrgentNotificationChannelState state;
}

class UrgentNotificationStatus {
  const UrgentNotificationStatus({
    required this.channelSettingsSupported,
    required this.channels,
  });

  final bool channelSettingsSupported;
  final List<UrgentNotificationChannelStatus> channels;

  bool get allBypass =>
      channels.isNotEmpty &&
      channels.every(
        (channel) => channel.state == UrgentNotificationChannelState.bypasses,
      );
}

class UrgentNotificationSettings {
  /// [postsTo] names the channel each urgent alert is really posted to — its
  /// volume twin when the user chose the twin's volume (`AlertVolumes`) — so
  /// that the channel checked for Do Not Disturb, and opened to change it, is
  /// the one the alert will ring on. Without it, the catalogue's own.
  UrgentNotificationSettings([
    MethodChannel? channel,
    String Function(String channelKey)? postsTo,
  ]) : _channel =
           channel ??
           const MethodChannel('com.exptech.dpip/permission_settings'),
       _postsTo = postsTo;

  final MethodChannel _channel;
  final String Function(String channelKey)? _postsTo;

  Future<UrgentNotificationStatus> status() async {
    final postsTo = _postsTo;
    final keys = [
      for (final key in NotificationChannels.urgentChannelKeys)
        postsTo == null ? key : postsTo(key),
    ];
    try {
      final response = await _channel.invokeMapMethod<String, Object?>(
        'urgentNotificationChannelStatus',
        {'channelIds': keys},
      );
      final rawChannels = response?['channels'];
      final channels = rawChannels is Map<Object?, Object?>
          ? rawChannels
          : null;
      return UrgentNotificationStatus(
        channelSettingsSupported: response?['supportsChannelSettings'] == true,
        channels: [for (final key in keys) _parse(key, channels?[key])],
      );
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'urgent notification channel status');
      return _unavailable(keys);
    } on MissingPluginException {
      return _unavailable(keys);
    }
  }

  Future<String> openChannelSettings(String channelId) async {
    try {
      return await _channel.invokeMethod<String>(
            'openNotificationChannelSettings',
            {'channelId': channelId},
          ) ??
          'none';
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'urgent notification channel settings');
      return 'none';
    } on MissingPluginException {
      return 'none';
    }
  }

  UrgentNotificationChannelStatus _parse(String key, Object? value) {
    if (value == null) {
      return UrgentNotificationChannelStatus(
        requestedId: key,
        channelId: null,
        name: null,
        state: UrgentNotificationChannelState.missing,
      );
    }
    if (value is! Map<Object?, Object?>) return _unavailableChannel(key);
    final id = value['id'];
    final name = value['name'];
    final bypasses = value['bypassesDnd'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        bypasses is! bool) {
      return _unavailableChannel(key);
    }
    return UrgentNotificationChannelStatus(
      requestedId: key,
      channelId: id,
      name: name,
      state: bypasses
          ? UrgentNotificationChannelState.bypasses
          : UrgentNotificationChannelState.doesNotBypass,
    );
  }

  UrgentNotificationStatus _unavailable(List<String> keys) =>
      UrgentNotificationStatus(
        channelSettingsSupported: false,
        channels: [for (final key in keys) _unavailableChannel(key)],
      );

  UrgentNotificationChannelStatus _unavailableChannel(String key) =>
      UrgentNotificationChannelStatus(
        requestedId: key,
        channelId: null,
        name: null,
        state: UrgentNotificationChannelState.unavailable,
      );
}
