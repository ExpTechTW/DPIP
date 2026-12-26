/// The `meshtastic_flutter` package's own log, carried into the app's.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:logging/logging.dart' as logging;

/// Bridges the package's `package:logging` records into [Log], so its
/// per-step BLE telemetry (connect, service discovery, config download,
/// packet TX/RX) shows up in the app log.
///
/// Records below INFO are dropped: the package logs every raw `FromRadio`
/// protobuf dump (and every `/settings/*.proto` file header) at FINE — with the
/// config download reading ~20 packets in 1.5 s that floods the log with
/// near-identical blocks. INFO keeps one line per node/config step.
///
/// Two repeat-suppressions on top: identical consecutive records collapse
/// to `(×N)` (the config download emits `Received Config`/`ModuleConfig`
/// once per packet), and the per-advertisement scan lines are dropped
/// because `MeshtasticClientImpl` logs the same discovery once.
class MeshtasticLogBridge {
  bool _installed = false;
  String? _lastMessage;
  int _lastCount = 0;

  /// Starts the bridge; a second call does nothing.
  void install() {
    if (_installed) return;
    _installed = true;
    logging.Logger.root.level = logging.Level.INFO;
    logging.Logger.root.onRecord.listen(_handle);
  }

  void _handle(logging.LogRecord record) {
    final text = record.message;
    if (text.startsWith('Found Meshtastic device:') ||
        text.startsWith('Scanning for Meshtastic devices')) {
      return; // covered by the client impl's `meshtastic scan: found/starting`
    }
    final message = '[meshtastic] ${record.loggerName}: $text';
    if (message == _lastMessage) {
      _lastCount++;
      return;
    }
    if (_lastCount > 1) {
      Log.info('$_lastMessage (×$_lastCount)');
    }
    _lastMessage = message;
    _lastCount = 1;
    switch (record.level) {
      case >= logging.Level.SEVERE:
        Log.error(message);
      case >= logging.Level.WARNING:
        Log.warning(message);
      default:
        Log.info(message);
    }
  }
}
