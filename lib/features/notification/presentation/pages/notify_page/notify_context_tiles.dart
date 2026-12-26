/// The rows about how alerts reach this phone rather than which ones do: the
/// area they are for, and the early warning's live presentation.
library;

import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/permission/permission_settings_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Where the alerts are for — the GPS or a township set by hand — linking to
/// the page that changes it. A township set by hand reads in the error tone:
/// every channel below then follows it, not where the user is.
class NotifyLocationModeTile extends StatelessWidget {
  const NotifyLocationModeTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final manual = context.watch<LocationMode>().manualTown;
    return ListTile(
      leading: manual == null
          ? const Icon(Icons.gps_fixed)
          : Icon(Icons.edit_location_alt_outlined, color: colors.error),
      title: Text(l10n.locationModeTitle),
      subtitle: manual == null
          ? Text(l10n.locationModeAuto)
          : Text(
              l10n.locationModeManualSummary(manual.fullName),
              style: TextStyle(color: colors.error),
            ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.pushNamed(AppRoutes.locationMode),
    );
  }
}

/// The early warning's live presentation — Live Activities (iOS 18+), the
/// Live Update (Android 16+) — and the way to its system switch, either way.
///
/// There is no switch here, by design: the system's is the one that decides,
/// and the one the backend is told about, so this row says where it stands
/// and takes the user there. [PermissionHealth] reads it again on every
/// return, so the row has changed by the time they are back. Hidden where
/// neither applies.
class NotifyLivePresentationTile extends StatelessWidget {
  const NotifyLivePresentationTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = context.select<PermissionHealth, bool?>(
      (health) => health.liveActivitiesAllowed,
    );
    final presentation = context.select<PermissionHealth, LivePresentation?>(
      (health) => health.livePresentation,
    );
    if (enabled == null) return const SizedBox.shrink();
    return ListTile(
      leading: Icon(
        presentation == LivePresentation.liveUpdate
            ? Icons.timer_outlined
            : Icons.screen_lock_portrait_outlined,
      ),
      title: Text(livePresentationName(l10n, presentation)),
      subtitle: Text(
        enabled
            ? l10n.notifyLivePresentationOn
            : l10n.notifyLivePresentationOff,
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: () {
        final health = context.read<PermissionHealth>();
        final prompt = livePresentationPrompt(
          l10n,
          presentation,
          turnOff: enabled,
        );
        promptForSystemSettings(
          context,
          what: prompt.what,
          title: prompt.title,
          message: prompt.message,
          guide: prompt.guide,
          openSettings: health.openLiveActivitySettings,
        );
      },
    );
  }
}
