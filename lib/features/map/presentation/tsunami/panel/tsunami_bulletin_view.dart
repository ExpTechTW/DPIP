/// One CWA tsunami bulletin as the sheet shows it: its text, the source
/// earthquake, and the predicted / observed coastal heights.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/map/presentation/tsunami/panel/tsunami_coastal_row.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_geojson.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The body of the sheet for one [report].
class TsunamiBulletinView extends StatelessWidget {
  const TsunamiBulletinView({super.key, required this.report});

  final TsunamiReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stamp = TsunamiStamp(Localizations.localeOf(context));
    final cancelled = report.msgType == 'Cancel';
    final earthquake = report.earthquake;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                cancelled ? Icons.check_circle : Icons.tsunami,
                color: cancelled ? colors.primary : colors.error,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(report.type, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${report.report} · ${stamp.of(report.sent)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(report.content, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.xl),
          Text(l10n.tsunamiEarthquake, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          _FactRow(
            label: l10n.reportDetailEpicenter,
            value: earthquake.location,
          ),
          _FactRow(
            label: l10n.reportDetailMagnitude,
            value: l10n.reportListMagnitude(
              earthquake.magnitude.toStringAsFixed(1),
            ),
          ),
          _FactRow(
            label: l10n.reportDetailDepth,
            value: l10n.reportFilterDepthKm(
              earthquake.depth.toStringAsFixed(1),
            ),
          ),
          _FactRow(
            label: l10n.reportDetailOriginTime,
            value: stamp.of(earthquake.time),
          ),
          if (report.predictions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.tsunamiPredictions, style: theme.textTheme.titleMedium),
            for (final prediction in report.predictions)
              TsunamiCoastalRow(
                title: prediction.area,
                subtitle: prediction.coast,
                // CWA's own text (`<1`), not a band: the predicted height is a
                // range the agency chose, and bucketing `<1` onto one colour
                // would state a metre figure CWA did not.
                chip: prediction.height,
                trailing: stamp.of(prediction.arrivalTime),
              ),
          ],
          if (report.observations.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.tsunamiObservations, style: theme.textTheme.titleMedium),
            for (final observation in report.observations)
              TsunamiCoastalRow(
                title: observation.name,
                chip: _observedLabel(l10n, observation),
                band: observedBand(observation),
                trailing: stamp.of(observation.time),
              ),
          ],
        ],
      ),
    );
  }

  /// The observed reading, in centimetres where CWA's text holds a number so
  /// the unit localises (`27公分` → `27 cm`), and verbatim where it does not.
  static String _observedLabel(
    AppLocalizations l10n,
    TsunamiObservation observation,
  ) {
    final centimeters = parseObservedCentimeters(observation.height);
    return centimeters == null
        ? observation.height
        : l10n.tsunamiWaveHeightCm(centimeters);
  }
}

/// `label ————— value`, the label/value row both the earthquake facts and the
/// bulletin body already read as.
class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: style?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: style?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Formats the feed's Unix-millisecond stamps as Taipei wall time, via
/// [AppTime.taipei] — the same fixed +8 the rest of the app reads server stamps
/// with. `toLocal()` would relabel a CWA coastal arrival time with whatever
/// timezone the reader happens to be in.
///
/// The locale goes through [intlDateLocale] first: `intl` carries its own locale
/// data, separate from `flutter_localizations`, and throws "Invalid locale" on a
/// tag it does not know (`yue`, which this app ships).
class TsunamiStamp {
  TsunamiStamp(Locale locale)
    : _format = DateFormat('MM/dd HH:mm', intlDateLocale(locale));

  final DateFormat _format;

  String of(int milliseconds) => _format.format(
    AppTime.taipei(
      DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true),
    ),
  );
}
