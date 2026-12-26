import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/realtime_source.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_town_levels.dart';
import 'package:flutter/foundation.dart' show listEquals;

/// Raises an EEW payload's reported `max` when the ML model predicts a higher
/// nationwide township maximum before the alert reaches app consumers.
///
/// The reported value remains the minimum, including while the model loads or
/// cannot score a solution. Loading never delays a safety-critical alert; the
/// next fetch incorporates the model result once it is ready.
class EewMlMaxSource extends RealtimeSource<List<Eew>> {
  EewMlMaxSource(this._source, this._model);

  final RealtimeSource<List<Eew>> _source;
  final MlIntensityEstimator _model;

  @override
  Future<Result<List<Eew>>> fetch() async {
    final result = await _source.fetch();
    final alerts = result.valueOrNull;
    if (alerts == null || !alerts.any((alert) => !alert.isCancelled)) {
      return result;
    }
    if (!_model.ready) {
      unawaited(_model.prepare());
      return result;
    }
    return switch (result) {
      Ok(:final value, :final stale) => Ok(
        await Future.wait(value.map(_withMlMaximum)),
        stale: stale,
      ),
      Err(:final failure) => Err(failure),
    };
  }

  Future<Eew> _withMlMaximum(Eew alert) async {
    if (alert.isCancelled) return alert;
    final levels = await _model.townLevels(alert.info);
    final paintedMax = levels == null ? null : highestPaintedLevel(levels);
    if (paintedMax == null || paintedMax <= alert.info.max) return alert;
    return alert.copyWith(info: alert.info.copyWith(max: paintedMax));
  }

  @override
  DateTime? timestampOf(List<Eew> value) => _source.timestampOf(value);

  @override
  bool sameData(List<Eew>? a, List<Eew>? b) => listEquals(a, b);

  @override
  bool get servingFallback => _source.servingFallback;

  @override
  bool isIgnorableFailure(Failure failure) =>
      _source.isIgnorableFailure(failure);

  @override
  void pause() => _source.pause();

  @override
  void resume() => _source.resume();

  @override
  void networkChanged() => _source.networkChanged();

  @override
  void dispose() => _source.dispose();
}
