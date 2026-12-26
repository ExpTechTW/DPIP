import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/bug_tracker/bug_tracker_counter.dart';
import 'package:dpip/features/more/presentation/widgets/more_tile.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/diagnostics/dump_action.dart';
import 'package:material_ui/material_ui.dart';

/// The bug-tracker tile's trailing count — the number of open threads the
/// tracker index reports, in GitHub's speech-bubble-plus-number shape. Null
/// while loading or after a failure: an unreachable tracker must not read as
/// "no bugs", and a missing count draws the plain chevron instead.
class BugReportCount extends StatelessWidget {
  const BugReportCount({
    super.key,
    required this.counter,
    required this.onLoad,
  });

  final BugTrackerCounter counter;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    // Kick the one-shot load from outside build — notifyListeners during the
    // same frame's build would throw.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) onLoad();
    });
    final count = counter.count;
    if (count == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.mode_comment_outlined, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text(
          '$count',
          style: theme.textTheme.labelMedium?.copyWith(color: color),
        ),
        const SizedBox(width: AppSpacing.xs),
        Icon(Icons.chevron_right, size: 20, color: color),
      ],
    );
  }
}

/// Uploads the diagnostics and the log, and shows the link.
///
/// Stateful only to hold the spinner: the collection reads a dozen subsystems
/// and the upload is a round trip, so without one the row looks like it did
/// nothing and gets tapped again — which uploads twice.
class DiagnosticsDumpTile extends StatefulWidget {
  const DiagnosticsDumpTile({super.key});

  @override
  State<DiagnosticsDumpTile> createState() => _DiagnosticsDumpTileState();
}

class _DiagnosticsDumpTileState extends State<DiagnosticsDumpTile> {
  bool _running = false;

  Future<void> _run() async {
    if (_running) return;
    setState(() => _running = true);
    try {
      await runDiagnosticsDump(context);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreTile(
      icon: Icons.ios_share_outlined,
      title: l10n.moreDumpDiagnostics,
      subtitle: l10n.moreDumpDiagnosticsHint,
      // Sized either way, so the row does not shift when the spinner arrives.
      trailing: SizedBox.square(
        dimension: 18,
        child: _running
            ? const CircularProgressIndicator(strokeWidth: 2)
            : null,
      ),
      onTap: _run,
    );
  }
}
