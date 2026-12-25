/// The spectrogram layer's sheet: what it shows for each state, and that it
/// holds a connection only while somebody can see it.
library;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
import 'package:dpip/features/map/presentation/waveform_colors.dart';
import 'package:dpip/features/map/presentation/waveform_controller.dart';
import 'package:dpip/features/map/presentation/widgets/waveform_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/widgets/empty_view.dart';
import 'package:dpip/shared/widgets/error_view.dart';
import 'package:dpip/shared/widgets/freshness_banner.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seedlink/widgets.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../fake_waveforms.dart';

void main() {
  for (final brightness in Brightness.values) {
    test('the ${brightness.name} trace stands out from its card', () {
      for (final contrast in ContrastStep.values) {
        final card = AppTheme.scheme(
          brightness,
          contrast: contrast,
        ).surfaceContainer.computeLuminance();
        final trace = WaveformColors.trace(brightness).computeLuminance();
        final (light, dark) = card > trace ? (card, trace) : (trace, card);
        // WCAG's floor for graphics.
        expect((light + 0.05) / (dark + 0.05), greaterThan(3));
      }
    });
  }

  group('without a station', () {
    testWidgets('loading, then an error whose retry loads again', (
      tester,
    ) async {
      final waveforms = FakeWaveforms()
        ..answer = const Err(NetworkFailure('down'));
      await _pump(tester, waveforms);
      expect(find.byType(LoadingView), findsOneWidget);
      await tester.pump();
      expect(find.byType(ErrorView), findsOneWidget);

      waveforms.answer = const Ok([]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ErrorView), findsNothing);
      expect(find.byType(EmptyView), findsOneWidget);
      expect(waveforms.opened, 0);
    });

    testWidgets('an empty list says so and can be asked again', (tester) async {
      final waveforms = FakeWaveforms()..answer = const Ok([]);
      await _pump(tester, waveforms);
      await tester.pump();
      expect(find.text('No station is sending data right now'), findsOneWidget);

      waveforms.answer = const Err(NetworkFailure('down'));
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ErrorView), findsOneWidget);
    });
  });

  group('with a station', () {
    testWidgets('shows both plots over the same time and band, the colour key '
        'and the footnotes', (tester) async {
      final waveforms = FakeWaveforms();
      await _pump(tester, waveforms);
      await _load(tester);

      expect(find.text('高雄市'), findsOneWidget);
      expect(find.text('Vertical velocity, 1–10 Hz'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Connecting…'), findsOneWidget);
      expect(find.byType(FreshnessBanner), findsNothing);
      expect(find.text('Quiet'), findsOneWidget);
      expect(find.text('Strong'), findsOneWidget);
      expect(find.text('ExpTech Studio'), findsOneWidget);
      expect(find.textContaining('not an official'), findsOneWidget);

      final trace = tester.widget<WaveformView>(find.byType(WaveformView));
      final spectrogram = tester.widget<SpectrogramView>(
        find.byType(SpectrogramView),
      );
      expect(spectrogram.spectrogram.trace, same(trace.trace));
      expect(spectrogram.span, trace.span);
      expect(spectrogram.repaint, same(trace.repaint));
      expect(trace.now(), AppTime.utc);
      expect(spectrogram.now, trace.now, reason: 'one end for both axes');
      final (above, below) = (
        tester.getRect(find.byType(WaveformView)),
        tester.getRect(find.byType(SpectrogramView)),
      );
      expect((below.left, below.right), (above.left, above.right));
      expect(below.top, greaterThan(above.bottom));

      final colors = AppTheme.light.colorScheme;
      expect(trace.style.surface, colors.surfaceContainer);
      expect(trace.style.trace, WaveformColors.trace(Brightness.light));
      expect(trace.style.grid, colors.outlineVariant);
      expect(trace.style.label.color, colors.onSurfaceVariant);
      expect(trace.style.ramp, WaveformColors.ramp);
      expect((spectrogram.low, spectrogram.high), (-40, 60));
      expect(spectrogram.band, trace.trace.band);
      expect(spectrogram.band, (low: 1.0, high: 10.0));
    });

    testWidgets('labels the axes in Taipei time, hertz and µm/s', (
      tester,
    ) async {
      await _pump(tester, FakeWaveforms());
      await _load(tester);
      final trace = tester.widget<WaveformView>(find.byType(WaveformView));
      final spectrogram = tester.widget<SpectrogramView>(
        find.byType(SpectrogramView),
      );

      expect(trace.formatTime(DateTime.utc(2026, 12, 25, 18, 5)), '02:05');
      expect(spectrogram.formatTime(DateTime.utc(2026, 12, 25, 1)), '09:00');
      expect(spectrogram.formatFrequency(25), '25 Hz');
      expect(spectrogram.formatFrequency(12.5), '12.5 Hz');
      expect(trace.formatAmplitude(0.05), '±0.05 µm/s');
      expect(trace.formatAmplitude(20000), '±20000 µm/s');
    });

    testWidgets('another station can take over', (tester) async {
      final waveforms = FakeWaveforms();
      final controller = await _pump(tester, waveforms);
      await _load(tester);
      controller.showStation(waveforms.list.last);
      await tester.pump(_settle);
      expect(waveforms.followed?.code, 'TNN1');
      expect(find.text('臺南市'), findsOneWidget);
      expect(waveforms.open, 1);
    });

    testWidgets('a screen reader is told what each plot is of', (tester) async {
      await _pump(tester, FakeWaveforms());
      await _load(tester);
      for (final plot in ['Waveform', 'Spectrogram']) {
        expect(
          find.bySemanticsLabel('$plot of 高雄市, last 5 minutes'),
          findsOneWidget,
        );
      }
    });

    testWidgets('leads to QuakeNeko', (tester) async {
      final launcher = _Launcher();
      UrlLauncherPlatform.instance = launcher;
      await _pump(tester, FakeWaveforms());
      await _load(tester);
      await tester.tap(find.text('See more with QuakeNeko'));
      await tester.pump();
      expect(launcher.opened, ['https://exptech.dev/quakeneko/']);
      expect(find.byType(SnackBar), findsNothing);

      launcher.works = false;
      await tester.tap(find.text('See more with QuakeNeko'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Couldn\'t open the link'), findsOneWidget);
    });

    testWidgets('says how far behind a late station is, without a warning', (
      tester,
    ) async {
      final waveforms = FakeWaveforms()
        ..answer = Ok([
          FakeWaveforms.station(
            'YULB',
            '花蓮縣',
            network: 'TW',
            liveLimit: const Duration(minutes: 2),
          ),
        ]);
      await _pump(tester, waveforms);
      await _load(tester);
      waveforms
        ..connect()
        ..samples(AppTime.utc.subtract(const Duration(seconds: 77)), 20.02);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('58 s behind'), findsOneWidget);
      expect(find.text('中央研究院地球科學研究所 (IESAS)'), findsOneWidget);
      expect(find.byType(FreshnessBanner), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('61 s behind'), findsOneWidget);
    });

    testWidgets('a tap on the map brings a lowered sheet back up', (
      tester,
    ) async {
      final taps = ValueNotifier(0);
      addTearDown(taps.dispose);
      await _pump(tester, FakeWaveforms(), taps: taps);
      await _load(tester);
      double top() => tester.getTopLeft(find.text('高雄市')).dy;
      final rest = top();

      await tester.drag(find.text('高雄市'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(top(), greaterThan(rest));

      taps.value++;
      await tester.pump();
      expect(top(), rest);
    });

    testWidgets('says how current the trace is', (tester) async {
      final waveforms = FakeWaveforms();
      await _pump(tester, waveforms);
      await _load(tester);

      // Connected, and nothing comes: there is no old data to warn about.
      waveforms.connect();
      await tester.pump(const Duration(seconds: 11));
      expect(find.text('This station is not sending data'), findsOneWidget);
      expect(find.byType(FreshnessBanner), findsNothing);
      expect(find.byType(WaveformView), findsNothing);

      // Something does, but it is old.
      waveforms.samples(AppTime.utc.subtract(const Duration(minutes: 1)), 2);
      await tester.pump();
      expect(find.text('This station is not sending data'), findsNothing);
      expect(find.text('Data may be out of date'), findsOneWidget);
      expect(find.byType(WaveformView), findsOneWidget);

      waveforms.samples(AppTime.utc.subtract(const Duration(seconds: 2)), 2);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FreshnessBanner), findsNothing);
      expect(find.text('Newest data 20:00'), findsOneWidget);

      await tester.pump(const Duration(seconds: 70));
      expect(find.text('Data may be out of date'), findsOneWidget);
      expect(find.text('Newest data 20:00'), findsOneWidget);

      waveforms
        ..disconnect()
        ..connecting()
        ..disconnect();
      await tester.pump();
      expect(find.text('Connection lost'), findsOneWidget);
      expect(find.text('Newest data 20:00'), findsOneWidget);
    });

    testWidgets('holds a connection only while on screen', (tester) async {
      final waveforms = FakeWaveforms();
      final tabs = VisibleTab(MapPage.tabIndex);
      addTearDown(tabs.dispose);
      await _pump(tester, waveforms, tabs: tabs);
      await _load(tester);
      expect(waveforms.open, 1);

      tabs.value = 0;
      await tester.pump();
      expect(waveforms.open, 0);
      tabs.value = MapPage.tabIndex;
      await tester.pump(_settle);
      expect(waveforms.open, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(waveforms.open, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(_settle);
      expect(waveforms.open, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(waveforms.open, 0);
      expect(waveforms.opened, 3);
    });

    testWidgets('fits a 320 px phone at double text size in every language', (
      tester,
    ) async {
      for (final locale in AppLocalizations.supportedLocales) {
        final waveforms = FakeWaveforms();
        await _pump(
          tester,
          waveforms,
          locale: locale,
          size: const Size(320, 2400),
          textScale: 2,
        );
        await _load(tester);
        waveforms.connect();
        await tester.pump(const Duration(seconds: 11));
        expect(find.byType(EmptyView), findsOneWidget);
        waveforms.samples(AppTime.utc.subtract(const Duration(minutes: 1)), 2);
        await tester.pump();
        expect(find.byType(SpectrogramView), findsOneWidget);
        expect(find.byType(FreshnessBanner), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$locale');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });
}

final class _Launcher extends UrlLauncherPlatform {
  final opened = <String>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return works;
  }
}

/// As long as a choice has to stand before it is connected to.
const _settle = Duration(milliseconds: 400);

/// The station list, then the first connection.
Future<void> _load(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(Duration.zero);
}

/// Shows the sheet at 20:00 in Taipei, over a map as tall as [size].
Future<WaveformController> _pump(
  WidgetTester tester,
  FakeWaveforms waveforms, {
  VisibleTab? tabs,
  ValueNotifier<int>? taps,
  Locale locale = const Locale('en'),
  Size size = const Size(400, 1600),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final started = tester.binding.clock.now();
  installTime(
    () => DateTime.utc(
      2026,
      12,
      25,
      12,
    ).add(tester.binding.clock.now().difference(started)),
  );
  final controller = WaveformController(waveforms, SettingsStore.inMemory());
  final sheet = Scaffold(
    body: WaveformSheet(waveforms: controller, taps: taps ?? ValueNotifier(0)),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: tabs == null
          ? sheet
          : VisibleTabScope(visibleTab: tabs, child: sheet),
    ),
  );
  return controller;
}
