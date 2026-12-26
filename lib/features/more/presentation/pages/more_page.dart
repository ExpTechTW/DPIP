import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/meshtastic/mesh_unread.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/eew_cwa_only_settings.dart';
import 'package:dpip/core/settings/eew_spoken_announcement_settings.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/features/bug_tracker/bug_tracker_counter.dart';
import 'package:dpip/features/more/presentation/widgets/advanced_rows.dart';
import 'package:dpip/features/more/presentation/widgets/data_source_attributions.dart';
import 'package:dpip/features/more/presentation/widgets/developer_note_card.dart';
import 'package:dpip/features/more/presentation/widgets/hero/hero_cards.dart';
import 'package:dpip/features/more/presentation/widgets/manual_location_warning.dart';
import 'package:dpip/features/more/presentation/widgets/more_group.dart';
import 'package:dpip/features/more/presentation/widgets/more_link_grid.dart';
import 'package:dpip/features/more/presentation/widgets/more_tile.dart';
import 'package:dpip/features/more/presentation/widgets/saved_regions_tile.dart';
import 'package:dpip/features/more/presentation/widgets/website_callout.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/default_map_layer_ui.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// "More" menu — external ExpTech resources plus advanced tools, grouped into
/// tonal cards.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mapLayer = context.watch<DefaultMapLayerController>().layer;
    final eewCwaOnly = context.watch<EewCwaOnlySettings>().enabled;
    final spokenIntensity = context
        .watch<EewSpokenAnnouncementSettings>()
        .enabled;
    final locationMode = context.watch<LocationMode>();
    final manualTown = locationMode.manualTown;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          // The shell uses extendBody, so the list runs behind the bottom nav bar;
          // pad the bottom by the obscured height (reported via MediaQuery) so the
          // last rows can scroll clear of it.
          padding: EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Editorial top header matching the Data hub's voice.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Text(
                l10n.navMore,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            // The cards above the menu, one block: version fills the left half
            // of the line, and the four small cards stack in the right one.
            const MoreHeroCards(),
            // The project's own site, above the menu rather than in the links
            // list: that list is where people look for a specific service
            // (EEW, reports, social accounts), and the site is the one
            // destination that is about the project as a whole. Its tinted
            // card is what makes it stand out from the rows.
            const WebsiteCallout(),
            // Straight under the support callout: the developers' current
            // word, tracked in Dart rather than ARB because it moves faster
            // than a release cycle.
            const DeveloperNoteCard(),
            SectionHeader(l10n.moreSectionRegion),
            MoreGroup(
              children: [
                const SavedRegionsTile(),
                SavedRegionsNote(l10n: l10n),
              ],
            ),
            SectionHeader(l10n.moreSectionNotify),
            // Heading the notification group: a township set by hand decides
            // every alert this device gets, so the group says so until
            // dismissed — and again a week after each dismissal.
            if (manualTown != null && locationMode.showsWarning)
              ManualLocationWarning(town: manualTown),
            MoreGroup(
              children: [
                MoreTile(
                  icon: Icons.notifications_outlined,
                  title: l10n.notifySettingsMenu,
                  // Stays while the location is set by hand, dismissed warning
                  // or not: the row whose page leads with the way back.
                  caution: manualTown != null,
                  onTap: () => context.pushNamed(AppRoutes.notifySettings),
                ),
                // Kept beside the notification settings: when an alert does not
                // arrive, the grant is the first thing to check.
                MoreTile(
                  icon: Icons.verified_user_outlined,
                  title: l10n.permissionsTitle,
                  // The same dot the More tab carries, on the row it leads to —
                  // otherwise the tab says something is wrong and the page the
                  // user opens looks no different from every other row.
                  alert: context.select<PermissionHealth, bool>(
                    (health) => health.needsAttention,
                  ),
                  onTap: () => context.pushNamed(AppRoutes.permissions),
                ),
              ],
            ),
            SectionHeader(l10n.moreSectionDisplay),
            MoreGroup(
              children: [
                MoreTile(
                  icon: Icons.translate_outlined,
                  title: l10n.languageSettings,
                  onTap: () => context.pushNamed(AppRoutes.language),
                ),
                MoreTile(
                  icon: Icons.brightness_6_outlined,
                  title: l10n.displaySettings,
                  onTap: () => context.pushNamed(AppRoutes.display),
                ),
                MoreTile(
                  icon: mapLayer.icon,
                  title: l10n.defaultMapLayerSettings,
                  subtitle: mapLayer.label(l10n),
                  onTap: () => context.pushNamed(AppRoutes.defaultMapLayer),
                ),
                MoreTile(
                  icon: Icons.filter_alt_outlined,
                  title: l10n.eewSourceSettings,
                  subtitle: eewCwaOnly
                      ? l10n.eewSourceCwaOnly
                      : l10n.eewSourceAll,
                  onTap: () => context.pushNamed(AppRoutes.eewSource),
                ),
              ],
            ),
            // Its own section rather than a row under 通知 or 顯示: what it
            // switches is neither a notification's delivery nor anything drawn,
            // and the settings it belongs beside — colour vision, contrast,
            // text size — are currently inside the Display page. This section
            // is where they would move if that page is ever split up.
            SectionHeader(l10n.moreSectionAccessibility),
            MoreGroup(
              children: [
                MoreTile(
                  icon: spokenIntensity
                      ? Icons.record_voice_over_outlined
                      : Icons.voice_over_off_outlined,
                  title: l10n.eewSpokenAnnouncementTitle,
                  subtitle: spokenIntensity
                      ? l10n.eewSpokenAnnouncementOn
                      : l10n.eewSpokenAnnouncementOff,
                  onTap: () => context.pushNamed(AppRoutes.spokenIntensity),
                ),
              ],
            ),
            // Its own section rather than a row under 進階: when it is shown,
            // the LoRa mesh is the app's off-grid reception path, not a
            // developer curiosity, and the radio it pairs with is a physical
            // thing the user owns and manages.
            //
            // Listed only after the Experimental features switch is turned on
            // (with its warning). The transport is still being stabilised, and
            // an entry that leads to a half-built radio feature is worse than
            // not offering one.
            if (context.select<ExperimentalSettings, bool>(
              (s) => s.meshtasticEnabled,
            )) ...[
              SectionHeader(l10n.moreSectionMesh),
              MoreGroup(
                children: [
                  MoreTile(
                    icon: Icons.router_outlined,
                    title: l10n.meshtasticTitle,
                    // A message arrived in a conversation the user has not
                    // read — the same state as the chat page's unread pills,
                    // selected down to one boolean so the page rebuilds only
                    // when that boolean flips, not on every mesh packet.
                    alert: context.select<MeshUnread, bool>((u) => u.hasUnread),
                    onTap: () => context.pushNamed(AppRoutes.meshtastic),
                  ),
                ],
              ),
            ],
            SectionHeader(l10n.moreSectionAdvanced),
            MoreGroup(
              children: [
                // Always listed: the page itself decides which options this
                // device sees, and which wait for the Developer page's unlock.
                MoreTile(
                  icon: Icons.science_outlined,
                  title: l10n.experimentalFeatures,
                  onTap: () => context.pushNamed(AppRoutes.experimental),
                ),
                MoreTile(
                  icon: Icons.history_outlined,
                  title: l10n.changelogTitle,
                  onTap: () => context.pushNamed(AppRoutes.changelog),
                ),
                MoreTile(
                  icon: Icons.bug_report_outlined,
                  title: l10n.moreBugReports,
                  // The count rides the same ETag-cached index the page reads;
                  // loaded once per session here, resynced by the list's own
                  // pull-to-refresh. Read through a Consumer rather than on the
                  // page's context: that refresh notifies while the bug list is
                  // pushed over this page, and only this trailing slot wants
                  // the number.
                  trailing: Consumer<BugTrackerCounter>(
                    builder: (context, counter, _) => BugReportCount(
                      counter: counter,
                      onLoad: counter.ensureLoaded,
                    ),
                  ),
                  onTap: () => context.pushNamed(AppRoutes.bugTracker),
                ),
                MoreTile(
                  icon: Icons.article_outlined,
                  title: l10n.appLogs,
                  onTap: () => context.pushNamed(AppRoutes.log),
                ),
                MoreTile(
                  icon: Icons.developer_mode_outlined,
                  title: l10n.moreDeveloper,
                  onTap: () => context.pushNamed(AppRoutes.developer),
                ),
                // Directly under the page it dumps. Everything a report needs
                // is on that page already, and it was still being retyped row by
                // row — this sends the whole thing, plus the log that explains
                // it, and hands back one link.
                const DiagnosticsDumpTile(),
              ],
            ),
            SectionHeader(l10n.moreSectionLinks),
            MoreLinkGrid(
              items: [
                (
                  icon: Icons.crisis_alert_outlined,
                  title: l10n.moreCwaEew,
                  host: 'eew.exptech.dev',
                  url: 'https://eew.exptech.dev/',
                ),
                (
                  icon: Icons.sensors_outlined,
                  title: l10n.moreTremReport,
                  host: 'report.exptech.dev',
                  url: 'https://report.exptech.dev/',
                ),
                (
                  icon: Icons.smart_display_outlined,
                  title: l10n.moreYoutube,
                  host: 'youtube.com/@exptechtw',
                  url: 'https://www.youtube.com/@exptechtw',
                ),
                // Social accounts, right under YouTube — the same 官方/粉專
                // distinction the accounts make against fan pages. Material has
                // no Threads or Instagram glyph (and the house rule is built-in
                // Icons only), so the @ stands in for the handle and the camera
                // for the photo feed.
                (
                  icon: Icons.alternate_email_outlined,
                  title: l10n.moreThreads,
                  host: 'threads.com/@dpip_tw',
                  url: 'https://www.threads.com/@dpip_tw',
                ),
                (
                  icon: Icons.photo_camera_outlined,
                  title: l10n.moreInstagram,
                  host: 'instagram.com/dpip_tw',
                  url: 'https://www.instagram.com/dpip_tw/',
                ),
                (
                  icon: Icons.facebook_outlined,
                  title: l10n.moreFacebook,
                  host: 'exptech.com.tw/dpip_tw_FB',
                  url: 'https://exptech.com.tw/dpip_tw_FB',
                ),
                (
                  icon: Icons.groups_outlined,
                  title: l10n.moreGithub,
                  host: 'github.com/ExpTechTW',
                  url: 'https://github.com/ExpTechTW',
                ),
                (
                  icon: Icons.code_outlined,
                  title: l10n.moreSourceCode,
                  host: 'github.com/ExpTechTW/DPIP',
                  url: 'https://github.com/ExpTechTW/DPIP',
                ),
              ],
            ),
            // Both stores shown side by side — DPIP is cross-platform.
            SectionHeader(l10n.moreSectionApp),
            MoreLinkGrid(
              items: [
                (
                  icon: Icons.android,
                  title: l10n.moreGooglePlay,
                  host: 'play.google.com',
                  url: 'https://play.google.com/store/apps/details?id=com.exptech.dpip',
                ),
                (
                  icon: Icons.apple,
                  title: l10n.moreAppStore,
                  host: 'apps.apple.com',
                  url: 'https://apps.apple.com/tw/app/dpip/id6468026362',
                ),
              ],
            ),
            // The bleeding-edge builds, one per store, each with its own opt-in.
            SectionHeader(l10n.moreSectionBeta),
            MoreLinkGrid(
              items: [
                (
                  icon: Icons.android,
                  title: l10n.moreAndroidBeta,
                  host: 'play.google.com',
                  url: 'https://play.google.com/apps/testing/com.exptech.dpip',
                ),
                (
                  icon: Icons.apple,
                  title: l10n.moreTestFlight,
                  host: 'testflight.apple.com',
                  url: 'https://testflight.apple.com/join/8aPWtOxk',
                ),
              ],
            ),
            // The people who make DPIP run — the same list as the README.
            SectionHeader(l10n.moreSectionPartners),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                l10n.morePartnersNote,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            MoreLinkGrid(
              items: [
                (
                  icon: Icons.business_outlined,
                  title: l10n.morePartnerGeoscience,
                  host: 'geoscience.com.tw',
                  url: 'https://www.geoscience.com.tw/',
                ),
                (
                  icon: Icons.cloud_outlined,
                  title: l10n.morePartnerTwds,
                  host: 'twds.com.tw',
                  url: 'https://www.twds.com.tw/',
                ),
                (
                  icon: Icons.public_outlined,
                  title: l10n.morePartnerThinktron,
                  host: 'thinktronltd.com',
                  url: 'https://www.thinktronltd.com/',
                ),
                (
                  icon: Icons.memory_outlined,
                  title: l10n.morePartnerJimsun,
                  host: 'jimsun-embedded.blogspot.com',
                  url: 'https://jimsun-embedded.blogspot.com/?m=1',
                ),
              ],
            ),
            SectionHeader(l10n.moreSectionAbout),
            MoreGroup(
              children: [
                MoreLinkTile(
                  icon: Icons.gavel_outlined,
                  title: l10n.termsOfService,
                  host: 'exptech.com.tw',
                  url: 'https://exptech.com.tw/tos',
                ),
                MoreTile(
                  icon: Icons.inventory_2_outlined,
                  title: l10n.openSourceLicenses,
                  accent: false,
                  // Flutter's built-in license viewer — no third-party package.
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'DPIP',
                  ),
                ),
                MoreLinkTile(
                  icon: Icons.help_outline,
                  title: l10n.faq,
                  host: 'exptech.com.tw',
                  url: 'https://exptech.com.tw',
                ),
              ],
            ),
            const DataSourceAttributions(),
          ],
        ),
      ),
    );
  }
}
