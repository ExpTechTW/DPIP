/// The tables of the mesh database: their names, how they are created, and the
/// columns that were added after a table shipped.
library;

import 'package:sqlite_async/sqlite_async.dart';

/// Table names and schema of `MeshStore`.
abstract final class MeshStoreSchema {
  static const String messages = 'mesh_messages';
  static const String nodes = 'mesh_nodes';
  static const String metrics = 'mesh_metrics';
  static const String channels = 'mesh_channels';
  static const String nodeMetrics = 'mesh_node_metrics';
  static const String reads = 'mesh_reads';

  static Future<void> createSchema(SqliteDatabase db) async {
    // This re-runs on every launch (the IF NOT EXISTS is the migration
    // mechanism), so every statement rides one background-isolate round trip:
    // one probe per table with ALTER-added columns, then everything else in a
    // single executeMultiple, instead of ten serial awaits.
    // One probe per table that has gained columns since it shipped. An empty
    // set means the table does not exist yet, so the CREATE below makes it
    // without them and every ALTER is needed.
    final existing = <String, Set<String>>{};
    for (final table in _alterColumns.keys) {
      existing[table] = {
        for (final row in await db.getAll('PRAGMA table_info($table)'))
          row['name'] as String,
      };
    }

    await db.executeMultiple('''
      CREATE TABLE IF NOT EXISTS $nodes (
        num INTEGER PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        battery INTEGER,
        last_heard INTEGER,
        latitude REAL,
        longitude REAL,
        snr REAL NOT NULL DEFAULT 0,
        via_mqtt INTEGER NOT NULL DEFAULT 0);
      CREATE INDEX IF NOT EXISTS ${nodes}_heard ON $nodes(last_heard DESC);
      -- The channel table, for the times there is no radio to ask.
      --
      -- A channel's *name* is only known while connected — it arrives in the
      -- config download and lives nowhere else. Without this table the chat
      -- screen fell back to the slot number the moment the radio went away, so
      -- a conversation the user knows as "DPIP" was labelled "CH2" whenever
      -- they opened the page before the radio finished configuring. The stored
      -- log outlives the connection; its labels have to as well.
      CREATE TABLE IF NOT EXISTS $channels (
        idx INTEGER PRIMARY KEY NOT NULL,
        name TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS $messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ts INTEGER NOT NULL,
        node INTEGER NOT NULL,
        channel INTEGER NOT NULL,
        text TEXT NOT NULL,
        outgoing INTEGER NOT NULL DEFAULT 0);
      -- Duplicate suppression as a constraint, not a scan: a reconnect replays
      -- packets the log may already hold, and `INSERT OR IGNORE` drops them at
      -- the storage layer.
      CREATE UNIQUE INDEX IF NOT EXISTS ${messages}_identity
        ON $messages (node, channel, ts, text);
      -- The read is always "this channel, newest first".
      CREATE INDEX IF NOT EXISTS ${messages}_channel_ts
        ON $messages (channel, ts DESC);
      CREATE TABLE IF NOT EXISTS $metrics (
        ts INTEGER PRIMARY KEY,
        channel_util REAL,
        air_util REAL,
        battery INTEGER);
      -- What the rest of the mesh looked like, one row per node per reading.
      --
      -- The in-memory ring [MeshNodeStore] keeps is bounded by count, so on a
      -- busy mesh it holds minutes; this holds a day, which is the window in
      -- which "when did that node start failing" is a question anyone asks.
      -- The composite key makes a re-emitted reading an overwrite rather than
      -- a duplicate — the radio repeats a node's telemetry until it changes.
      CREATE TABLE IF NOT EXISTS $nodeMetrics (
        ts INTEGER NOT NULL,
        node INTEGER NOT NULL,
        battery INTEGER,
        voltage REAL,
        snr REAL,
        PRIMARY KEY (ts, node));
      -- Both reads are "this node, over time" and "everything since T".
      CREATE INDEX IF NOT EXISTS ${nodeMetrics}_node_ts
        ON $nodeMetrics (node, ts);
      -- How far into each conversation the user has read — what the unread
      -- dots are computed against. Its own table rather than a column on
      -- [$channels]: that one is replaced wholesale from the radio's table
      -- and only holds named channels, either of which would silently reset
      -- read positions.
      CREATE TABLE IF NOT EXISTS $reads (
        channel INTEGER PRIMARY KEY NOT NULL,
        last_read INTEGER NOT NULL)
    ''');

    // Columns added after a table shipped arrive by ALTER — IF NOT EXISTS does
    // nothing for a table that already exists. On an installed one the probe
    // names what is present; on a fresh one the set is empty, so the ALTERs run
    // after the CREATE above.
    for (final entry in _alterColumns.entries) {
      final present = existing[entry.key]!;
      if (present.isEmpty) continue;
      for (final (column, type) in entry.value) {
        if (present.contains(column)) continue;
        await db.execute('ALTER TABLE ${entry.key} ADD COLUMN $column $type');
      }
    }
    // A fresh install: the CREATEs above carry none of the ALTER columns, so
    // add them now that the tables exist.
    for (final entry in _alterColumns.entries) {
      if (existing[entry.key]!.isNotEmpty) continue;
      for (final (column, type) in entry.value) {
        await db.execute('ALTER TABLE ${entry.key} ADD COLUMN $column $type');
      }
    }
  }

  /// Columns added to a table after it shipped — one list per table so the
  /// fresh and installed paths cannot drift.
  static const Map<String, List<(String, String)>> _alterColumns = {
    metrics: [
      ('voltage', 'REAL'),
      ('nodes_total', 'INTEGER'),
      ('nodes_online', 'INTEGER'),
      ('rx_packets', 'INTEGER'),
      ('tx_packets', 'INTEGER'),
      // The radio's own counters (`LocalStats`), stored as per-sample deltas
      // like the traffic columns above. These are ground truth from the modem;
      // `rx_packets`/`tx_packets` are what survived the BLE link, and the two
      // disagreeing is itself the diagnostic.
      ('ls_rx', 'INTEGER'),
      ('ls_rx_bad', 'INTEGER'),
      ('ls_tx', 'INTEGER'),
      ('ls_rx_dupe', 'INTEGER'),
      ('ls_tx_relay', 'INTEGER'),
      ('ls_tx_relay_cancel', 'INTEGER'),
      // Absolute, not a delta: free heap is a level, and its slope over a day
      // is what forecasts a reboot.
      ('heap_free', 'INTEGER'),
    ],
    // How many hops away the node was when last heard. NULL means *unknown*,
    // which is not the same as 0 — an unset protobuf uint32 reads as 0, i.e.
    // "direct neighbour", which is a plausible and silently wrong answer.
    nodes: [('hops_away', 'INTEGER')],
    // When *we* stored the row, by the calibrated clock.
    //
    // `ts` is the radio's own `rx_time` for an incoming message, and DPIP does
    // not set that clock. Ageing it out against our clock meant a radio whose
    // RTC sat more than the retention window in the past had every message it
    // delivered deleted by the next sweep — silently, because the chat keeps
    // its in-memory list, on the one durable table whose contents cannot be
    // re-fetched. Retention and ordering use this column; `ts` stays for
    // display and for the identity index.
    //
    // NULL on rows written before it existed, and those are kept: an old row's
    // true arrival time is unknowable, and deleting on a guess is the failure
    // this column exists to stop.
    // `binary` is nullable for the same reason `received_at` is: an existing
    // row cannot be re-examined. It reads as 0 (text), which is exactly right —
    // every row written before the column existed came out of a decoder that
    // could not produce anything else.
    messages: [('received_at', 'INTEGER'), ('binary', 'INTEGER')],
  };
}
