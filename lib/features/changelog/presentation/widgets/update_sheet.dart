/// The update prompt itself: what is new, where it comes from, and the three
/// ways out — update, read what changed, or skip this version.
///
/// A bottom sheet rather than a dialog: the prompt never blocks (every way out,
/// a swipe included, leaves the app usable), the app's other choices already
/// arrive as sheets, and a sheet gives each action a full-width row, so no
/// locale has to squeeze three labels into one line.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How the prompt ended. Dismissing it (a swipe, a tap outside) is `null`,
/// which callers treat like [skip].
enum UpdateAction { skip, changelog, update }

/// Shows the prompt for [version] (`v26.5`; null when the store does not say)
/// from [source], with [currentVersion] (`v26.4`) beside it when known.
Future<UpdateAction?> showUpdateSheet(
  BuildContext context, {
  required InstallSource source,
  String? version,
  String? currentVersion,
}) => showModalBottomSheet<UpdateAction>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => UpdateSheet(
    source: source,
    version: version,
    currentVersion: currentVersion,
  ),
);

/// The sheet's content. Public so tests and previews can pump it on its own.
class UpdateSheet extends StatelessWidget {
  const UpdateSheet({
    required this.source,
    this.version,
    this.currentVersion,
    super.key,
  });

  final InstallSource source;
  final String? version;
  final String? currentVersion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final version = this.version;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _AppBadge()),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            header: true,
            child: Text(
              l10n.updateAvailableTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            version == null
                ? l10n.updateAvailableStoreBody
                : l10n.updateAvailableBody(version),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (version != null)
                _VersionChip(from: currentVersion, to: version),
              _SourceChip(source: source),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => Navigator.pop(context, UpdateAction.update),
            child: Text(
              updateActionLabel(l10n, source),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.pop(context, UpdateAction.changelog),
            child: Text(l10n.updateViewChangelog, textAlign: TextAlign.center),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.pop(context, UpdateAction.skip),
            child: Text(l10n.updateSkip, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// What the primary button says: update from a store, download from GitHub.
String updateActionLabel(AppLocalizations l10n, InstallSource source) =>
    switch (source) {
      InstallSource.appStore ||
      InstallSource.testFlight ||
      InstallSource.playStore => l10n.updateNow,
      InstallSource.development ||
      InstallSource.github ||
      InstallSource.unknown => l10n.updateDownload,
    };

/// Where the update comes from, by name — a tester sent to TestFlight and a
/// user sent to the App Store are different promises.
String updateSourceLabel(AppLocalizations l10n, InstallSource source) =>
    switch (source) {
      InstallSource.appStore => l10n.updateOpenAppStore,
      InstallSource.testFlight => l10n.updateOpenTestFlight,
      InstallSource.playStore => l10n.updateOpenPlayStore,
      InstallSource.development ||
      InstallSource.github ||
      InstallSource.unknown => l10n.updateSourceGitHub,
    };

/// The app's own icon with an "up" badge — the one picture that says "this
/// app, newer" in every language.
class _AppBadge extends StatelessWidget {
  const _AppBadge();

  static const double _size = 72;
  static const double _badge = 28;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // The badge's ring is the sheet's own colour, so it reads as a cut-out in
    // both themes rather than as a second outline.
    final sheet =
        theme.bottomSheetTheme.modalBackgroundColor ??
        theme.bottomSheetTheme.backgroundColor ??
        colors.surfaceContainerLow;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size + _badge / 4,
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: AppRadius.large,
              child: Image.asset(
                'assets/DPIP.png',
                width: _size,
                height: _size,
                filterQuality: FilterQuality.medium,
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: _badge,
                height: _badge,
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: sheet, width: 3),
                ),
                child: Icon(
                  Icons.arrow_upward_outlined,
                  size: _badge / 2,
                  color: colors.onPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `v26.4 → v26.5`, read aloud as a sentence rather than two numbers.
class _VersionChip extends StatelessWidget {
  const _VersionChip({required this.from, required this.to});

  final String? from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.labelLarge?.copyWith(
      color: colors.onPrimaryContainer,
    );
    final from = this.from;
    return Semantics(
      label: from == null ? to : l10n.updateVersionChange(from, to),
      child: ExcludeSemantics(
        child: _Pill(
          color: colors.primaryContainer,
          children: [
            if (from != null) ...[
              Text(from, style: style),
              Icon(
                Icons.arrow_forward_outlined,
                size: 16,
                color: colors.onPrimaryContainer,
              ),
            ],
            Text(to, style: style?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// The store (or GitHub) the update button leads to.
class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.source});

  final InstallSource source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _Pill(
      color: colors.surfaceContainerHighest,
      children: [
        Icon(
          switch (source) {
            InstallSource.appStore ||
            InstallSource.testFlight ||
            InstallSource.playStore => Icons.storefront_outlined,
            InstallSource.development ||
            InstallSource.github ||
            InstallSource.unknown => Icons.code_outlined,
          },
          size: 16,
          color: colors.onSurfaceVariant,
        ),
        Text(
          updateSourceLabel(l10n, source),
          style: theme.textTheme.labelLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.color, required this.children});

  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: children,
      ),
    ),
  );
}
