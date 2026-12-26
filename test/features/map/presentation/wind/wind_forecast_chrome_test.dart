/// A wind-forecast layer names its model, caps the camera at the published
/// grid, and draws the shared speed legend.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/map/presentation/wind/wind_forecast_layer.dart';
import 'package:dpip/features/weather/domain/wind/wind_field.dart';
import 'package:dpip/features/weather/domain/wind/wind_forecast_model.dart';
import 'package:dpip/features/weather/domain/wind/wind_forecast_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../raster_timeline_harness.dart';

class _WindRepo extends FakeRasterFrameSource
    implements WindForecastRepository {
  _WindRepo() : super(const []);

  @override
  String tileUrl(String frame) => 'https://example.invalid/$frame/{z}/{x}/{y}';

  @override
  Future<Result<WindField>> fetchWindField(String frame) async =>
      const Err(NetworkFailure('unused'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final model in WindForecastModel.values) {
    testWidgets('${model.key} identity, zoom cap, and legend', (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final layer = WindForecastMapLayer(
        _WindRepo(),
        model: model,
        referenceOutline: testReferenceOutline(),
      );
      expect(layer.id, 'wind-${model.key}');
      expect(layer.opacity, 1);
      expect(layer.mapMinZoom, 3);
      expect(layer.mapMaxZoom, 7);
      expect(layer.rasterBelowLayerId, townLabelLayerId);
      expect(layer.overlayFollowsCamera, isFalse);
      expect(layer.field.value, isNull);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  Text(layer.label(context)),
                  Text(layer.subtitle(context)!),
                  Text(layer.timelineCaption(context)),
                  layer.buildLegend(context),
                  layer.buildMapOverlay(context),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text(l10n.mapTimelineForecast), findsOneWidget);
      expect(find.text(model.subtitle), findsOneWidget);
      expect(find.textContaining('m/s'), findsOneWidget);
      expect(
        find.text(
          model == WindForecastModel.ecmwf
              ? l10n.mapLayerWindForecastEcmwf
              : l10n.mapLayerWindForecastGfs,
        ),
        findsOneWidget,
      );
    });
  }
}
