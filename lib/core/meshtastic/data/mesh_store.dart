/// SQLite storage for the mesh: the conversation log and the radio's
/// utilization history.
///
/// **Not the HTTP cache database.** That one lives in the platform *cache*
/// directory, which the OS may purge whenever it wants space — correct for
/// re-fetchable bytes, wrong for a conversation. Mesh data is the opposite: it
/// exists precisely because it cannot be fetched again. So this opens its own
/// file in the application-support directory.
///
/// SQLite rather than the settings list the log used to be: settings is a
/// read-whole-file/write-whole-file key-value store, so every incoming message
/// re-serialised the entire log, the whole thing lived in memory, and asking
/// for "this channel, newest 50" meant filtering in Dart. Here that is an
/// indexed query, retention is one `DELETE`, and duplicate suppression is a
/// unique index instead of a linear scan.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/meshtastic/data/mesh_store_records.dart';
import 'package:dpip/core/meshtastic/data/mesh_store_schema.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:sqlite_async/sqlite_async.dart';

export 'package:dpip/core/meshtastic/data/mesh_store_records.dart';

class MeshStore {
  MeshStore(this._db, {DateTime Function()? now})
    : _now = now ?? (() => AppTime.utc.toLocal());

  static const String _messages = MeshStoreSchema.messages;
  static const String _nodes = MeshStoreSchema.nodes;
  static const String _metrics = MeshStoreSchema.metrics;
  static const String _channels = MeshStoreSchema.channels;
  static const String _nodeMetrics = MeshStoreSchema.nodeMetrics;
  static const String _reads = MeshStoreSchema.reads;

  /// How long the conversation log is kept. Generous because the whole point
  /// of the mesh is the times you cannot reach anything else; SQLite makes the
  /// size a non-issue where the old settings blob did not.
  static const Duration messageRetention = Duration(days: 30);

  /// How long utilization samples are kept — what the chart plots.
  static const Duration metricRetention = Duration(hours: 24);

  final SqliteDatabase _db;
  final DateTime Function() _now;

  /// Creates the tables and adds missing columns — see
  /// [MeshStoreSchema.createSchema].
  static Future<void> createSchema(SqliteDatabase db) =>
      MeshStoreSchema.createSchema(db);

  /// Appends [message], ignoring one the log already holds. Returns whether it
  /// was new — the caller uses that to decide whether to notify or re-render.
  ///
  /// `RETURNING` answers "did this insert land" the way sqflite's
  /// insert-with-ignore rowid once did: the unique identity index suppresses
  /// reconnect replays, and a suppressed insert contributes no returning row.
  Future<bool> addMessage(MeshStoredMessage message) async {
    try {
      final result = await _db.execute(
        'INSERT OR IGNORE INTO $_messages '
        '(ts, received_at, node, channel, text, outgoing, binary) '
        'VALUES (?, ?, ?, ?, ?, ?, ?) RETURNING id',
        [
          message.timestamp.millisecondsSinceEpoch,
          _now().millisecondsSinceEpoch,
          message.from,
          message.channel,
          message.text,
          message.outgoing ? 1 : 0,
          message.binary ? 1 : 0,
        ],
      );
      return result.isNotEmpty;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store addMessage');
      return false;
    }
  }

  /// The newest [limit] messages, newest first; [channel] narrows to one
  /// conversation.
  Future<List<MeshStoredMessage>> messages({
    int? channel,
    int limit = 200,
  }) async {
    try {
      final rows = channel == null
          ? await _db.getAll(
              'SELECT id, ts, received_at, node, channel, text, outgoing, binary '
              'FROM $_messages '
              // Arrival order, falling back to the radio's stamp for rows
              // written before the column existed. Ranking incoming (radio
              // clock) and outgoing (our clock) rows together by `ts` put a
              // reply above the message it answered — visible only after a
              // restart, because live inserts land in arrival order anyway.
              'ORDER BY COALESCE(received_at, ts) DESC, id DESC LIMIT ?',
              [limit],
            )
          : await _db.getAll(
              'SELECT id, ts, received_at, node, channel, text, outgoing, binary '
              'FROM $_messages WHERE channel = ? '
              'ORDER BY COALESCE(received_at, ts) DESC, id DESC LIMIT ?',
              [channel, limit],
            );
      return [for (final row in rows) _readMessage(row)];
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store messages');
      return const [];
    }
  }

  /// Channel → when the user last read it (ms). Missing = never read.
  Future<Map<int, int>> readLastReads() async {
    try {
      final rows = await _db.getAll('SELECT channel, last_read FROM $_reads');
      return {
        for (final row in rows)
          row['channel']! as int: row['last_read']! as int,
      };
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store readLastReads');
      return const {};
    }
  }

  /// Marks [channel] read up to [ts] (ms).
  Future<void> writeLastRead(int channel, int ts) async {
    try {
      await _db.execute(
        'INSERT OR REPLACE INTO $_reads (channel, last_read) VALUES (?, ?)',
        [channel, ts],
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store writeLastRead');
    }
  }

  /// How many *received* messages each channel holds newer than its read
  /// position. Own sends never count — the user has read what they typed.
  ///
  /// Counted in SQL against the [_reads] table directly: thirty days of a
  /// busy mesh is tens of thousands of rows, and pulling them into Dart to
  /// compare timestamps would be a page-open cost for two integers a channel.
  Future<Map<int, int>> unreadCounts() async {
    try {
      final rows = await _db.getAll(
        'SELECT m.channel AS channel, COUNT(*) AS n '
        'FROM $_messages m '
        'LEFT JOIN $_reads r ON r.channel = m.channel '
        'WHERE m.outgoing = 0 AND m.ts > COALESCE(r.last_read, 0) '
        'GROUP BY m.channel',
      );
      return {for (final row in rows) row['channel']! as int: row['n']! as int};
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store unreadCounts');
      return const {};
    }
  }

  /// Newest received-message timestamp per channel — what a read position
  /// advances to when a conversation is opened.
  Future<Map<int, int>> newestIncomingTsByChannel() async {
    try {
      final rows = await _db.getAll(
        'SELECT channel, MAX(ts) AS ts FROM $_messages '
        'WHERE outgoing = 0 GROUP BY channel',
      );
      return {
        for (final row in rows) row['channel']! as int: row['ts']! as int,
      };
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store newestIncomingTsByChannel');
      return const {};
    }
  }

  /// How many messages each channel holds — what the channel picker badges.
  Future<Map<int, int>> messageCountsByChannel() async {
    try {
      final rows = await _db.getAll(
        'SELECT channel, COUNT(*) AS n FROM $_messages GROUP BY channel',
      );
      return {
        for (final row in rows) (row['channel']! as int): (row['n']! as int),
      };
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store counts');
      return const {};
    }
  }

  Future<void> clearMessages() async {
    try {
      // The read cursors go with the messages, in one transaction. Left
      // behind, they point past a log that no longer exists — so the first
      // message to arrive after a clear lands *below* a cursor that outlived
      // its conversation and is counted as already read.
      await _db.writeTransaction((tx) async {
        await tx.execute('DELETE FROM $_messages');
        await tx.execute('DELETE FROM $_reads');
      });
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store clearMessages');
    }
  }

  /// Records a utilization sample, keyed by the moment the radio reported it
  /// so the same telemetry can't be stored twice.
  Future<void> addMetric(MeshMetricSample sample) async {
    try {
      await _db.execute(
        'INSERT OR REPLACE INTO $_metrics '
        '(ts, channel_util, air_util, battery, voltage, nodes_total, '
        'nodes_online, rx_packets, tx_packets, ls_rx, ls_rx_bad, ls_tx, '
        'ls_rx_dupe, ls_tx_relay, ls_tx_relay_cancel, heap_free) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          sample.at.millisecondsSinceEpoch,
          sample.channelUtilization,
          sample.airUtilTx,
          sample.batteryPercent,
          sample.voltage,
          sample.nodesTotal,
          sample.nodesOnline,
          sample.rxPackets,
          sample.txPackets,
          sample.lsRx,
          sample.lsRxBad,
          sample.lsTx,
          sample.lsRxDupe,
          sample.lsTxRelay,
          sample.lsTxRelayCancel,
          sample.heapFree,
        ],
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store addMetric');
    }
  }

  /// The start of [window] for [table] — from now, or from the newest row when
  /// that is older, so a clock that jumped forward cannot age out data that is
  /// not old. See the cutoff in [prune].
  Future<int> _windowStart(String table, Duration window, DateTime now) async {
    final nowMs = now.millisecondsSinceEpoch;
    try {
      final row = await _db.get('SELECT MAX(ts) AS newest FROM $table');
      final newest = (row['newest'] as num?)?.toInt();
      final anchor = newest != null && newest < nowMs ? newest : nowMs;
      return anchor - window.inMilliseconds;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store window start');
      return nowMs - window.inMilliseconds;
    }
  }

  /// Utilization samples inside [metricRetention], oldest first — chart order.
  Future<List<MeshMetricSample>> metrics() async {
    try {
      final since = await _windowStart(_metrics, metricRetention, _now());
      final rows = await _db.getAll(
        'SELECT ts, channel_util, air_util, battery, voltage, nodes_total, '
        'nodes_online, rx_packets, tx_packets, ls_rx, ls_rx_bad, ls_tx, '
        'ls_rx_dupe, ls_tx_relay, ls_tx_relay_cancel, heap_free '
        'FROM $_metrics WHERE ts >= ? ORDER BY ts ASC',
        [since],
      );
      return [
        for (final row in rows)
          MeshMetricSample(
            at: DateTime.fromMillisecondsSinceEpoch(row['ts']! as int),
            channelUtilization: (row['channel_util'] as num?)?.toDouble(),
            airUtilTx: (row['air_util'] as num?)?.toDouble(),
            batteryPercent: (row['battery'] as num?)?.toInt(),
            voltage: (row['voltage'] as num?)?.toDouble(),
            nodesTotal: (row['nodes_total'] as num?)?.toInt(),
            nodesOnline: (row['nodes_online'] as num?)?.toInt(),
            rxPackets: (row['rx_packets'] as num?)?.toInt(),
            txPackets: (row['tx_packets'] as num?)?.toInt(),
            lsRx: (row['ls_rx'] as num?)?.toInt(),
            lsRxBad: (row['ls_rx_bad'] as num?)?.toInt(),
            lsTx: (row['ls_tx'] as num?)?.toInt(),
            lsRxDupe: (row['ls_rx_dupe'] as num?)?.toInt(),
            lsTxRelay: (row['ls_tx_relay'] as num?)?.toInt(),
            lsTxRelayCancel: (row['ls_tx_relay_cancel'] as num?)?.toInt(),
            heapFree: (row['heap_free'] as num?)?.toInt(),
          ),
      ];
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store metrics');
      return const [];
    }
  }

  /// Appends readings for neighbouring nodes, as one transaction.
  ///
  /// Batched because a telemetry burst arrives twenty nodes at a time and a
  /// write each would be twenty commits.
  Future<void> addNodeMetrics(List<MeshNodeMetricSample> samples) async {
    if (samples.isEmpty) return;
    try {
      await _db.writeTransaction((tx) async {
        for (final sample in samples) {
          await tx.execute(
            'INSERT OR REPLACE INTO $_nodeMetrics '
            '(ts, node, battery, voltage, snr) VALUES (?, ?, ?, ?, ?)',
            [
              sample.at.millisecondsSinceEpoch,
              sample.node,
              sample.battery,
              sample.voltage,
              sample.snr,
            ],
          );
        }
      });
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store addNodeMetrics');
    }
  }

  /// Node readings inside [metricRetention], oldest first. [node] narrows to
  /// one neighbour.
  Future<List<MeshNodeMetricSample>> nodeMetrics({int? node}) async {
    try {
      final since = await _windowStart(_nodeMetrics, metricRetention, _now());
      final rows = node == null
          ? await _db.getAll(
              'SELECT ts, node, battery, voltage, snr FROM $_nodeMetrics '
              'WHERE ts >= ? ORDER BY ts ASC',
              [since],
            )
          : await _db.getAll(
              'SELECT ts, node, battery, voltage, snr FROM $_nodeMetrics '
              'WHERE ts >= ? AND node = ? ORDER BY ts ASC',
              [since, node],
            );
      return [
        for (final row in rows)
          MeshNodeMetricSample(
            at: DateTime.fromMillisecondsSinceEpoch(row['ts']! as int),
            node: row['node']! as int,
            battery: (row['battery'] as num?)?.toInt(),
            voltage: (row['voltage'] as num?)?.toDouble(),
            snr: (row['snr'] as num?)?.toDouble(),
          ),
      ];
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store nodeMetrics');
      return const [];
    }
  }

  /// Drops anything past its retention window. Cheap enough to run on every
  /// app start; there is no schedule to get wrong.
  Future<void> prune() async {
    try {
      final now = _now();
      // On `received_at`, never on `ts` — see [MeshStoreSchema]. A row with no
      // arrival time survives: it predates the column, and its true age is
      // unknowable.
      await _db.execute(
        'DELETE FROM $_messages '
        'WHERE received_at IS NOT NULL AND received_at < ?',
        [now.subtract(messageRetention).millisecondsSinceEpoch],
      );
      // Rows written before the channel-hash guard existed can carry a hash
      // (242, 92, …) where an index belongs; they synthesise phantom "CH242"
      // conversations in the picker. The guard stops new ones — this clears
      // the legacy ones. Slot indices are 0–7, fixed by the firmware.
      await _db.execute(
        'DELETE FROM $_messages WHERE channel > 7 OR channel < 0',
      );
      // The same shape guard on the read cursors, which are keyed by the same
      // channel number and had no prune path at all.
      await _db.execute('DELETE FROM $_reads WHERE channel > 7 OR channel < 0');
      // Measured from the newest row when that is *older* than now, not from
      // now alone.
      //
      // `ServerClock` is monotonic only between syncs: the first successful
      // one steps the clock by the device's whole error. Rows written before
      // the step carry device time, and a cutoff taken purely from the stepped
      // clock can land after every one of them — deleting a day of telemetry
      // including the sample from a minute ago. Anchoring to the data bounds
      // a forward step to one window's worth.
      //
      // The cost, accepted deliberately: while the radio is away the newest
      // row stops advancing, so the last window's samples are kept rather than
      // aged out. That is a ceiling, not growth — nothing new arrives to
      // accumulate — and every chart windows from *now* regardless, so a stale
      // day is never drawn as current.
      final metricCutoff = await _windowStart(_metrics, metricRetention, now);
      await _db.execute('DELETE FROM $_metrics WHERE ts < ?', [metricCutoff]);
      await _db.execute('DELETE FROM $_nodeMetrics WHERE ts < ?', [
        await _windowStart(_nodeMetrics, metricRetention, now),
      ]);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mesh store prune');
    }
  }

  MeshStoredMessage _readMessage(Map<String, Object?> row) => MeshStoredMessage(
    from: row['node']! as int,
    channel: row['channel']! as int,
    text: row['text']! as String,
    timestamp: DateTime.fromMillisecondsSinceEpoch(row['ts']! as int),
    outgoing: (row['outgoing']! as int) == 1,
    // Not `!`: the column post-dates the table, so a row written before the
    // ALTER has NULL here and reads as text.
    binary: (row['binary'] as int?) == 1,
  );

  /// Channel index → name, for every named channel the radio has reported.
  ///
  /// Only named channels are stored: an unnamed slot has nothing to remember,
  /// and keeping a row for it would let a stale blank outrank a name that
  /// arrives later.
  Future<Map<int, String>> readChannels() async {
    try {
      final rows = await _db.getAll('SELECT idx, name FROM $_channels');
      return {
        for (final row in rows) row['idx']! as int: row['name']! as String,
      };
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading mesh channels');
      return const {};
    }
  }

  /// Replaces the remembered channel names.
  ///
  /// Whole-table, like [writeNodes]: the radio always reports every slot, so a
  /// merge would keep the name of a channel the user has since deleted.
  Future<void> writeChannels(Map<int, String> names) async {
    try {
      await _db.writeTransaction((tx) async {
        await tx.execute('DELETE FROM $_channels');
        for (final entry in names.entries) {
          if (entry.value.isEmpty) continue;
          await tx.execute('INSERT INTO $_channels (idx, name) VALUES (?, ?)', [
            entry.key,
            entry.value,
          ]);
        }
      });
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'writing mesh channels');
    }
  }

  /// Every stored node, most recently heard first.
  ///
  /// [limit] is the caller's cap, not the table's — the store keeps whatever
  /// was written and the node table's owner decides how much of it it wants.
  /// The default is generous rather than meaningful; a caller that cares
  /// passes its own.
  Future<List<Map<String, Object?>>> readNodes({int limit = 5000}) async {
    try {
      final rows = await _db.getAll(
        'SELECT num, name, battery, last_heard, latitude, longitude, snr, '
        'via_mqtt, hops_away FROM $_nodes ORDER BY last_heard DESC LIMIT ?',
        [limit],
      );
      return [for (final row in rows) Map<String, Object?>.of(row)];
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading mesh nodes');
      return const [];
    }
  }

  /// Replaces the stored node table.
  ///
  /// A whole-table swap rather than per-row upserts: the caller already holds
  /// the authoritative set in memory, the write is debounced, and 250 rows in
  /// one transaction is cheaper than reconciling deletions.
  Future<void> writeNodes(List<Map<String, Object?>> rows) async {
    try {
      await _db.writeTransaction((tx) async {
        await tx.execute('DELETE FROM $_nodes');
        for (final row in rows) {
          await tx.execute(
            'INSERT INTO $_nodes (num, name, battery, last_heard, latitude, '
            'longitude, snr, via_mqtt, hops_away) '
            'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [
              row['num'],
              row['name'],
              row['battery'],
              row['last_heard'],
              row['latitude'],
              row['longitude'],
              row['snr'],
              row['via_mqtt'],
              row['hops_away'],
            ],
          );
        }
      });
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'writing mesh nodes');
    }
  }
}
