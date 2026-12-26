import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const _inset = EdgeInsets.symmetric(horizontal: AppSpacing.lg);

/// The sheet's title and its close button.
Widget earthquakeShareHeader(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.sm,
      AppSpacing.sm,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              l10n.reportShareTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: l10n.commonClose,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ),
  );
}

/// The format bar and, below it, the preview with its own messenger, so that
/// feedback covers the preview only.
List<Widget> earthquakeShareImageArea({
  required Widget toolbar,
  required Widget preview,
  required bool previewScrolls,
  required double minimumHeight,
  required GlobalKey<ScaffoldMessengerState> messengerKey,
  required GlobalKey<ScaffoldState> scaffoldKey,
}) {
  return [
    Padding(padding: _inset, child: toolbar),
    const SizedBox(height: AppSpacing.sm),
    Expanded(
      child: Padding(
        padding: _inset,
        child: SizedBox(
          height: minimumHeight,
          child: ScaffoldMessenger(
            key: messengerKey,
            child: Scaffold(
              key: scaffoldKey,
              backgroundColor: Colors.transparent,
              body: SizedBox.expand(
                child: previewScrolls
                    ? Center(
                        child: SingleChildScrollView(
                          primary: false,
                          child: preview,
                        ),
                      )
                    : preview,
              ),
            ),
          ),
        ),
      ),
    ),
    const SizedBox(height: AppSpacing.sm),
  ];
}

/// The settings above the export actions.
Widget earthquakeShareControls({
  required Widget settings,
  required Widget actions,
}) {
  return Padding(
    padding: _inset,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        settings,
        const SizedBox(height: AppSpacing.sm),
        actions,
        const SizedBox(height: AppSpacing.lg),
      ],
    ),
  );
}

/// Stacks the parts, or puts the picture beside the controls on a short, wide
/// screen.
Widget earthquakeShareLayout({
  required bool sideBySide,
  required Widget header,
  required List<Widget> imageArea,
  required Widget controls,
}) {
  if (sideBySide) {
    return Row(
      children: [
        Expanded(
          child: _fillOrScroll(
            Column(
              children: [
                const SizedBox(height: AppSpacing.sm),
                ...imageArea,
              ],
            ),
          ),
        ),
        Expanded(
          child: _fillOrScroll(
            Column(children: [header, const Spacer(), controls]),
          ),
        ),
      ],
    );
  }
  return _fillOrScroll(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [header, ...imageArea, controls],
    ),
  );
}

Widget _fillOrScroll(Widget child) => CustomScrollView(
  primary: false,
  slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
);
