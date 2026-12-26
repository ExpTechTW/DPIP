/// What DPIP writes to a radio's own settings: its channel, its LoRa region
/// and its clock.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/meshtastic/data/meshtastic_mapping.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:meshtastic_flutter/meshtastic_flutter.dart' as mesh;

/// Writes settings to the radio [_client] is connected to, over local admin
/// messages. The caller makes sure that it is connected.
class MeshRadioSettingsWriter {
  const MeshRadioSettingsWriter(this._client);

  final mesh.MeshtasticClient _client;

  /// See `MeshtasticService.ensureChannel`. [confirmTimeout] is how long a
  /// write waits for the radio to read the slot back.
  Future<Result<int>> ensureChannel(
    MeshChannelSpec spec, {
    required Duration confirmTimeout,
  }) async {
    final table = meshChannels(_client);
    // The firmware always sends all 8 slots during the config download, so a
    // short table means the download was cut off. Choosing a "free" slot from
    // a partial view could hand out one that is actually in use — and would
    // report "no free slot" on a radio that has five.
    if (table.length < meshChannelSlots) {
      Log.warning('meshtastic channel: only ${table.length} slots known');
      return const Err(
        UnexpectedFailure('The radio has not reported its channels yet'),
      );
    }

    for (final channel in table) {
      if (!channel.enabled || channel.name != spec.name) continue;
      if (_samePsk(channel.psk, spec.psk)) {
        Log.info(
          'meshtastic channel: "${spec.name}" ready at ${channel.index}',
        );
        return Ok(channel.index);
      }
      // Same name, different key. **Never** rewrite it: a `set_channel` is a
      // whole-struct overwrite, so this would replace the user's key with the
      // published default one (cutting them off from their own mesh and
      // exposing it), and at index 0 it would also demote their primary
      // channel. A licensed radio also strips PSKs by itself, which would turn
      // "fix it up" into an endless rewrite-and-reboot loop. Report it.
      Log.warning(
        'meshtastic channel: "${spec.name}" at ${channel.index} has a '
        'different key — leaving it alone',
      );
      return Err(
        MeshChannelConflictFailure(
          'A channel named "${spec.name}" already exists on the radio with a '
          'different key — rename or remove it, or set its key to AQ==',
        ),
      );
    }

    // Index 0 is the user's primary channel and is never a candidate.
    for (final channel in table) {
      if (channel.index == 0 || channel.enabled) continue;
      return _writeChannel(channel.index, spec, confirmTimeout);
    }
    Log.warning('meshtastic channel: no free slot for "${spec.name}"');
    return const Err(
      MeshChannelNoSlotFailure('The radio has no free channel slot'),
    );
  }

  /// Writes one **free** channel slot, then reads it back — a write the radio
  /// silently dropped must not look like success.
  ///
  /// Deliberately *not* wrapped in a `begin_edit_settings` /
  /// `commit_edit_settings` transaction, even though the reference Python
  /// client uses one. `commit_edit_settings` makes the firmware call
  /// `disableBluetooth()` and reboot, so the link would be gone before any
  /// confirmation could arrive and every first-time provision would look like
  /// a failure. A bare `set_channel` already persists on its own
  /// (`saveChanges(SEGMENT_CHANNELS, false)` — save, no reboot) and leaves the
  /// link up, which is what makes the read-back possible at all. It also can't
  /// leave a half-open transaction behind, which would silently suppress every
  /// later config save on that radio — including the official app's.
  Future<Result<int>> _writeChannel(
    int index,
    MeshChannelSpec spec,
    Duration confirmTimeout,
  ) async {
    StreamSubscription<mesh.Channel>? replies;
    try {
      Log.info('meshtastic channel: writing "${spec.name}" to slot $index');
      final confirmation = Completer<mesh.Channel>();
      replies = _client.adminStream
          .where((m) => m.hasGetChannelResponse())
          .map((m) => m.getChannelResponse)
          .where((c) => c.index == index)
          .listen((c) {
            if (!confirmation.isCompleted) confirmation.complete(c);
          });

      await _client.sendAdmin(
        mesh.AdminMessage(
          setChannel: mesh.Channel(
            index: index,
            role: mesh.Channel_Role.SECONDARY,
            settings: mesh.ChannelSettings(name: spec.name, psk: spec.psk),
          ),
        ),
      );
      // `get_channel_request` is 1-based: 1 asks for index 0. A radio in
      // managed mode drops local admin without replying, so the timeout is
      // also how that is detected.
      await _client.sendAdmin(
        mesh.AdminMessage(getChannelRequest: index + 1),
        wantResponse: true,
      );
      final written = await confirmation.future.timeout(confirmTimeout);
      if (written.settings.name != spec.name ||
          !_samePsk(written.settings.psk, spec.psk)) {
        Log.warning('meshtastic channel: slot $index did not take the write');
        return const Err(
          UnexpectedFailure('The radio did not accept the channel'),
        );
      }
      // Keep the cached table honest, or the next provisioning pass in this
      // session would see the pre-write state and write the same slot again.
      _client.cacheChannel(written);
      Log.info('meshtastic channel: "${spec.name}" created at $index');
      return Ok(index);
    } on TimeoutException {
      Log.warning('meshtastic channel: no confirmation from the radio');
      return const Err(
        UnexpectedFailure(
          'The radio did not confirm the channel — it may be in managed mode',
        ),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic ensureChannel');
      return Err(meshtasticFailure(error));
    } finally {
      await replies?.cancel();
    }
  }

  /// See `MeshtasticService.applyRegion`.
  Future<Result<void>> applyRegion(String region) async {
    final code = region == 'TW'
        ? mesh.Config_LoRaConfig_RegionCode.TW
        : mesh.Config_LoRaConfig_RegionCode.values
              .where((r) => r.name == region)
              .firstOrNull;
    if (code == null) {
      return Err(UnexpectedFailure('Unknown LoRa region "$region"'));
    }
    // Read-modify-write, and **only** that. `set_config(lora)` replaces the
    // whole LoRaConfig struct, so writing a default-constructed one would ship
    // `tx_enabled = false` with no modem parameters — a radio that cannot
    // transmit, recoverable only over serial. If we never read the radio's
    // config, we have nothing safe to modify.
    final current = _client.loraConfig;
    if (current == null) {
      Log.warning('meshtastic region: refusing to write without a base config');
      return const Err(
        UnexpectedFailure('The radio has not reported its LoRa settings yet'),
      );
    }
    try {
      // No read-back: the firmware disables Bluetooth and reboots as soon as
      // it applies a radio-parameter change, so the link is gone before any
      // confirmation could arrive. The reconnect verifies it instead.
      Log.warning('meshtastic region: setting $region — the radio will reboot');
      await _client.sendAdmin(
        mesh.AdminMessage(
          setConfig: mesh.Config(lora: current.deepCopy()..region = code),
        ),
      );
      return const Ok(null);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic applyRegion');
      return Err(meshtasticFailure(error));
    }
  }

  bool _samePsk(List<int> a, List<int> b) =>
      a.length == b.length && !a.indexed.any((e) => b[e.$1] != e.$2);

  /// See `MeshtasticService.setRadioTime`.
  Future<Result<bool>> setRadioTime(DateTime utc) async {
    try {
      // Sent unconditionally: the firmware ranks its own time sources
      // (`perhapsSetRTC`: `if (q > currentQuality) shouldSet = true`, with GPS
      // always allowed to reapply), so a radio with a GPS-disciplined clock
      // ignores this write. Deciding here would mean guessing at a quality the
      // phone is never told.
      await _client.sendAdmin(
        mesh.AdminMessage(
          setTimeOnly: utc.toUtc().millisecondsSinceEpoch ~/ 1000,
        ),
      );
      Log.info(
        'meshtastic: set radio clock to ${utc.toUtc().toIso8601String()}',
      );
      return const Ok(true);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic setRadioTime');
      return Err(meshtasticFailure(error));
    }
  }
}
