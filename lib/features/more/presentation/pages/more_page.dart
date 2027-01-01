import 'dart:async';

import 'package:dpip/app/theme/app_caution.dart';
import 'package:dpip/app/theme/app_gold.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/account/account_controller.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/town.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/meshtastic/mesh_unread.dart';
import 'package:dpip/features/bug_tracker/bug_tracker_counter.dart';
import 'package:dpip/core/network/endpoint_health.dart';
import 'package:dpip/core/network/status_page_monitor.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/eew_cwa_only_settings.dart';
import 'package:dpip/core/settings/eew_spoken_announcement_settings.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/more/domain/developer_note.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/default_map_layer_ui.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/shared/diagnostics/dump_action.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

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
            // Under the header, above the hero cards, and only while there is a
            // year to look back on: December reviews the one ending, January the
            // one just ended.
            const _YearReviewBanner(),
            // The four cards above the menu, one block: version fills the left
            // half of the line, support takes the top half of the right column,
            // and Discord and announcements split the bottom half of it.
            const _HeroCards(),
            // The project's own site, above the menu rather than in the links
            // list: that list is where people look for a specific service
            // (EEW, reports, social accounts), and the site is the one
            // destination that is about the project as a whole. Its tinted
            // card is what makes it stand out from the rows.
            const _WebsiteCallout(),
            // Straight under the support callout: the developers' current
            // word, tracked in Dart rather than ARB because it moves faster
            // than a release cycle.
            const _DeveloperNoteCard(),
            if (accountSignInOffered) ...[
              SectionHeader(l10n.moreSectionAccount),
              const _MoreGroup(children: [_AccountTile()]),
            ],
            SectionHeader(l10n.moreSectionRegion),
            _MoreGroup(
              children: [
                const _SavedRegionsTile(),
                _SaveNote(l10n: l10n),
              ],
            ),
            SectionHeader(l10n.moreSectionNotify),
            // Heading the notification group: a township set by hand decides
            // every alert this device gets, so the group says so until
            // dismissed — and again a week after each dismissal.
            if (manualTown != null && locationMode.showsWarning)
              _ManualLocationWarning(town: manualTown),
            _MoreGroup(
              children: [
                _MoreTile(
                  icon: Icons.notifications_outlined,
                  title: l10n.notifySettingsMenu,
                  // Stays while the location is set by hand, dismissed warning
                  // or not: the row whose page leads with the way back.
                  caution: manualTown != null,
                  onTap: () => context.pushNamed(AppRoutes.notifySettings),
                ),
                // Kept beside the notification settings: when an alert does not
                // arrive, the grant is the first thing to check.
                _MoreTile(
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
            _MoreGroup(
              children: [
                _MoreTile(
                  icon: Icons.translate_outlined,
                  title: l10n.languageSettings,
                  onTap: () => context.pushNamed(AppRoutes.language),
                ),
                _MoreTile(
                  icon: Icons.brightness_6_outlined,
                  title: l10n.displaySettings,
                  onTap: () => context.pushNamed(AppRoutes.display),
                ),
                _MoreTile(
                  icon: mapLayer.icon,
                  title: l10n.defaultMapLayerSettings,
                  subtitle: mapLayer.label(l10n),
                  onTap: () => context.pushNamed(AppRoutes.defaultMapLayer),
                ),
                _MoreTile(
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
            _MoreGroup(
              children: [
                _MoreTile(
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
              _MoreGroup(
                children: [
                  _MoreTile(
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
            _MoreGroup(
              children: [
                // Always listed: the page itself decides which options this
                // device sees, and which wait for the Developer page's unlock.
                _MoreTile(
                  icon: Icons.science_outlined,
                  title: l10n.experimentalFeatures,
                  onTap: () => context.pushNamed(AppRoutes.experimental),
                ),
                _MoreTile(
                  icon: Icons.history_outlined,
                  title: l10n.changelogTitle,
                  onTap: () => context.pushNamed(AppRoutes.changelog),
                ),
                _MoreTile(
                  icon: Icons.bug_report_outlined,
                  title: l10n.moreBugReports,
                  // The count rides the same ETag-cached index the page reads;
                  // loaded once per session here, resynced by the list's own
                  // pull-to-refresh. Read through a Consumer rather than on the
                  // page's context: that refresh notifies while the bug list is
                  // pushed over this page, and only this trailing slot wants
                  // the number.
                  trailing: Consumer<BugTrackerCounter>(
                    builder: (context, counter, _) => _BugReportCount(
                      counter: counter,
                      onLoad: counter.ensureLoaded,
                    ),
                  ),
                  onTap: () => context.pushNamed(AppRoutes.bugTracker),
                ),
                _MoreTile(
                  icon: Icons.article_outlined,
                  title: l10n.appLogs,
                  onTap: () => context.pushNamed(AppRoutes.log),
                ),
                _MoreTile(
                  icon: Icons.developer_mode_outlined,
                  title: l10n.moreDeveloper,
                  onTap: () => context.pushNamed(AppRoutes.developer),
                ),
                // Directly under the page it dumps. Everything a report needs
                // is on that page already, and it was still being retyped row by
                // row — this sends the whole thing, plus the log that explains
                // it, and hands back one link.
                const _DumpTile(),
              ],
            ),
            SectionHeader(l10n.moreSectionLinks),
            _MoreLinkGrid(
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
            _MoreLinkGrid(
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
            _MoreLinkGrid(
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
            _MoreLinkGrid(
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
            _MoreGroup(
              children: [
                _MoreLinkTile(
                  icon: Icons.gavel_outlined,
                  title: l10n.termsOfService,
                  host: 'exptech.com.tw',
                  url: 'https://exptech.com.tw/tos',
                ),
                _MoreTile(
                  icon: Icons.inventory_2_outlined,
                  title: l10n.openSourceLicenses,
                  accent: false,
                  // Flutter's built-in license viewer — no third-party package.
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'DPIP',
                  ),
                ),
                _MoreLinkTile(
                  icon: Icons.help_outline,
                  title: l10n.faq,
                  host: 'exptech.com.tw',
                  url: 'https://exptech.com.tw',
                ),
              ],
            ),
            const _DataSourceAttributions(),
          ],
        ),
      ),
    );
  }
}

class _DataSourceAttributions extends StatelessWidget {
  const _DataSourceAttributions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.62);
    final sources = [
      l10n.dataSourceTremNet,
      l10n.dataSourceCwa,
      l10n.dataSourceJma,
      l10n.dataSourceNcdr,
      l10n.dataSourceEcmwf,
      l10n.dataSourceNoaaGfs,
      l10n.dataSourceGovernmentOpenData,
      l10n.dataSourceOpenStreetMap,
      l10n.dataSourceNasaMoon,
    ];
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
          Text(
            l10n.moreDataSources,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final source in sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                      child: const SizedBox.square(dimension: 3),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      source,
                      style: theme.textTheme.labelSmall?.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Color _cardSurface(ColorScheme colors) => colors.brightness == Brightness.dark
    ? colors.surfaceContainer
    : colors.surfaceContainerLow;

BorderSide _cardBorderSide(ColorScheme colors) => BorderSide(
  color: colors.outlineVariant.withValues(
    alpha: colors.brightness == Brightness.dark ? 0.34 : 0.52,
  ),
  width: 0.8,
);

ShapeBorder _cardShape(ColorScheme colors, {Color? borderColor}) =>
    RoundedRectangleBorder(
      borderRadius: AppRadius.large,
      side: borderColor == null
          ? _cardBorderSide(colors)
          : BorderSide(color: borderColor, width: 0.8),
    );

/// Calm single-accent squircle backing for settings and link row icons.
///
/// In-app destinations use a subtle primary wash (matching the Data hub and
/// astronomy readings); external links pass `accent: false` for a quieter
/// neutral surface so the two tiers separate without introducing extra hues.
class _MoreIconChip extends StatelessWidget {
  const _MoreIconChip({
    required this.icon,
    this.accent = true,
    this.size = 34,
    this.iconSize = 18,
  });

  final IconData icon;
  final bool accent;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final fill = accent
        ? colors.primary.withValues(alpha: isDark ? 0.14 : 0.09)
        : colors.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.62 : 0.72,
          );
    final fg = accent ? colors.primary : colors.onSurfaceVariant;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: AppRadius.small),
        child: Icon(icon, size: iconSize, color: fg),
      ),
    );
  }
}

class _MoreGroup extends StatelessWidget {
  const _MoreGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 0.8,
            indent: AppSpacing.lg + 34 + AppSpacing.md,
            endIndent: AppSpacing.lg,
            color: colors.outlineVariant.withValues(
              alpha: isDark ? 0.30 : 0.45,
            ),
          ),
        );
      }
      rows.add(children[i]);
    }
    // Material (not DecoratedBox) so ListTile ink paints on this ancestor —
    // a colored DecoratedBox between tile and Material asserts in debug. One
    // Material for the whole card is all it takes: every row's ink comes from
    // a ListTile or a button, so the splash is bounded by its own InkWell and
    // clipped by this card's rounded rect either way — a transparent Material
    // per row would host nothing this one does not.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Material(
        color: _cardSurface(colors),
        shape: _cardShape(colors),
        clipBehavior: Clip.antiAlias,
        child: Column(children: rows),
      ),
    );
  }
}

/// Data for one compact external link card in [_MoreLinkGrid].
typedef _LinkEntry = ({IconData icon, String title, String host, String url});

/// Two-column Bento grid of external destination cards.
///
/// Uses [IntrinsicHeight] per pair rather than a fixed-extent [GridView] so
/// cards stay equal height in each row while growing naturally at larger text
/// scales without clipping or overflow.
class _MoreLinkGrid extends StatelessWidget {
  const _MoreLinkGrid({required this.items});

  final List<_LinkEntry> items;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: AppSpacing.sm));
      final first = items[i];
      final second = i + 1 < items.length ? items[i + 1] : null;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _MoreLinkCard(entry: first)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: second == null
                    ? const SizedBox.shrink()
                    : _MoreLinkCard(entry: second),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(children: rows),
    );
  }
}

class _MoreLinkCard extends StatelessWidget {
  const _MoreLinkCard({required this.entry});

  final _LinkEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: _cardSurface(colors),
      shape: _cardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(context, entry.url),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _MoreIconChip(
                    icon: entry.icon,
                    accent: false,
                    size: 32,
                    iconSize: 17,
                  ),
                  const Spacer(),
                  Icon(
                    Icons.open_in_new,
                    size: 14,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.55),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Text(
                entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The reminder that the location is set by hand, heading the notification
/// group.
///
/// Yellow, not red: nothing is broken, the user chose this. But the township
/// decides every alert the device gets, so the card names it, says what that
/// means and offers the way back. Its close button only quiets it for
/// [LocationMode.warningSnooze]; tapping the card opens the location settings.
class _ManualLocationWarning extends StatelessWidget {
  const _ManualLocationWarning({required this.town});

  final Town town;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final ink = AppCaution.onContainer(context);
    final isDark = theme.colorScheme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        color: AppCaution.container(context),
        shape: _cardShape(
          theme.colorScheme,
          borderColor: ink.withValues(alpha: isDark ? 0.28 : 0.22),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.pushNamed(AppRoutes.locationMode),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Icon(Icons.warning_amber_rounded, color: ink),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          l10n.locationModeManualBanner(town.fullName),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ink,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: ink,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _switchToAuto(context),
                        icon: const Icon(Icons.gps_fixed),
                        label: Text(l10n.locationModeSwitchToAuto),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.locationModeWarningDismiss(
                    LocationMode.warningSnooze.inDays,
                  ),
                  color: ink,
                  icon: const Icon(Icons.close),
                  onPressed: () =>
                      context.read<LocationMode>().dismissWarning(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> _switchToAuto(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).locationModeSwitchedToAuto;
    await context.read<LocationMode>().setAuto();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// A navigable row into an in-app screen — leading icon, title, chevron.
/// The ExpTech account row, with who is signed in.
class _AccountTile extends StatefulWidget {
  const _AccountTile();

  @override
  State<_AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends State<_AccountTile> {
  @override
  void initState() {
    super.initState();
    unawaited(context.read<AccountController>().load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = context.watch<AccountController>();
    return _MoreTile(
      icon: Icons.account_circle_outlined,
      title: l10n.accountTitle,
      // Nothing until the saved sign-in is read, rather than a "not signed in"
      // that turns out to be wrong a moment later.
      subtitle: controller.isLoaded
          ? controller.account?.label ?? l10n.accountSignedOut
          : null,
      onTap: () => context.pushNamed(AppRoutes.account),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.alert = false,
    this.caution = false,
    this.accent = true,
    this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Marks the row with a yellow exclamation mark: not broken, but set in a
  /// way the user should keep in mind — the location set by hand.
  final bool caution;

  /// Marks the row with the same dot the shell uses, for something the user
  /// should act on. Off for every row that is merely a destination.
  final bool alert;

  /// Uses the subtle primary squircle wash by default; set false for quieter
  /// metadata rows (such as legal/license links) so they pair with external
  /// rows inside the same group.
  final bool accent;

  /// Replaces the chevron. A row that *does* something rather than going
  /// somewhere passes its own — a chevron on it promises a page that never
  /// opens.
  final Widget? trailing;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final chip = _MoreIconChip(icon: icon, accent: accent);
    final Widget leading;
    if (caution) {
      leading = Badge(
        backgroundColor: AppCaution.container(context),
        label: Semantics(
          label: AppLocalizations.of(context).locationModeManualBadge,
          child: Icon(
            Icons.priority_high_rounded,
            size: 12,
            color: AppCaution.onContainer(context),
          ),
        ),
        child: chip,
      );
    } else {
      leading = alert ? Badge(child: chip) : chip;
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 2,
      ),
      horizontalTitleGap: AppSpacing.md,
      leading: leading,
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
      trailing:
          trailing ??
          Icon(
            Icons.chevron_right,
            size: 20,
            color: colors.onSurfaceVariant.withValues(alpha: 0.65),
          ),
      onTap: onTap,
    );
  }
}

class _SavedRegionsTile extends StatefulWidget {
  const _SavedRegionsTile();

  @override
  State<_SavedRegionsTile> createState() => _SavedRegionsTileState();
}

class _SavedRegionsTileState extends State<_SavedRegionsTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final saved = context.select<RegionStore, List<String>>(
      (store) => store.savedCodes,
    );
    final canAdd = saved.length < RegionStore.maxSaved;

    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 2,
          ),
          horizontalTitleGap: AppSpacing.md,
          leading: const _MoreIconChip(icon: Icons.pin_drop_outlined),
          title: Text(
            l10n.regionManageTitle,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(fontWeight: FontWeight.w500),
          ),
          trailing: Icon(
            _expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            size: 20,
            color: colors.onSurfaceVariant.withValues(alpha: 0.65),
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              children: [
                if (saved.isEmpty)
                  _SavedRegionEmpty(message: l10n.regionEmpty)
                else
                  for (final code in saved)
                    _SavedRegionRow(
                      code: code,
                      onTap: () => _showRegionActions(context, code),
                    ),
                if (canAdd) ...[
                  if (saved.isNotEmpty) const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.pushNamed(
                        AppRoutes.regionSelect,
                        queryParameters: const {'returnToMore': '1'},
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.regionAddButton),
                    ),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.regionSelectCount(
                          saved.length,
                          RegionStore.maxSaved,
                        ),
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          crossFadeState: _expanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
          sizeCurve: Curves.easeOut,
        ),
      ],
    );
  }

  Future<void> _showRegionActions(BuildContext context, String code) async {
    final directory = context.read<TownDirectory>();
    final town = directory.byCode(code);
    final title = town == null ? code : '${town.cityName} ${town.townName}';
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title)),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(AppLocalizations.of(context).regionEdit),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.pushNamed(
                  AppRoutes.regionSelect,
                  queryParameters: {'replace': code, 'returnToMore': '1'},
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(
                MaterialLocalizations.of(context).deleteButtonTooltip,
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.read<RegionStore>().removeSaved(code);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: Text(MaterialLocalizations.of(context).cancelButtonLabel),
              onTap: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }
}

class _SavedRegionRow extends StatelessWidget {
  const _SavedRegionRow({required this.code, required this.onTap});

  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final directory = context.read<TownDirectory>();
    final town = directory.byCode(code);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
      leading: const Icon(Icons.location_on_outlined),
      title: Text(town?.townName ?? code),
      subtitle: Text(town?.cityName ?? ''),
      trailing: const Icon(Icons.more_horiz),
      onTap: onTap,
    );
  }
}

// The relationship note: alerts follow GPS, saved regions only change the
// home screen. Rendered as a bold slogan row inside the Region group, right
// under the saved-regions row — reads at a glance, no second card.
class _SaveNote extends StatelessWidget {
  const _SaveNote({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm + 2,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                Icons.location_on_outlined,
                size: 18,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.regionSaveNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedRegionEmpty extends StatelessWidget {
  const _SavedRegionEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The project's website, as a full-width tinted card above the menu.
///
/// Deliberately not a `_MoreLinkTile`: five link rows read as a list of
/// destinations, and the official site should not be one row among them.
class _WebsiteCallout extends StatelessWidget {
  const _WebsiteCallout();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        color: colors.primaryContainer,
        shape: _cardShape(
          colors,
          borderColor: colors.primary.withValues(alpha: isDark ? 0.28 : 0.20),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openExternalLink(context, 'https://exptech.dev/'),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 34,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.onPrimaryContainer.withValues(
                        alpha: isDark ? 0.14 : 0.10,
                      ),
                      borderRadius: AppRadius.small,
                    ),
                    child: Icon(
                      Icons.language_outlined,
                      size: 19,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.moreWebsiteTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'exptech.dev',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onPrimaryContainer.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.open_in_new,
                  size: 16,
                  color: colors.onPrimaryContainer.withValues(alpha: 0.72),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row that opens an external website in the browser — leading icon, title,
/// the host as a subtitle (so the destination is visible), and an
/// open-in-new affordance.
class _MoreLinkTile extends StatelessWidget {
  const _MoreLinkTile({
    required this.icon,
    required this.title,
    required this.host,
    required this.url,
  });

  final IconData icon;
  final String title;
  final String host;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 2,
      ),
      horizontalTitleGap: AppSpacing.md,
      leading: _MoreIconChip(icon: icon, accent: false),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        host,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.open_in_new,
        size: 16,
        color: colors.onSurfaceVariant.withValues(alpha: 0.65),
      ),
      onTap: () => _open(context),
    );
  }

  Future<void> _open(BuildContext context) => openExternalLink(context, url);
}

/// The four cards above the menu in one block — version fills the left half
/// full-height, support the top half of the right column, and Discord and
/// announcements split the bottom half of it.
///
/// The heights are fixed so the two columns meet exactly: the block's height
/// is set on the row, each right-column card gets its share of the remaining
/// space after the solder gaps, and the version card centers its content in
/// what is left. Anything textural here would only invite overflow, so the
/// cards are kept to icon-plus-word constructions.
class _HeroCards extends StatelessWidget {
  const _HeroCards();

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
            child: SizedBox(
              height: _versionHeight,
              child: const _VersionCard(),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              children: const [
                SizedBox(height: _smallCardHeight, child: _DiscordCallout()),
                SizedBox(height: AppSpacing.xs),
                SizedBox(height: _smallCardHeight, child: _AnnouncementCard()),
                SizedBox(height: AppSpacing.xs),
                SizedBox(height: _smallCardHeight, child: _StatusCard()),
                SizedBox(height: AppSpacing.xs),
                SizedBox(height: _smallCardHeight, child: _SupportCallout()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The year-in-review entry, above the hero cards.
///
/// Shown in December (the year being reviewed is the one ending) and January
/// (the one just ended), and nowhere else: a review of a year still in progress
/// is a moving target, and a banner that stayed all year would be permanently
/// in the way of the menu.
class _YearReviewBanner extends StatelessWidget {
  const _YearReviewBanner();

  @override
  Widget build(BuildContext context) {
    final now = AppTime.utc8;
    final year = switch (now.month) {
      12 => now.year,
      1 => now.year - 1,
      _ => null,
    };
    if (year == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final ink = scheme.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.medium,
          onTap: () => context.pushNamed(
            AppRoutes.yearReview,
            queryParameters: {'year': '$year'},
          ),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: AppRadius.medium,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [scheme.primaryContainer, scheme.tertiaryContainer],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_outlined, color: ink),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.yearReviewTitle(year),
                          style: textTheme.titleMedium?.copyWith(color: ink),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          l10n.yearReviewBannerSubtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: ink.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The developers' current word, right under the support callout.
///
/// A quiet flat card, one step below the hero column: it asks nothing and it
/// is not an entry point, so it carries the same neutral surface as the
/// announcement card but none of its link affordance. The copy lives in
/// [developerNoteFor] — Dart, not ARB, because a note about a live incident
/// is outdated by the time an ARB change reaches a store build.
class _DeveloperNoteCard extends StatelessWidget {
  const _DeveloperNoteCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final note = developerNoteFor(Localizations.localeOf(context).toString());
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        color: _cardSurface(colors),
        shape: _cardShape(colors),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.surfaceContainerHighest,
                    ),
                    child: Icon(
                      Icons.chat_bubble_outline,
                      color: colors.onSurfaceVariant,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          note.date,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                note.body,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page's primary call to action.
///
/// DPIP carries no ads, so this is the only thing on the page actually asking
/// the user for something. It is painted in [AppGold] — the one colour in the
/// app from outside the [ColorScheme], because a card tinted from the same seed
/// as everything else reads as another menu row, whatever weight it is given.
/// Gold is what makes it read as *paid*.
///
/// It shares the row construction of the two cards under it — badge, label,
/// trailing arrow — so the right column reads as one aligned stack; the
/// ranking is carried by the gold alone, rendered flat: a warm champagne
/// fill, a hairline along the edge, and a filled badge holding the most
/// saturated step.
class _SupportCallout extends StatelessWidget {
  const _SupportCallout();

  /// The hairline's alpha, formerly sampled from a repeating controller that
  /// nothing listened to — no `AnimatedBuilder`, no listener, no `setState`.
  /// The controller pumped frames for as long as this page was mounted and the
  /// border never animated once: `build` read `.value` at whatever phase the
  /// sine happened to be in, so a cold first build drew the 0.55 lower bound
  /// and every later rebuild (theme, locale, an unread-count change) froze an
  /// arbitrary brighter edge until the next one. 0.55 is the resting value
  /// that was, and the only one the card reliably showed.
  static const double _edgeAlpha = 0.55;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final gold = AppGold.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gold.fill,
        borderRadius: AppRadius.large,
        border: Border.all(color: gold.edge.withValues(alpha: _edgeAlpha)),
        // No gradient: the card sits on the same tonal plane as its two
        // neighbours, and the ranking is carried by the gold colour alone —
        // the badge is what reads as paid, not the sheen.
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.large,
          onTap: () => context.pushNamed(AppRoutes.sponsor),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                // Filled, not outlined: the one active affordance on a page
                // whose every other row is an outlined icon.
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: gold.badge,
                  ),
                  child: Icon(Icons.favorite, color: gold.onBadge, size: 19),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.sponsorTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: gold.ink,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.chevron_right,
                  size: 14,
                  color: gold.ink.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The page's second call to action, directly under [_SupportCallout].
///
/// Deliberately one step down: the same badge-and-label row as the callout
/// above, but a flat secondary container with no gradient and no shadow. That
/// is what makes the ranking legible — if this card also glowed, neither would
/// lead.
class _DiscordCallout extends StatelessWidget {
  const _DiscordCallout();

  static const String _url = 'https://exptech.com.tw/dc';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Material(
      color: colors.secondaryContainer,
      shape: _cardShape(
        colors,
        borderColor: colors.secondary.withValues(alpha: isDark ? 0.28 : 0.20),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(context, _url),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.secondary,
                ),
                child: Icon(Icons.discord, color: colors.onSecondary, size: 19),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.moreDiscord,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.open_in_new,
                size: 14,
                color: colors.onSecondaryContainer.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The news entry, directly under the two calls to action.
///
/// Not a call to action — it asks nothing of the user — so it carries none of
/// their weight: a flat neutral card, no gradient, no glow. It stays at the
/// top anyway, because announcements are how ExpTech reaches everyone at
/// once, and the row it replaced sat four deep in the links list.
class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard();

  static const String _url = 'https://announcement.exptech.com.tw/';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: _cardSurface(colors),
      shape: _cardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(context, _url),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surfaceContainerHighest,
                ),
                child: Icon(
                  Icons.campaign_outlined,
                  color: colors.onSurfaceVariant,
                  size: 19,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.moreAnnouncements,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.open_in_new,
                size: 14,
                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bug-tracker tile's trailing count — the number of open threads the
/// tracker index reports, in GitHub's speech-bubble-plus-number shape. Null
/// while loading or after a failure: an unreachable tracker must not read as
/// "no bugs", and a missing count draws the plain chevron instead.
class _BugReportCount extends StatelessWidget {
  const _BugReportCount({required this.counter, required this.onLoad});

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
class _StatusCard extends StatelessWidget {
  const _StatusCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
      color: _cardSurface(colors),
      shape: _cardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLink(
          context,
          statusPageUrl(Localizations.localeOf(context)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Badge(
                isLabelVisible: alert,
                smallSize: 7,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surfaceContainerHighest,
                  ),
                  child: Icon(
                    Icons.dns_outlined,
                    color: colors.onSurfaceVariant,
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.moreServerStatus,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.open_in_new,
                size: 14,
                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// This install's identity — the logo, the label, and which train it belongs
/// to — sized to lead the block.
///
/// A DPIP label is either a plain `X.Y` (a release, `26.1`) or a weekly
/// snapshot name (`26w33b`), and the two answer different questions: a release
/// is what the stores ship, a snapshot is what a tester runs between them.
/// Naming the current one here means a bug report can quote itself without
/// digging through settings, and a tester looking at a lagging device can see
/// at a glance which of the two trains it is sitting on.
///
/// The distinction is made by shape, not by lookup: the version string *is*
/// the channel under the current scheme (a release label is `\d+\.\d+`, a
/// snapshot is anything else).
///
/// The layout borrows the phone's "About" page voice — the mark small at the
/// top, and the version number as the thing the eye lands on — so the number,
/// not the card, is what reads first. The card itself is flat, one tonal
/// surface like the three cards across from it, and carries no gradient of its
/// own: the only colour beyond text and badge is the [ShaderMask] gradient the
/// number is painted in.
class _VersionCard extends StatefulWidget {
  const _VersionCard();

  @override
  State<_VersionCard> createState() => _VersionCardState();
}

class _VersionCardState extends State<_VersionCard> {
  /// A release label is a plain `major.minor`; every other shape (`26w33b`,
  /// `dev`, a local build) is a snapshot.
  static final RegExp _releaseLabel = RegExp(r'^\d+\.\d+$');

  /// Stable = green, snapshot = orange — the same pairing the changelog's
  /// release/production chips carry, so the badge and the entry it leads to
  /// agree without any logic in between.
  static const Color _stableColor = Color(0xFF2E7D32);
  static const Color _snapshotColor = Color(0xFFEF6C00);

  /// The contributors of the release this build answers for. A build that no
  /// published release names yet (a local/dev build, or a snapshot newer than
  /// the fetched page) falls back to the newest note's contributors — the
  /// closest published record — so the card is never bare once any note has
  /// been fetched. Empty only when the fetch itself fails.
  List<ReleaseContributor> _contributors = const [];

  /// Whether the avatar slot shows a skeleton. True from the first frame and
  /// **stays true when the fetch fails**: a failed request is indistinguishable
  /// from a slow one to the reader, and collapsing the slot would move the
  /// badge row and make the card feel broken — so the placeholder persists
  /// until real data replaces it.
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadContributors();
  }

  Future<void> _loadContributors() async {
    final result = await context.read<ChangelogRepository>().releases(page: 1);
    if (!mounted) return;
    setState(() {
      // Failure keeps the skeleton: `_loading` stays true, and the strip
      // below renders the placeholder instead of collapsing.
      switch (result) {
        case Ok(:final value):
          _loading = false;
          _contributors = _contributorsFor(value, AppBuild.label);
        case Err():
          Log.debug(
            'version card contributors: fetch failed: '
            '${result.failureOrNull}',
          );
      }
    });
  }

  List<ReleaseContributor> _contributorsFor(
    List<ReleaseNote> notes,
    String label,
  ) {
    for (final note in notes) {
      if (_isCurrent(note, label)) return contributorsFromBody(note.body);
    }
    if (notes.isEmpty) return const [];
    // No released note names this build (a dev/local label, or a snapshot
    // newer than this page) — fall back to the newest note's record. Newest
    // by publish time, not list position: a page's order is the API's to
    // promise, and the card must not depend on it.
    final newest = notes.reduce(
      (a, b) => a.publishedAt.isAfter(b.publishedAt) ? a : b,
    );
    return contributorsFromBody(newest.body);
  }

  /// Whether a release answers for the running [label]. Mirrors the version
  /// notes page's match (tag or name, `v` stripped) so both pages agree on
  /// which entry is "current" without sharing state.
  static bool _isCurrent(ReleaseNote note, String label) {
    final tag = note.tagName.replaceFirst(_vPrefix, '');
    final name = note.name.replaceFirst(_vPrefix, '');
    return tag == label || name == label;
  }

  /// Compiled once — `_isCurrent` runs per fetched note, and every inline
  /// `RegExp(...)` compiles a fresh pattern (same reasoning as the changelog
  /// page's copy).
  static final RegExp _vPrefix = RegExp(r'^v');

  /// The number's gradient, derived from the version string itself so every
  /// build wears its own colours — 26w34a is one pair, 26w34b another — and
  /// any one build stays stable across reloads. Two hues off the golden
  /// angle (137.5°) harmonise regardless of the hash's starting point; the
  /// lightness flips with the theme so the glyphs read on the card surface.
  static List<Color> _hashGradient(String seed, Brightness brightness) {
    var h = 7;
    for (final rune in seed.runes) {
      h = (h * 31 + rune) & 0x7fffffff;
    }
    final base = h % 360;
    const saturation = 0.62;
    final light = brightness == Brightness.dark ? 0.70 : 0.46;
    return [
      HSLColor.fromAHSL(1, base.toDouble(), saturation, light).toColor(),
      HSLColor.fromAHSL(
        1,
        (base + 137.508) % 360,
        saturation,
        light - 0.10,
      ).toColor(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = AppBuild.label;
    final stable = _releaseLabel.hasMatch(label);
    final typeColor = stable ? _stableColor : _snapshotColor;
    final train = AppBuild.train;
    return Material(
      color: _cardSurface(colors),
      shape: _cardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: AppRadius.large,
        onTap: () => context.pushNamed(AppRoutes.versionNotes),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.small,
                    child: Image.asset(
                      'assets/DPIP.png',
                      width: 36,
                      height: 36,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DPIP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          l10n.moreTagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                ],
              ),
              const Spacer(),
              // Gradient number, not a plain rect fill: the one stroke of
              // colour the flat card permits. White under srcIn — the gradient
              // takes over the glyphs entirely. FittedBox keeps it on one line
              // on narrow phones so the fixed-height card never overflows.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: ShaderMask(
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _hashGradient(train, theme.brightness),
                  ).createShader(rect),
                  child: Text(
                    train,
                    maxLines: 1,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      height: 1,
                    ),
                  ),
                ),
              ),
              // Fine print below the number: a snapshot is named for the week
              // it was cut, so it prints its own label; a release's label is
              // identical to the train above, so it prints the platform's
              // recorded version instead (what Settings → app shows).
              const SizedBox(height: 2),
              Text(
                stable ? (AppBuild.platformVersion ?? train) : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_loading || _contributors.isNotEmpty) ...[
                // The strip sits between the fine-print version and the
                // type badge — a band of faces under the number. While the
                // fetch is in flight the slot is reserved by a skeleton, so
                // the badge row below never jumps when the avatars land.
                _loading
                    ? const _AvatarSkeleton()
                    : _ContributorStack(contributors: _contributors),
                const SizedBox(height: AppSpacing.sm),
              ],
              // Same treatment as the changelog's type chip: tinted wash,
              // hairline of the same hue, coloured label — not a solid fill,
              // which is the one marker the changelog never uses. The badge
              // is followed by the day the build was cut.
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: typeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: typeColor.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        stable
                            ? l10n.moreVersionStable
                            : l10n.moreVersionSnapshot,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: typeColor,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                  if (AppBuild.buildDate.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.sm),
                    // A snapshot's date can outgrow the narrow card, so the
                    // stamp yields rather than overflow the row.
                    Flexible(
                      child: Text(
                        AppBuild.buildDate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The skeleton that reserves the contributor slot while the changelog fetch
/// is in flight — three dim circles at the stack's natural footprint, so the
/// card keeps its height from the first frame and the swap to real avatars
/// moves nothing below it.
class _AvatarSkeleton extends StatelessWidget {
  const _AvatarSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fill = colors.surfaceContainerHighest.withValues(alpha: 0.45);
    return SizedBox(
      width: 3 * _ContributorStack._extra + _ContributorStack._size,
      height: _ContributorStack._size,
      child: Stack(
        children: [
          for (var i = 0; i < 3; i++)
            Positioned(
              left: i * _ContributorStack._extra,
              child: Container(
                width: _ContributorStack._size - 4,
                height: _ContributorStack._size - 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: Border.all(color: _cardSurface(colors), width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A width-adaptive stack of contributor avatars for the version card.
///
/// Allocates as many avatars as the card's width offers — as the card is
/// narrow, the stack fits ~5 or 6 before the rest fold into a `+N` chip. Every
/// avatar loads its bytes through [ChangelogRepository.avatarBytes], so the
/// picture round-trips the app's ETag store just like the changelog's strip.
class _ContributorStack extends StatelessWidget {
  const _ContributorStack({required this.contributors});

  final List<ReleaseContributor> contributors;

  /// How much of each avatar the next one covers.
  static const double _overlap = 14;

  /// Avatar circle diameter, including the border.
  static const double _size = 30;

  /// Horizontal advance per avatar — size minus the overlap, so the far edge
  /// of each circle sits exactly under the previous one's border.
  static const double _extra = _size - _overlap;

  @override
  Widget build(BuildContext context) {
    if (contributors.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        // +N chip keeps its own width, counted after every full avatar.
        final chipWidth = _size - 4 + AppSpacing.xs;
        var shown = 1;
        // First avatar takes _size; each further one adds (size - overlap).
        var used = _size;
        while (shown < contributors.length &&
            used + _extra + chipWidth <= constraints.maxWidth) {
          used += _extra;
          shown++;
        }
        final hidden = contributors.length - shown;
        return SizedBox(
          width: used + (hidden > 0 ? chipWidth : 0),
          height: _size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < shown; i++)
                Positioned(
                  left: i * _extra,
                  child: _VersionAvatar(contributor: contributors[i]),
                ),
              if (hidden > 0)
                Positioned(
                  left: used + AppSpacing.xs,
                  child: _MoreChip(count: hidden),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One avatar circle on the version card — loads its bytes via the shared
/// changelog repository, then paints them; until then, the login's initial.
class _VersionAvatar extends StatefulWidget {
  const _VersionAvatar({required this.contributor});

  final ReleaseContributor contributor;

  @override
  State<_VersionAvatar> createState() => _VersionAvatarState();
}

class _VersionAvatarState extends State<_VersionAvatar> {
  MemoryImage? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bytes = await context.read<ChangelogRepository>().avatarBytes(
      widget.contributor.login,
    );
    if (!mounted) return;
    setState(() {
      _image = switch (bytes) {
        Ok(:final value) => MemoryImage(value),
        Err() => null,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: widget.contributor.login,
      child: GestureDetector(
        onTap: () async {
          final uri = Uri.tryParse(widget.contributor.htmlUrl);
          if (uri == null) return;
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
        child: Container(
          width: _ContributorStack._size,
          height: _ContributorStack._size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surfaceContainerHighest,
            border: Border.all(color: _cardSurface(colors), width: 2),
          ),
          child: CircleAvatar(
            radius: _ContributorStack._size / 2 - 2,
            backgroundColor: colors.surfaceContainerHighest,
            foregroundImage: _image,
            child: _image == null
                ? Text(
                    widget.contributor.login.isEmpty
                        ? '?'
                        : widget.contributor.login[0].toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// The `+N` tail for avatars the card's width could not hold.
class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: _ContributorStack._size - 4,
      height: _ContributorStack._size - 4,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceContainerHighest,
        border: Border.all(color: _cardSurface(colors), width: 2),
      ),
      child: Text(
        '+$count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 10,
          color: colors.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Uploads the diagnostics and the log, and shows the link.
///
/// Stateful only to hold the spinner: the collection reads a dozen subsystems
/// and the upload is a round trip, so without one the row looks like it did
/// nothing and gets tapped again — which uploads twice.
class _DumpTile extends StatefulWidget {
  const _DumpTile();

  @override
  State<_DumpTile> createState() => _DumpTileState();
}

class _DumpTileState extends State<_DumpTile> {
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
    return _MoreTile(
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
