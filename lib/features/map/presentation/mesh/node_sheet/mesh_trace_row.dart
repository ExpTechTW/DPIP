/// The trace action of the mesh node sheet: the button, its countdown, and what
/// the last probe found.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/mesh/mesh_trace_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The trace action and its outcome, read straight from the layer's state so
/// only this row rebuilds when the probe progresses.
class MeshTraceRow extends StatelessWidget {
  const MeshTraceRow({
    super.key,
    required this.nodeNum,
    required this.routeState,
    required this.connected,
    required this.traceCooldown,
    required this.onTraceRoute,
  });

  final int nodeNum;
  final ValueListenable<MeshRouteState> routeState;

  /// Whether the radio is attached. A probe rides that link, so without it the
  /// button is disabled rather than offered and then failed.
  final ValueListenable<bool> connected;

  /// Seconds until the radio will accept another probe; 0 when free.
  final ValueListenable<int> traceCooldown;

  final ValueChanged<int> onTraceRoute;

  /// The full throttle window, so the countdown ring knows what fraction is
  /// left. Mirrors [MeshTraceController]'s constant — this is presentation; the
  /// number that actually gates a send lives there.
  static const double _cooldownWindow = 30;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder<bool>(
      valueListenable: connected,
      builder: (context, connected, _) =>
          ValueListenableBuilder<MeshRouteState>(
            valueListenable: routeState,
            builder: (context, state, _) => ValueListenableBuilder<int>(
              valueListenable: traceCooldown,
              builder: (context, cooldown, _) =>
                  _row(context, l10n, colors, state, connected, cooldown),
            ),
          ),
    );
  }

  Widget _row(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colors,
    MeshRouteState state,
    bool connected,
    int cooldown,
  ) {
    final tracing = state.tracing;
    // A probe in flight owns the button; only once it settles does the wait
    // for the next one take over.
    final waiting = !tracing && cooldown > 0;
    final outcome = _outcome(l10n, state, nodeNum);
    return Row(
      children: [
        _button(
          l10n,
          tracing: tracing,
          waiting: waiting,
          connected: connected,
          cooldown: cooldown,
        ),
        // Beside the button: why it is disabled, or what the last probe
        // found. Every settled state says something — a result for *this*
        // node reads as hops, a failure reads in red, and a reply we could
        // not make sense of says so rather than leaving the row blank, which
        // looked exactly like the button doing nothing.
        //
        // A result for a *different* node stays silent on purpose: it belongs
        // to the dashed line still on the map, not to this sheet.
        if (!connected) ...[
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.meshtasticTraceOffline,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ] else if (waiting && outcome == null) ...[
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.meshtasticTraceCooldown,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ] else if (!tracing && outcome != null) ...[
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              outcome.$1,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: outcome.$2 ? colors.error : colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// The button itself: ready, a spinner while [tracing], or the ring that
  /// empties while [waiting] for the radio to accept the next probe.
  Widget _button(
    AppLocalizations l10n, {
    required bool tracing,
    required bool waiting,
    required bool connected,
    required int cooldown,
  }) {
    return FilledButton.tonalIcon(
      // Disabled without a radio, and while the radio's own throttle has
      // not run out: offering the action and then failing it tells the
      // user less than the greyed-out button already does.
      onPressed: tracing || waiting || !connected
          ? null
          : () => onTraceRoute(nodeNum),
      icon: tracing
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : waiting
          // The same ring run backwards: the wait has a known end, so it
          // empties rather than spinning — a spinner would say only that
          // something is happening, when what matters is how much is left.
          ? SizedBox(
              width: 16,
              height: 16,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: cooldown / _cooldownWindow),
                // One second, matching the tick, so the ring sweeps
                // instead of stepping.
                duration: const Duration(seconds: 1),
                curve: Curves.linear,
                builder: (context, value, _) =>
                    CircularProgressIndicator(value: value, strokeWidth: 2),
              ),
            )
          : const Icon(Icons.route_outlined, size: 18),
      label: Text(
        tracing
            ? l10n.meshtasticTracing
            : waiting
            // l10n-ignore: seconds remaining beside the translated label
            ? '${l10n.meshtasticTraceRoute} $cooldown'
            : l10n.meshtasticTraceRoute,
      ),
    );
  }

  /// What to print beside the button, and whether it is an error — null while
  /// there is nothing to say (never traced, or the answer belongs to another
  /// node).
  (String, bool)? _outcome(
    AppLocalizations l10n,
    MeshRouteState state,
    int nodeNum,
  ) {
    final result = state.result;
    if (result != null && result.target == nodeNum) {
      return (
        result.relayCount == 0
            ? l10n.meshtasticTraceDirect
            : l10n.meshtasticTraceHops(result.relayCount),
        false,
      );
    }
    // The radio's own words when it gave them — "TraceRoute can only be sent
    // once every 30 seconds" is actionable in a way that "no reply" is not,
    // and it is not ours to translate: it came off the firmware.
    if (state.failed) {
      return (state.reason ?? l10n.meshtasticTraceNoReply, true);
    }
    // A reply landed but named no destination — a payload we could not
    // decode. Rare, and the log carries the detail; the row only has to stop
    // being blank.
    if (result != null && result.target == null) {
      return (l10n.meshtasticTraceUnreadable, true);
    }
    return null;
  }
}
