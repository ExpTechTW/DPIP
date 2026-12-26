/// The spectrogram layer's sheet: what it shows for each state, how much of the
/// map it takes, and that it holds a connection only while somebody can see it.
library;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_colors.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_controller.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/async/freshness_banner.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:dpip/shared/widgets/sheet/sheet_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seedlink/widgets.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'fake_waveforms.dart';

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
    testWidgets('shows the spectrogram, and the waveform when asked, over the '
        'same time and band', (tester) async {
      final waveforms = FakeWaveforms();
      await _pump(tester, waveforms);
      await _load(tester);

      expect(find.text('高雄市 KHH1'), findsOneWidget);
      expect(find.text('ExpTech Studio'), findsOneWidget);
      expect(find.text('Connecting…'), findsOneWidget);
      expect(find.byType(FreshnessBanner), findsNothing);
      expect(find.textContaining('not an official'), findsOneWidget);
      expect(find.text('Quiet'), findsOneWidget);
      expect(find.text('Strong'), findsOneWidget);
      expect(find.byType(WaveformView), findsNothing);
      final spectrogram = tester.widget<SpectrogramView>(
        find.byType(SpectrogramView),
      );
      expect((spectrogram.low, spectrogram.high), (-40, 60));
      expect(spectrogram.band, (low: 1.0, high: 10.0));

      await tester.tap(find.text('Waveform'));
      await tester.pump();
      expect(find.byType(SpectrogramView), findsNothing);
      expect(find.text('Quiet'), findsNothing);
      expect(find.text('Vertical velocity, 1–10 Hz'), findsOneWidget);
      final trace = tester.widget<WaveformView>(find.byType(WaveformView));
      expect(spectrogram.spectrogram.trace, same(trace.trace));
      expect(spectrogram.band, trace.trace.band);
      expect(spectrogram.span, trace.span);
      expect(trace.now(), AppTime.utc);

      final colors = AppTheme.light.colorScheme;
      for (final style in [trace.style, spectrogram.style]) {
        expect(style.surface, colors.surfaceContainer);
        expect(style.trace, WaveformColors.trace(Brightness.light));
        expect(style.grid, colors.outlineVariant);
        expect(style.label.color, colors.onSurfaceVariant);
        expect(style.ramp, WaveformColors.ramp);
      }

      await tester.tap(find.text('Spectrogram'));
      await tester.pump();
      expect(find.byType(SpectrogramView), findsOneWidget);
    });

    testWidgets('labels the axes in Taipei time, hertz and µm/s', (
      tester,
    ) async {
      await _pump(tester, FakeWaveforms());
      await _load(tester);
      final spectrogram = tester.widget<SpectrogramView>(
        find.byType(SpectrogramView),
      );
      await tester.tap(find.text('Waveform'));
      await tester.pump();
      final trace = tester.widget<WaveformView>(find.byType(WaveformView));

      expect(trace.formatTime(DateTime.utc(2026, 12, 25, 18, 5)), '02:05');
      expect(spectrogram.formatTime(DateTime.utc(2026, 12, 25, 1)), '09:00');
      expect(spectrogram.formatFrequency(25), '25 Hz');
      expect(spectrogram.formatFrequency(12.5), '12.5 Hz');
      expect(trace.formatAmplitude(0.05), '±0.05 µm/s');
      expect(trace.formatAmplitude(20000), '±20000 µm/s');
    });

    testWidgets('nothing around the plot moves with it, in every language', (
      tester,
    ) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await _pump(tester, FakeWaveforms(), locale: locale);
        await _load(tester);
        final l10n = lookupAppLocalizations(locale);
        Offset end() =>
            tester.getBottomLeft(find.text(l10n.waveformDisclaimer));
        final before = end();
        await tester.tap(find.text(l10n.waveformTrace));
        await tester.pump();
        expect(end(), before, reason: '$locale');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('another station takes over the plot in view', (tester) async {
      final waveforms = FakeWaveforms();
      final controller = await _pump(tester, waveforms);
      await _load(tester);
      await tester.tap(find.text('Waveform'));
      await tester.pump();
      final plot = tester.state(find.byType(WaveformView));

      controller.showStation(waveforms.list.last);
      await tester.pump();
      expect(find.text('臺南市 TNN1'), findsOneWidget);
      expect(
        tester.widget<WaveformView>(find.byType(WaveformView)).trace,
        same(controller.trace),
      );
      expect(tester.state(find.byType(WaveformView)), same(plot));
      await tester.pump(_settle);
      expect(waveforms.opened, 1);
    });

    testWidgets('a screen reader is told what each plot is of', (tester) async {
      await _pump(tester, FakeWaveforms());
      await _load(tester);
      for (final plot in ['Waveform', 'Spectrogram']) {
        await tester.tap(find.text(plot));
        await tester.pump();
        expect(
          find.bySemanticsLabel('$plot of 高雄市 KHH1, last 5 minutes'),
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

    for (final (size, bar) in [
      (const Size(430, 932), 114.0),
      (const Size(430, 640), 80.0),
    ]) {
      testWidgets('is as high as one plot needs on a ${size.height} px screen, '
          'and no higher', (tester) async {
        await _pump(
          tester,
          FakeWaveforms(),
          locale: const Locale('zh', 'TW'),
          size: size,
          navigationBar: bar,
        );
        await _load(tester);
        final l10n = lookupAppLocalizations(const Locale('zh', 'TW'));
        double top() => tester.getTopLeft(find.byType(SheetSurface)).dy;
        final end = size.height - bar;
        final rest = top();
        expect(rest, greaterThanOrEqualTo(size.height * 0.4 - 0.5));
        expect(
          tester.getBottomLeft(find.text(l10n.waveformDisclaimer)).dy,
          inInclusiveRange(end - 24, end),
        );

        await tester.drag(find.text('高雄市 KHH1'), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(top(), rest);

        // Lowered, it still says whose it is, and which plot.
        await tester.drag(find.text('高雄市 KHH1'), const Offset(0, 600));
        await tester.pumpAndSettle();
        expect(end - top(), inInclusiveRange(40, 70));
        for (final text in ['高雄市 KHH1', l10n.waveformTrace]) {
          expect(tester.getBottomLeft(find.text(text)).dy, lessThan(end));
        }
        expect(
          tester.getTopLeft(find.byType(SpectrogramView)).dy,
          greaterThan(end),
        );
      });
    }

    testWidgets('a tap on the map brings a lowered sheet back up, as it was', (
      tester,
    ) async {
      final taps = ValueNotifier(0);
      addTearDown(taps.dispose);
      await _pump(tester, FakeWaveforms(), taps: taps);
      await _load(tester);
      double top() => tester.getTopLeft(find.text('高雄市 KHH1')).dy;
      final rest = top();
      final plot = tester.state(find.byType(SpectrogramView));

      taps.value++;
      await tester.pumpAndSettle();
      expect(top(), rest);

      await tester.drag(find.text('高雄市 KHH1'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(top(), greaterThan(rest));

      taps.value++;
      await tester.pumpAndSettle();
      expect(top(), rest);
      expect(tester.state(find.byType(SpectrogramView)), same(plot));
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
      expect(find.byType(SpectrogramView), findsNothing);

      // Something does, but it is old.
      waveforms.samples(AppTime.utc.subtract(const Duration(minutes: 1)), 2);
      await tester.pump();
      expect(find.text('This station is not sending data'), findsNothing);
      expect(find.text('Data may be out of date'), findsOneWidget);
      expect(find.byType(SpectrogramView), findsOneWidget);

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
          size: const Size(320, 568),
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

/// As long as the layer has to be back before it is connected again.
const _settle = Duration(milliseconds: 400);

/// The station list, then the first connection.
Future<void> _load(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(Duration.zero);
}

/// Shows the sheet at 20:00 in Taipei, over a map of [size].
Future<WaveformController> _pump(
  WidgetTester tester,
  FakeWaveforms waveforms, {
  VisibleTab? tabs,
  ValueNotifier<int>? taps,
  Locale locale = const Locale('en'),
  Size size = const Size(400, 1600),
  double textScale = 1,
  double navigationBar = 0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(bottom: navigationBar);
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
