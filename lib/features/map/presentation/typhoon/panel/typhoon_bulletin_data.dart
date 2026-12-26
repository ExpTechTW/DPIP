/// What the typhoon sheet's bulletin says about the focused storm: its names
/// and serial, and its latest figures from whichever feed carries it.
library;

import 'package:dpip/features/typhoon/domain/compass_direction.dart';
import 'package:dpip/features/typhoon/domain/cyclone_identity.dart';
import 'package:dpip/features/typhoon/domain/storm_circle.dart';
import 'package:dpip/features/typhoon/domain/typhoon_cyclone.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';

/// One storm's identity and latest figures; a figure the feed left out is null.
class TyphoonBulletinData {
  const TyphoonBulletinData._({
    this.name,
    this.cwaName,
    this.tyNo,
    this.tdNo,
    this.latitude,
    this.longitude,
    this.wind,
    this.gust,
    this.pressure,
    this.speed,
    this.direction,
    this.c15,
    this.c25,
  });

  /// Reads the storm from its [track], or from its index [summary] when there
  /// is no track. Give only one of them: the fields of two storms must not mix.
  factory TyphoonBulletinData.from({
    TyphoonTrack? track,
    TyphoonCyclone? summary,
  }) {
    final fix = track != null && track.analysis.isNotEmpty
        ? track.analysis.last
        : null;
    final now = track?.now;
    return TyphoonBulletinData._(
      name: track?.name ?? summary?.name,
      cwaName: track?.cwaName ?? summary?.cwaName,
      tyNo: track?.tyNo ?? summary?.tyNo,
      tdNo: track?.tdNo ?? summary?.tdNo,
      latitude: fix?.latitude ?? summary?.latitude,
      longitude: fix?.longitude ?? summary?.longitude,
      wind: fix?.wind ?? summary?.wind,
      gust: fix?.gust ?? summary?.gust,
      pressure: fix?.pressure ?? summary?.pressure,
      speed: now?.speed ?? summary?.speed,
      direction: now?.direction ?? summary?.direction,
      c15: now?.c15,
      c25: now?.c25,
    );
  }

  final String? name;
  final String? cwaName;
  final String? tyNo;
  final String? tdNo;

  final double? latitude;
  final double? longitude;

  /// Sustained wind and gust (m/s).
  final double? wind;
  final double? gust;

  /// Central pressure (hPa).
  final double? pressure;

  /// Translation speed (km/hr).
  final double? speed;

  /// Translation heading code (e.g. `WNW`).
  final String? direction;

  /// The level-7 and level-10 storm circles.
  final StormCircle? c15;
  final StormCircle? c25;
}

/// The label of a heading [code]: CWA's Chinese or English word for a compass
/// code, any other text as it came.
String? typhoonDirectionLabel(String? code, {required bool useZh}) {
  final compass = compassDirection(code);
  return compass == null ? code : (useZh ? compass.zh : compass.en);
}

/// Formats the sheet hero / picker title for one cyclone.
String cycloneSheetTitle(
  AppLocalizations l10n, {
  String? name,
  String? cwaName,
  String? tyNo,
  String? tdNo,
}) {
  final spec = cycloneTitleSpec(
    name: name,
    cwaName: cwaName,
    tyNo: tyNo,
    tdNo: tdNo,
  );
  if (spec.isTyphoon && spec.number != null && spec.displayName != null) {
    return l10n.typhoonPickerNamed(spec.number!, spec.displayName!);
  }
  if (spec.number != null) {
    return l10n.typhoonPickerTd(spec.number!);
  }
  return spec.displayName ?? l10n.typhoonIntensityTd;
}
