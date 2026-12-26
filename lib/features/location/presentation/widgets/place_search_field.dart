/// The search the location pages share: its field, and the places it found.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// The search field at the top of a list of places, with a button that clears
/// it while [searching].
class PlaceSearchField extends StatelessWidget {
  const PlaceSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.searching,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;

  /// Whether the text names something to look for (`foldPlaceName`).
  final bool searching;

  /// The text of [controller] changed, by typing or by clearing it.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: !searching
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear),
                  tooltip: AppLocalizations.of(context).commonClose,
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                ),
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => onChanged(),
      ),
    );
  }
}

/// The slivers of what a search over every place found: the [cities], then the
/// [towns] under a heading, or a note that there is neither.
///
/// Built on demand: a one-character query such as `區` names well over a
/// hundred townships, and the page rebuilds on every keystroke.
List<Widget> placeSearchSlivers(
  AppLocalizations l10n, {
  required List<String> cities,
  required List<Town> towns,
  required Widget Function(String city) cityTile,
  required Widget Function(Town town) townTile,
}) => [
  if (cities.isEmpty && towns.isEmpty)
    SliverToBoxAdapter(
      child: EmptyView(icon: Icons.search_off, message: l10n.regionSearchEmpty),
    )
  else ...[
    SliverList.builder(
      itemCount: cities.length,
      itemBuilder: (context, i) => cityTile(cities[i]),
    ),
    if (towns.isNotEmpty) ...[
      SliverToBoxAdapter(child: SectionHeader(l10n.regionSearchTownsHeader)),
      SliverList.builder(
        itemCount: towns.length,
        itemBuilder: (context, i) => townTile(towns[i]),
      ),
    ],
  ],
];
