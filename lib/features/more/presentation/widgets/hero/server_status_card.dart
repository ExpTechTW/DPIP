import 'package:dpip/core/network/region/endpoint_health.dart';
import 'package:dpip/core/network/region/status_page_monitor.dart';
import 'package:dpip/features/more/presentation/widgets/hero/hero_card_row.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The public status page in the app's language: the site serves Chinese at
/// its root and has English and Japanese editions; every other language reads
/// the English one.
String statusPageUrl(Locale locale) => switch (locale.languageCode) {
  'zh' || 'yue' => 'https://exptech.dev/status/',
  'ja' => 'https://exptech.dev/ja/status/',
  _ => 'https://exptech.dev/en/status/',
};

/// Server status, directly under the announcement card — the same flat,
/// quiet construction, because a status check is a passive read and needs no
/// more weight than a link. It opens the public status page in the browser.
class ServerStatusCard extends StatelessWidget {
  const ServerStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    // The same dot the More tab carries, lit while either side sees a problem:
    // a service host this device has stopped reaching, or the status page
    // itself reporting a partial outage or worse.
    final unreachable = context.select<EndpointHealthMonitor, bool>(
      (health) => health.needsAttention,
    );
    final reported = context.select<StatusPageMonitor, bool>(
      (status) => status.abnormal,
    );
    final alert = unreachable || reported;
    return Material(
      color: moreCardSurface(colors),
      shape: moreCardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(
          context,
          statusPageUrl(Localizations.localeOf(context)),
        ),
        child: HeroCardRow(
          badge: Badge(
            isLabelVisible: alert,
            smallSize: 7,
            child: HeroCardBadge(
              icon: Icons.dns_outlined,
              fill: colors.surfaceContainerHighest,
              ink: colors.onSurfaceVariant,
            ),
          ),
          label: l10n.moreServerStatus,
          ink: colors.onSurface,
          arrowColor: colors.onSurfaceVariant.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
