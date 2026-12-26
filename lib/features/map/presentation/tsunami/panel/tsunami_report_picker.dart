/// The tsunami sheet's report picker: which 報 of the event is shown.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_layer.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/selectable_pill.dart';
import 'package:material_ui/material_ui.dart';

/// 第N報 pills for the selected event's reports, newest first.
///
/// One request per report is what CWA's index is for (`reports` carries the
/// summaries), and it is the only way to read the predictions at all: an event
/// ends with a 海嘯警報解除 report, which carries observations and no predicted
/// heights, so "the newest report only" would hide the forecast exactly when a
/// reader wants to compare it with what happened.
class TsunamiReportPicker extends StatelessWidget {
  const TsunamiReportPicker({super.key, required this.layer});

  final TsunamiMapLayer layer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([layer.bulletins, layer.selectedId]),
      builder: (context, _) {
        final bulletins = layer.bulletins.value;
        if (bulletins.length < 2) return const SizedBox.shrink();
        final selected = layer.selectedId.value;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final bulletin in bulletins)
                SelectablePill(
                  label: reportLabel(l10n, bulletin),
                  selected: bulletin.id == selected,
                  onTap: () => layer.selectBulletin(bulletin.id),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The pill's label for one report: CWA's own `第3報` re-numbered through the
/// catalogue (`Report 3` in English), or the raw text when it holds no number.
String reportLabel(AppLocalizations l10n, TsunamiBulletin bulletin) {
  final digits = RegExp(r'\d+').firstMatch(bulletin.report)?.group(0);
  final number = digits == null ? null : int.tryParse(digits);
  return number == null ? bulletin.report : l10n.tsunamiReportNumber(number);
}
