/// The header of the layer picker and of its order editor.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Sheet header whose title is absolutely centred over [left]/[right].
///
/// A `Row` with an `Expanded` title would let an asymmetric action (e.g. a wide
/// "Reset order" button on the left and a square close button on the right)
/// shove the title off-centre. Overlaying the actions and letting the title own
/// the full width keeps it truly centred.
class CenteredSheetHeader extends StatelessWidget {
  const CenteredSheetHeader({
    super.key,
    required this.title,
    required this.left,
    required this.right,
  });

  final String title;
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        0,
        AppSpacing.xs,
        AppSpacing.xs,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 64),
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Align(alignment: Alignment.centerLeft, child: left),
          Align(alignment: Alignment.centerRight, child: right),
        ],
      ),
    );
  }
}
