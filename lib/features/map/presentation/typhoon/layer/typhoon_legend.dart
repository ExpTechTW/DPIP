/// The typhoon map's legend and the track swatches in it.
library;

import 'dart:math' as math;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_storm_band.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_weather_overlay.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/admin_outline.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The legend of what is on the typhoon map now, following every toggle.
Widget buildTyphoonLegend(
  BuildContext context, {
  required ValueListenable<bool> showProbability,
  required ValueListenable<bool> showWarningAreas,
  required ValueListenable<TyphoonStormBand> stormBand,
  required ValueListenable<TyphoonWeatherOverlay> weatherOverlay,
  required ValueListenable<bool> showScanRange,
  required ValueListenable<bool> showCountyOutline,
  required ValueListenable<bool> showTownOutline,
}) {
  final l10n = AppLocalizations.of(context);
  return ListenableBuilder(
    listenable: Listenable.merge([
      showProbability,
      showWarningAreas,
      stormBand,
      weatherOverlay,
      showScanRange,
      showCountyOutline,
      showTownOutline,
    ]),
    builder: (context, _) {
      final showProb = showProbability.value;
      final showL7 = stormBand.value == TyphoonStormBand.level7;
      // The radar chrome is switchable *and* underlay-dependent, so the key
      // has to follow it: naming a line that is not on the map is worse than
      // saying nothing.
      final isRadar = weatherOverlay.value == TyphoonWeatherOverlay.radar;
      final isSatellite =
          weatherOverlay.value == TyphoonWeatherOverlay.satellite;
      return MapLegendCard(
        child: SymbolLegend(
          items: [
            SymbolLegendItem(
              swatch: _TrackSwatch(
                color: const Color(0xFF2196F3).vision,
                dashed: false,
              ),
              label: l10n.typhoonIntensityTd,
            ),
            SymbolLegendItem(
              swatch: _TrackSwatch(
                color: const Color(0xFF43A047).vision,
                dashed: false,
              ),
              label: l10n.typhoonIntensityMild,
            ),
            SymbolLegendItem(
              swatch: _TrackSwatch(
                color: const Color(0xFFFB8C00).vision,
                dashed: false,
              ),
              label: l10n.typhoonIntensityModerate,
            ),
            SymbolLegendItem(
              swatch: _TrackSwatch(
                color: const Color(0xFFE53935).vision,
                dashed: false,
              ),
              label: l10n.typhoonIntensityIntense,
            ),
            SymbolLegendItem(
              swatch: _TrackSwatch(
                color: const Color(0xFFEF5350).vision,
                dashed: true,
              ),
              label: l10n.typhoonLegendForecast,
            ),
            SymbolLegendItem(
              swatch: LegendDot(
                color: const Color(0xFFFF7043).vision,
                borderWidth: 1,
              ),
              label: l10n.typhoonLegendForecastPoint,
            ),
            SymbolLegendItem(
              swatch: LegendDot(
                color: const Color(0xFFD32F2F).vision,
                size: 10,
                borderWidth: 1,
              ),
              label: l10n.typhoonLegendCurrent,
            ),
            if (!showProb)
              SymbolLegendItem(
                swatch: Container(
                  width: 16,
                  height: 10,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFFFF5252).vision
                          .withValues(alpha: 0.9),
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                label: l10n.typhoonLegendCone,
              ),
            if (showL7) ...[
              SymbolLegendItem(
                swatch: Container(
                  width: 16,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFF9C27B0).vision
                        .withValues(alpha: 0.35),
                    border: Border.all(color: const Color(0xFF7B1FA2).vision),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                label: l10n.typhoonLegendCircle15,
              ),
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFF9C27B0).vision,
                  dashed: true,
                ),
                label: l10n.typhoonLegendCircleAvg,
              ),
            ] else ...[
              SymbolLegendItem(
                swatch: Container(
                  width: 16,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFC107).vision
                        .withValues(alpha: 0.35),
                    border: Border.all(color: const Color(0xFFFFA000).vision),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                label: l10n.typhoonLegendCircle25,
              ),
              SymbolLegendItem(
                swatch: _TrackSwatch(
                  color: const Color(0xFFFFC107).vision,
                  dashed: true,
                ),
                label: l10n.typhoonLegendCircleAvg,
              ),
            ],
            if (showProb)
              SymbolLegendItem(
                swatch: Container(
                  width: 16,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB71C1C).vision
                        .withValues(alpha: 0.4),
                    border: Border.all(color: const Color(0xFFB71C1C).vision),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                label: l10n.typhoonLegendProbability,
              ),
            if (showWarningAreas.value)
              SymbolLegendItem(
                swatch: Container(
                  width: 16,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFC107).vision
                        .withValues(alpha: 0.35),
                    border: Border.all(color: const Color(0xFFFF8F00).vision),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                label: l10n.typhoonLegendWarningAreas,
              ),
            if (isRadar && showScanRange.value)
              SymbolLegendItem(
                swatch: LineSwatch(
                  color: const Color(0xFF78909C).vision,
                  width: 1.5,
                  opacity: 0.7,
                  dash: const [3, 2],
                ),
                label: l10n.radarScanRange,
              ),
            if (isSatellite && showCountyOutline.value)
              SymbolLegendItem(
                swatch: LineSwatch(
                  color: const Color(0xFFFFD400).vision,
                  width: 1.0,
                ),
                label: l10n.mapLayerSatelliteGlobalOutline,
              ),
            // The two admin-outline colours are corrected where they are
            // declared (`AdminOutline.lineColor` / `satelliteOutlineColor`),
            // so they are read here as-is — `colorFromHexRgb` stays a pure
            // converter and must never transform.
            if ((isRadar || isSatellite) && showCountyOutline.value)
              SymbolLegendItem(
                swatch: LineSwatch(
                  color: colorFromHexRgb(
                    isRadar ? AdminOutline.lineColor : satelliteOutlineColor,
                  )!,
                  width: AdminBoundary.county.lineWidth,
                  opacity: AdminBoundary.county.lineOpacity,
                  casingColor: const Color(0xFF000000).vision,
                  casingWidth: AdminBoundary.county.casingWidth,
                  casingOpacity: AdminBoundary.county.casingOpacity,
                ),
                label: l10n.radarCountyOutline,
              ),
            if ((isRadar || isSatellite) && showTownOutline.value)
              SymbolLegendItem(
                swatch: LineSwatch(
                  color: colorFromHexRgb(
                    isRadar
                        ? AdminOutline.lineColor
                        : satelliteTownOutlineColor,
                  )!,
                  width: AdminBoundary.town.lineWidth,
                  opacity: AdminBoundary.town.lineOpacity,
                  casingColor: const Color(0xFF000000).vision,
                  casingWidth: AdminBoundary.town.casingWidth,
                  casingOpacity: AdminBoundary.town.casingOpacity,
                ),
                label: l10n.radarTownOutline,
              ),
          ],
        ),
      );
    },
  );
}

class _TrackSwatch extends StatelessWidget {
  const _TrackSwatch({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(16, 10),
      painter: _TrackPainter(color: color, dashed: dashed),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    const dash = 3.0;
    const gap = 2.0;
    var x = 0.0;
    while (x < size.width) {
      final end = math.min(x + dash, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.dashed != dashed;
}
