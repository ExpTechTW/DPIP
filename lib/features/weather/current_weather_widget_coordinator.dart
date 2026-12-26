import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/weather/solar_time.dart';
import 'package:dpip/features/weather/data/current_weather_widget_publisher.dart';
import 'package:dpip/features/weather/domain/home_widget/current_weather_widget_snapshot.dart';
import 'package:dpip/features/weather/domain/home_widget/current_weather_widget_sync.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';

typedef CurrentWeatherWidgetTime = ({
  DateTime calibratedNow,
  Duration calibratedTimeOffset,
});

CurrentWeatherWidgetTime _appTime() => (
  calibratedNow: AppTime.utc,
  calibratedTimeOffset: AppTime.calibratedTimeOffset,
);

bool _isAppTimeSynced() => AppTime.isSynced;

Future<void> _syncAppTime() => AppTime.sync();

final class CurrentWeatherWidgetCoordinator
    implements CurrentWeatherWidgetSync {
  CurrentWeatherWidgetCoordinator(
    RegionStore regions,
    TownDirectory directory,
    CurrentWeatherWidgetPublisher publisher, {
    CurrentWeatherWidgetTime Function() time = _appTime,
    bool Function() isTimeSynced = _isAppTimeSynced,
    Future<void> Function() syncTime = _syncAppTime,
  }) : this._withTime(
         regions,
         directory,
         publisher,
         time,
         isTimeSynced,
         syncTime,
       );

  CurrentWeatherWidgetCoordinator._withTime(
    this._regions,
    this._directory,
    this._publisher,
    this._time,
    this._isTimeSynced,
    this._syncTime,
  );

  final RegionStore _regions;
  final TownDirectory _directory;
  final CurrentWeatherWidgetPublisher _publisher;
  final CurrentWeatherWidgetTime Function() _time;
  final bool Function() _isTimeSynced;
  final Future<void> Function() _syncTime;
  int _clearGeneration = 0;

  @override
  Future<bool> publish({
    required String regionCode,
    required WeatherRealtime weather,
    bool Function()? isCurrent,
  }) async {
    final sourceIdentifier = _sourceFor(regionCode);
    if (sourceIdentifier == null) return false;

    final town = _directory.byCode(regionCode);

    if (town == null) {
      return false;
    }

    if (!_isTimeSynced()) {
      final clearGeneration = _clearGeneration;
      var invalidated = false;
      void trackSelection() {
        invalidated |= _sourceFor(regionCode) != sourceIdentifier;
      }

      // Remember every transition while calibrating, including a switch
      // away from and back to the same town or widget target.
      _regions.addListener(trackSelection);
      try {
        await _syncTime();
      } finally {
        _regions.removeListener(trackSelection);
      }
      if (invalidated ||
          clearGeneration != _clearGeneration ||
          !_isTimeSynced()) {
        return false;
      }
    }

    // Home may have been disposed, suspended or superseded during sync
    // without a RegionStore change. Never spend that publication ticket.
    if (isCurrent != null && !isCurrent()) return false;

    // Both values are sampled only after the first successful sync, so schema
    // v4 never encodes unsynchronized device time as calibrated time.
    final time = _time();
    final now = time.calibratedNow;
    // Both native readers order observations by API Unix seconds. Never let
    // a milliseconds value or a future reading become a durable high-water mark.
    if (weather.time <= 0 ||
        weather.time > now.millisecondsSinceEpoch ~/ 1000 + 120) {
      return false;
    }

    final isNight = isNightAt(now, latitude: town.lat, longitude: town.lng);

    final nextTransition = nextDayNightTransitionAt(
      now,
      latitude: town.lat,
      longitude: town.lng,
    );

    final snapshot = createCurrentWeatherWidgetSnapshot(
      sourceIdentifier: sourceIdentifier,
      regionCode: regionCode,
      regionName: town.townName,
      weather: weather,
      isNight: isNight,
      nextDayNightTransitionTime: nextTransition.millisecondsSinceEpoch ~/ 1000,
      calibratedTimeOffsetMilliseconds:
          time.calibratedTimeOffset.inMilliseconds,
    );

    return (await _publisher.publish(snapshot)).isOk;
  }

  String? _sourceFor(String regionCode) => switch (_regions.selected) {
    CurrentArea(:final code) when code == regionCode => 'current-location',
    SavedArea(:final code) when code == regionCode => 'region:$code',
    _ => null,
  };

  @override
  Future<void> clear() async {
    _clearGeneration += 1;
    await _publisher.clear();
  }
}
