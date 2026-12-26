import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/device/device_info.dart';
import 'package:dpip/core/platform/device/render_tier.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:weather_sky/weather_sky.dart';

/// What the app gives the weather sky: the calibrated clock, the log, and
/// whether the device is on the low render tier.
const SkyHost weatherSkyHost = SkyHost(
  utcNow: _utcNow,
  reportError: Log.handle,
  isLowEndDevice: _isLowEndDevice,
);

DateTime _utcNow() => AppTime.utc;

Future<bool> _isLowEndDevice() async =>
    renderTierFor(await DeviceInfoService.load()) == RenderTier.low;
