/// Editor for the custom radar echo ramp.
///
/// The ramp has nine fixed dBZ anchors; each carries one editable colour and
/// the tiles interpolate between them continuously. Editing is local until Save,
/// so Cancel leaves the installed palette untouched. Save persists the colours
/// and selects the custom palette in one controller call, which notifies the
/// map and home surfaces to drop their old-colour tiles.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/radar_palette_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/radar_palette.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class RadarPaletteEditorPage extends StatefulWidget {
  const RadarPaletteEditorPage({super.key});

  @override
  State<RadarPaletteEditorPage> createState() => _RadarPaletteEditorPageState();
}

class _RadarPaletteEditorPageState extends State<RadarPaletteEditorPage> {
  late List<String> _draft;

  @override
  void initState() {
    super.initState();
    _draft = List<String>.of(
      context.read<RadarPaletteController>().customColors,
    );
  }

  Future<void> _editStop(int index) async {
    final initial = colorFromHexRgb(_draft[index]) ?? Colors.white;
    final picked = await showDialog<Color>(
      context: context,
      builder: (_) => _ColorPickerDialog(
        title:
            // l10n-ignore: unit symbol
            '${RadarPaletteTransform.customDbz[index].toInt()} dBZ',
        initial: initial,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _draft[index] = picked.toHexRgb().toUpperCase());
  }

  Future<void> _save() async {
    await context.read<RadarPaletteController>().saveCustomColors(_draft);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _reset() {
    setState(() {
      _draft = List<String>.of(RadarPaletteTransform.defaultCustomColors);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = [
      for (final hex in _draft) colorFromHexRgb(hex) ?? Colors.transparent,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.displayRadarPaletteCustomTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.small,
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: AppRadius.small,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: colors,
                            stops: [
                              for (final dbz in RadarPaletteTransform.customDbz)
                                dbz / RadarPaletteTransform.customDbz.last,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.displayRadarPaletteCustomHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < _draft.length; i++)
                    ListTile(
                      leading: _ColorSwatch(color: colors[i]),
                      title: Text(
                        // l10n-ignore: unit symbol
                        '${RadarPaletteTransform.customDbz[i].toInt()} dBZ',
                      ),
                      subtitle: Text(_draft[i]),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _editStop(i),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _reset,
                      child: Text(l10n.displayRadarPaletteReset),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: Text(l10n.displayRadarPaletteSave),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: color,
      borderRadius: AppRadius.small,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.title, required this.initial});

  final String title;
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late double _red;
  late double _green;
  late double _blue;

  @override
  void initState() {
    super.initState();
    final value = widget.initial.toARGB32();
    _red = ((value >> 16) & 0xff).toDouble();
    _green = ((value >> 8) & 0xff).toDouble();
    _blue = (value & 0xff).toDouble();
  }

  Color get _color =>
      Color.fromARGB(255, _red.round(), _green.round(), _blue.round());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(child: _ColorSwatch(color: _color)),
              const SizedBox(height: AppSpacing.sm),
              _ChannelSlider(
                label: l10n.displayRadarPaletteRed,
                value: _red,
                onChanged: (v) => setState(() => _red = v),
              ),
              _ChannelSlider(
                label: l10n.displayRadarPaletteGreen,
                value: _green,
                onChanged: (v) => setState(() => _green = v),
              ),
              _ChannelSlider(
                label: l10n.displayRadarPaletteBlue,
                value: _blue,
                onChanged: (v) => setState(() => _blue = v),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _color.toHexRgb().toUpperCase(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_color),
          child: Text(l10n.displayRadarPaletteSave),
        ),
      ],
    );
  }
}

class _ChannelSlider extends StatelessWidget {
  const _ChannelSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: Text(label)),
          Text(value.round().toString()),
        ],
      ),
      Slider(
        value: value,
        min: 0,
        max: 255,
        divisions: 255,
        label: value.round().toString(),
        onChanged: onChanged,
      ),
    ],
  );
}
