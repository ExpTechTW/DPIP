import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/more/presentation/widgets/hero/announcement_card.dart';
import 'package:dpip/features/more/presentation/widgets/hero/discord_callout.dart';
import 'package:dpip/features/more/presentation/widgets/hero/server_status_card.dart';
import 'package:dpip/features/more/presentation/widgets/hero/support_callout.dart';
import 'package:dpip/features/more/presentation/widgets/hero/version_card.dart';
import 'package:material_ui/material_ui.dart';

/// The cards above the menu in one block — version fills the left half
/// full-height, and Discord, announcements, server status and support stack in
/// the right one.
///
/// The heights are fixed so the two columns meet exactly: the block's height
/// is set on the row, each right-column card gets its share of the remaining
/// space after the solder gaps, and the version card centers its content in
/// what is left. Anything textural here would only invite overflow, so the
/// cards are kept to icon-plus-word constructions.
class MoreHeroCards extends StatelessWidget {
  const MoreHeroCards({super.key});

  /// Height of the left version card — it leads the block, so it gets to
  /// declare its own height (its column uses a Spacer, which needs a bounded
  /// height) while the small cards beside it are shorter by design. It spans
  /// the right column's four small cards plus the three gaps between them, so
  /// its bottom edge lands exactly on the support card's.
  static const double _versionHeight = 4 * _smallCardHeight + 3 * AppSpacing.xs;

  /// Height of a small card (Discord, announcement, status, support).
  static const double _smallCardHeight = 56;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox(height: _versionHeight, child: const VersionCard()),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              children: const [
                SizedBox(height: _smallCardHeight, child: DiscordCallout()),
                SizedBox(height: AppSpacing.xs),
                SizedBox(height: _smallCardHeight, child: AnnouncementCard()),
                SizedBox(height: AppSpacing.xs),
                SizedBox(height: _smallCardHeight, child: ServerStatusCard()),
                SizedBox(height: AppSpacing.xs),
                SizedBox(height: _smallCardHeight, child: SupportCallout()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
