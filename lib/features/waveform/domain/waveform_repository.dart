/// Station waveform repository contract.
library;

import 'dart:typed_data';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';

/// What following stations reports, in order.
sealed class WaveformEvent {
  const WaveformEvent();
}

/// A connection attempt is starting.
final class WaveformConnecting extends WaveformEvent {
  const WaveformConnecting();
}

/// The connection is up. It says nothing about the stations, which may not be
/// sending.
final class WaveformConnected extends WaveformEvent {
  const WaveformConnected();
}

/// Evenly spaced samples of [station], the first taken at [start].
final class WaveformSamples extends WaveformEvent {
  const WaveformSamples({
    required this.station,
    required this.start,
    required this.sampleRate,
    required this.values,
  });

  final WaveformStation station;
  final DateTime start;

  /// Samples per second.
  final double sampleRate;

  /// Ground velocity in µm/s.
  final Float64List values;
}

/// The connection ended. Another attempt follows by itself.
final class WaveformDisconnected extends WaveformEvent {
  const WaveformDisconnected();
}

/// The stations sending waveforms, and their live samples.
abstract interface class WaveformRepository {
  /// The stations around Taiwan with data right now, the quickest networks'
  /// first; an empty list when there are none.
  Future<Result<List<WaveformStation>>> stations();

  /// Follows [stations], each beginning with what the server still has since
  /// [since], which is asked for each again at every connection attempt.
  ///
  /// Listening opens one connection for all of them and cancelling closes it.
  /// The stream does not end or fail by itself.
  Stream<WaveformEvent> follow(
    List<WaveformStation> stations, {
    required DateTime Function(WaveformStation station) since,
  });
}
