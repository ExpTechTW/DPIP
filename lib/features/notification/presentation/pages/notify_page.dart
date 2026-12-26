/// The notification-settings page: a preset picker, then the per-channel push
/// filters grouped by domain, each with the volume its alerts play on
/// (Android).
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/notifications/channels/alert_volumes.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/features/notification/domain/notify_repository.dart';
import 'package:dpip/features/notification/domain/notify_settings.dart';
import 'package:dpip/features/notification/presentation/notify_controller.dart';
import 'package:dpip/features/notification/presentation/pages/notify_page/notify_channel_tile.dart';
import 'package:dpip/features/notification/presentation/pages/notify_page/notify_context_tiles.dart';
import 'package:dpip/features/notification/presentation/pages/notify_page/notify_preset_section.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Lets the user tune each push channel's filter. Settings live server-side
/// (keyed by the device push token); every change round-trips through
/// [NotifyController] so the UI mirrors the backend. Without a token yet, or on
/// a load failure, the shared async-state views take over.
class NotifyPage extends StatelessWidget {
  const NotifyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<NotifyController>(
          create: (context) => NotifyController(
            context.read<NotifyRepository>(),
            context.read<NotificationService>().token,
          )..load(),
        ),
        // The volume each row's alerts play on: local to this phone, so it
        // changes at once and never waits for the server.
        ChangeNotifierProvider<AlertVolumes>.value(
          value: context.read<NotificationService>().alertVolumes,
        ),
      ],
      child: const _NotifyView(),
    );
  }
}

class _NotifyView extends StatelessWidget {
  const _NotifyView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = context.watch<NotifyController>();
    return Scaffold(
      appBar: AppBar(
        // The same wording as the row that opens this page, so the page and the
        // way to it read as one thing.
        title: Text(l10n.notifySettingsMenu),
        actions: [
          // Outside the status switch below on purpose. The settings on this
          // page need a push token; hearing whether this phone rings at all
          // does not — and a device with no token is precisely the one whose
          // owner wants to check.
          IconButton(
            tooltip: l10n.notifyTestTitle,
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () => context.pushNamed(AppRoutes.notifyTest),
          ),
        ],
      ),
      // Location is local and must remain reachable even before the server
      // knows this token, so the user can fix the missing location grant.
      body: controller.status == NotifyLoadStatus.ready
          ? _NotifyList(controller: controller)
          : Column(
              children: [
                const NotifyLocationModeTile(),
                const Divider(
                  height: 1,
                  indent: AppSpacing.lg,
                  endIndent: AppSpacing.lg,
                ),
                Expanded(
                  child: switch (controller.status) {
                    NotifyLoadStatus.noToken => EmptyView(
                      icon: Icons.notifications_off_outlined,
                      message: l10n.notifyUnavailable,
                    ),
                    NotifyLoadStatus.error => ErrorView(
                      detail: controller.failure?.message,
                      onRetry: controller.load,
                    ),
                    _ => const LoadingView(),
                  },
                ),
              ],
            ),
    );
  }
}

/// The preset picker, then the grouped list of channels, one section per
/// domain.
class _NotifyList extends StatelessWidget {
  const _NotifyList({required this.controller});

  final NotifyController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sections = <({String title, List<NotifyChannel> channels})>[
      (title: l10n.notifySectionEew, channels: const [NotifyChannel.eew]),
      (
        title: l10n.notifySectionEarthquake,
        channels: const [
          NotifyChannel.monitor,
          NotifyChannel.report,
          NotifyChannel.intensity,
        ],
      ),
      (
        title: l10n.notifySectionWeather,
        channels: const [
          NotifyChannel.thunderstorm,
          NotifyChannel.weatherAdvisory,
          NotifyChannel.evacuation,
        ],
      ),
      (
        title: l10n.notifySectionTsunami,
        channels: const [NotifyChannel.tsunami],
      ),
      (
        title: l10n.notifySectionOther,
        channels: const [NotifyChannel.announcement],
      ),
    ];

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        // Where the alerts are for, ahead of which alerts: a township set by
        // hand changes what every channel below means.
        const NotifyLocationModeTile(),
        const Divider(
          height: 1,
          indent: AppSpacing.lg,
          endIndent: AppSpacing.lg,
        ),
        SectionHeader(l10n.notifyPresetSection),
        NotifyPresetSection(controller: controller),
        for (final section in sections) ...[
          // Between categories — the preset picker above counts as one.
          const Divider(
            height: 1,
            indent: AppSpacing.lg,
            endIndent: AppSpacing.lg,
          ),
          SectionHeader(section.title),
          for (final channel in section.channels)
            NotifyChannelTile(controller: controller, channel: channel),
          // How an early warning is shown, beside which ones are sent.
          if (section.channels.contains(NotifyChannel.eew))
            const NotifyLivePresentationTile(),
        ],
      ],
    );
  }
}
