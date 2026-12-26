import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/image/image_clipboard.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/core/platform/image/instagram_stories.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report_snapshot.dart';
import 'package:dpip/features/earthquake/domain/share/earthquake_share_input_v3.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_customization.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_feedback.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_format_bar.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_issue.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_layout.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_motion.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_png.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_preview.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share_png_cache.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_image_save_feedback.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:dpip/shared/widgets/share/share_action_row.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// The format, map mode and theme of one render.
class _ShareOptions {
  const _ShareOptions(this.format, this.mode, this.theme);

  final EqShareFormat format;
  final EqMapMode mode;
  final EqTheme theme;

  bool get showsMap => format != EqShareFormat.information4By5;

  String get fileSuffix => switch (format) {
    EqShareFormat.information4By5 => '${theme.name}-4x5',
    EqShareFormat.landscape16By9 => '${theme.name}-16x9-${mode.name}',
    EqShareFormat.story9By16 => '${theme.name}-9x16-${mode.name}',
  };
}

/// Displays and exports the current PNG rendered for one report.
class EarthquakeShareSheet extends StatefulWidget {
  const EarthquakeShareSheet({
    super.key,
    required this.report,
    required this.source,
    required this.saver,
    required this.isReportCurrent,
    this.openRenderer = ReportPicture.open,
    this.share,
    this.renderTimeout = const Duration(seconds: 20),
  });

  final EarthquakeReport report;
  final Result<CoreEarthquakeReportSnapshot> source;
  final ImageSaver saver;
  final bool Function() isReportCurrent;
  final Future<Result<ReportPicture>> Function() openRenderer;
  final Future<ShareResult> Function(ShareParams)? share;
  final Duration renderTimeout;

  Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: 720),
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.topSheet),
    clipBehavior: Clip.antiAlias,
    builder: (_) => FractionallySizedBox(heightFactor: 0.96, child: this),
    sheetAnimationStyle: earthquakeShareReducesMotion(context)
        ? AnimationStyle.noAnimation
        : null,
  );

  @override
  State<EarthquakeShareSheet> createState() => _EarthquakeShareSheetState();
}

class _EarthquakeShareSheetState extends State<EarthquakeShareSheet>
    with WidgetsBindingObserver {
  EqShareFormat _format = EqShareFormat.story9By16;
  EqMapMode _mode = EqMapMode.stations;
  EqTheme? _appearanceOverride;
  late EqTheme _appTheme;
  EqTheme get _theme => _appearanceOverride ?? _appTheme;

  _ShareOptions get _options => _ShareOptions(
    _format,
    _format == EqShareFormat.information4By5 ? EqMapMode.cluster : _mode,
    _theme,
  );

  Locale? _locale;
  ModalRoute<dynamic>? _route;
  EarthquakeSharePreview? _visiblePreview;
  Uint8List? _readyPng;
  EarthquakeShareIssue? _issue;
  Set<EqShareFormat>? _supportedFormats;
  Timer? _previewTimer;
  final _cache = EarthquakeSharePngCache<EarthquakeShareRenderKey>();
  final _inFlight = <EarthquakeShareRenderKey, Future<Uint8List>>{};

  /// The renderer this sheet opened, kept until the sheet closes.
  ///
  /// Opening one loads ~13.8 MB of fonts and creates the native renderer;
  /// opened per render, every format, style or theme tap paid for it again.
  /// One renderer queues its own requests, so every render can share it.
  Future<Result<ReportPicture>>? _renderer;
  Future<void> _renderTail = Future.value();
  EarthquakeShareInputV3? _input;
  EarthquakeShareRenderKey? _requested;
  int _cacheEpoch = 0;
  int _generation = 0;
  int _lifecycleEpoch = 0;
  ShareAction? _activeExport;
  bool get _exporting => _activeExport != null;
  final _instagramAvailability =
      <InstagramStoriesMode, InstagramStoriesAvailability>{};
  final _availabilityQueries =
      <InstagramStoriesMode, Future<InstagramStoriesAvailability>>{};

  InstagramStoriesMode? get _instagramMode => switch (_format) {
    EqShareFormat.information4By5 => InstagramStoriesMode.sticker,
    EqShareFormat.story9By16 => InstagramStoriesMode.background,
    EqShareFormat.landscape16By9 => null,
  };

  bool _isInstagramUnavailable(InstagramStoriesMode mode) =>
      _instagramAvailability[mode] == InstagramStoriesAvailability.unavailable;
  final _previewMessenger = GlobalKey<ScaffoldMessengerState>();
  final _previewScaffold = GlobalKey<ScaffoldState>();
  ({Object message, Future<SnackBarClosedReason> closed})? _feedback;

  bool get _canCustomize => !_exporting && _supportedFormats?.isEmpty != true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshInstagramAvailability();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      setState(() => ++_lifecycleEpoch);
    }
    if (state == AppLifecycleState.resumed && _route?.isCurrent == true) {
      _refreshInstagramAvailability();
    }
  }

  void _refreshInstagramAvailability() {
    if (!InstagramStories.isEnabled) return;
    for (final mode in InstagramStoriesMode.values) {
      final query = InstagramStories.availability(mode);
      _availabilityQueries[mode] = query;
      unawaited(_applyInstagramAvailability(mode, query));
    }
  }

  Future<void> _applyInstagramAvailability(
    InstagramStoriesMode mode,
    Future<InstagramStoriesAvailability> query,
  ) async {
    final availability = await query;
    if (!mounted || _availabilityQueries[mode] != query) return;
    setState(() {
      _instagramAvailability[mode] = availability;
      if (mode == _instagramMode &&
          availability != InstagramStoriesAvailability.unavailable &&
          _feedback?.message == EarthquakeShareFeedback.instagramUnavailable) {
        _dismissFeedback();
      }
    });
  }

  @override
  void didHaveMemoryPressure() {
    ++_cacheEpoch;
    _cache.clear();
  }

  void _invalidateSnapshot() {
    _input = null;
    _supportedFormats = null;
    _requested = null;
    _inFlight.clear();
    ++_cacheEpoch;
    _cache.clear();
    _replacePreview(null);
  }

  void _replacePreview(EarthquakeSharePreview? preview) {
    _visiblePreview?.image.dispose();
    _visiblePreview = preview;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _previewTimer?.cancel();
    _invalidateSnapshot();
    // Disposal waits for any render still running natively, then releases.
    unawaited(_renderer?.then((opened) => opened.valueOrNull?.dispose()));
    _renderer = null;
    super.dispose();
  }

  /// The sheet's renderer, opened by the first render that needs one. A
  /// failed open is not kept, so a retry opens again.
  Future<ReportPicture> _openRenderer() async {
    final opening = _renderer ??= widget.openRenderer();
    final opened = await opening;
    if (opened.valueOrNull case final renderer?) return renderer;
    if (identical(_renderer, opening)) _renderer = null;
    throw opened.failureOrNull!;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final locale = Localizations.localeOf(context);
    final previousTheme = _locale == null ? null : _theme;
    _appTheme = Theme.of(context).brightness == Brightness.dark
        ? EqTheme.dark
        : EqTheme.light;
    final localeChanged = locale != _locale;
    if (localeChanged || previousTheme != _theme) {
      if (localeChanged) {
        _replacePreview(null);
        _locale = locale;
      }
      _start();
    }
  }

  @override
  void didUpdateWidget(covariant EarthquakeShareSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.report != oldWidget.report ||
        !identical(widget.source, oldWidget.source)) {
      _invalidateSnapshot();
      _start();
    }
  }

  bool _isActive(int generation) =>
      mounted && generation == _generation && _route?.isCurrent == true;

  bool _isCurrent(int generation) =>
      _isActive(generation) && widget.isReportCurrent();

  void _start() {
    final generation = ++_generation;
    _dismissFeedback();
    _requested = null;
    _issue = null;
    _readyPng = null;
    _previewTimer?.cancel();
    _previewTimer = Timer(widget.renderTimeout, () {
      if (!_isActive(generation)) return;
      setState(() {
        // FFI must finish, but retry must not join the timed-out request.
        _inFlight.remove(_requested);
        _requested = null;
        ++_generation;
        _issue = EarthquakeShareIssue.timeout;
        _readyPng = null;
        _replacePreview(null);
      });
    });
    unawaited(_preparePreview(generation));
  }

  Future<void> _preparePreview(int generation) async {
    try {
      final locale = _locale!;
      if (locale != kHomeLocale) throw EarthquakeShareIssue.language;
      if (!_isCurrent(generation)) throw EarthquakeShareIssue.report;
      final input = _input ??= _adaptDisplayedSource();
      if (_supportedFormats == null) {
        final renderer = await _openRenderer();
        if (!_isCurrent(generation)) throw EarthquakeShareIssue.report;
        final supported =
            input.snapshot.usesLegacyIntensity &&
                !renderer.supportsLegacyIntensity
            ? const <EqShareFormat>{}
            : renderer.supportedShareFormats;
        setState(() {
          _supportedFormats = supported;
          if (!supported.contains(_format)) {
            if (supported.contains(EqShareFormat.information4By5)) {
              _format = EqShareFormat.information4By5;
            } else if (supported.contains(EqShareFormat.landscape16By9)) {
              _format = EqShareFormat.landscape16By9;
            }
          }
        });
      }
      final options = _options;
      if (!_supportedFormats!.contains(options.format)) {
        throw EarthquakeShareIssue.incompatible;
      }
      final png = await _generate(locale, input, options);
      if (!_isActive(generation)) return;
      if (!widget.isReportCurrent()) throw EarthquakeShareIssue.report;
      // The PNG cache stores compressed bytes. Keep the displayed frame
      // until the selected PNG has decoded, including on a cache hit.
      final image = await decodeEarthquakeSharePng(
        png,
        options.format,
        targetWidth: math.min(
          options.format.width,
          (1440 * options.format.width / options.format.height).round(),
        ),
      );
      if (!_isCurrent(generation)) {
        image.dispose();
        if (_isActive(generation)) throw EarthquakeShareIssue.report;
        return;
      }
      setState(() {
        _replacePreview((image: image, format: options.format));
        _readyPng = png;
      });
    } catch (error) {
      if (!_isActive(generation)) return;
      if (error is EarthquakeReportSourceException) {
        Log.warning('Earthquake sharing source ${widget.report.id}: $error');
      }
      setState(() {
        _issue = earthquakeShareIssueFor(error);
        _readyPng = null;
        _replacePreview(null);
      });
    } finally {
      if (generation == _generation) _previewTimer?.cancel();
    }
  }

  Future<Uint8List> _generate(
    Locale locale,
    EarthquakeShareInputV3 input,
    _ShareOptions options,
  ) async {
    final key = earthquakeShareRenderKey(
      input,
      format: options.format,
      mode: options.mode,
      theme: options.theme,
      locale: locale,
    );
    _requested = key;
    final cached = _cache.lookup(key);
    if (cached != null) return cached;
    return _inFlight[key] ?? _scheduleRender(key, input.bytes);
  }

  EarthquakeShareInputV3 _adaptDisplayedSource() {
    final source = widget.source;
    if (source.failureOrNull case final failure?) {
      final detail = failure is DecodeFailure ? failure.cause : null;
      Log.warning(
        'Earthquake sharing source ${widget.report.id}: ${detail ?? failure.message}',
      );
      throw EarthquakeShareIssue.report;
    }
    final snapshot = source.valueOrNull!;
    if (snapshot.reportId != widget.report.id ||
        snapshot.report != widget.report) {
      Log.warning(
        'Earthquake sharing source does not match ${widget.report.id}',
      );
      throw EarthquakeShareIssue.report;
    }
    return adaptEarthquakeShareSnapshotV3(snapshot);
  }

  Future<Uint8List> _scheduleRender(
    EarthquakeShareRenderKey key,
    Uint8List input,
  ) {
    late final Future<Uint8List> render;
    bool isPending() =>
        mounted &&
        _route?.isCurrent == true &&
        widget.isReportCurrent() &&
        identical(_inFlight[key], render);

    render = _renderTail
        .then((_) async {
          // Only start queued work for the selection the user landed on.
          if (!isPending() || _requested != key) {
            throw EarthquakeShareIssue.report;
          }
          final cacheEpoch = _cacheEpoch;
          final renderer = await _openRenderer();
          if (!isPending() || _requested != key) {
            throw EarthquakeShareIssue.report;
          }
          final response = await renderer.renderSharePngV3(
            input,
            mode: key.mode,
            theme: key.theme,
            format: key.format,
          );
          final png = (response.valueOrNull ?? (throw response.failureOrNull!))
              .asUnmodifiableView();
          if (!isPending()) throw EarthquakeShareIssue.report;
          final validation = await decodeEarthquakeSharePng(
            png,
            key.format,
            targetWidth: 256,
          );
          validation.dispose();

          // A completed render can be useful on a later selection. Preview
          // publication still depends on the current selection's generation.
          if (isPending() && cacheEpoch == _cacheEpoch) _cache.store(key, png);
          return png;
        })
        .whenComplete(() {
          if (identical(_inFlight[key], render)) _inFlight.remove(key);
        });
    _inFlight[key] = render;
    _renderTail = render.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return render;
  }

  Future<void> _export(
    int generation,
    Uint8List png,
    ShareAction action, {
    ShareOrigin? shareOrigin,
  }) async {
    if (_exporting || !_isCurrent(generation) || !identical(png, _readyPng)) {
      return;
    }
    final instagramMode = _instagramMode;
    if (action == ShareAction.instagramStories) {
      if (!InstagramStories.isEnabled) return;
      if (instagramMode == null || _isInstagramUnavailable(instagramMode)) {
        return;
      }
    }
    final availabilityQuery = _availabilityQueries[instagramMode];
    final lifecycle = _lifecycleEpoch;
    setState(() => _activeExport = action);
    final fileName =
        'dpip-earthquake-${widget.report.id}-${_options.fileSuffix}.png';
    Object? feedback;
    try {
      switch (action) {
        case ShareAction.share:
          if (shareOrigin == null) return;
          final result = await _sharePng(
            generation,
            png,
            fileName,
            shareOrigin,
            lifecycle,
          );
          if (result?.status == ShareResultStatus.unavailable) {
            feedback = EarthquakeShareFeedback.shareFailed;
          }
        case ShareAction.save:
          final result = await widget.saver.saveToGalleryIfCurrent(
            bytes: png,
            fileName: fileName,
            isCurrent: () => _isCurrent(generation),
          );
          feedback = result?.when(
            ok: (_) => EarthquakeShareFeedback.saved,
            err: imageSaveFailureReason,
          );
        case ShareAction.copy:
          if (await copyPngToClipboard(png)) {
            feedback = EarthquakeShareFeedback.copied;
          }
        case ShareAction.instagramStories:
          final handoff = await InstagramStories.sharePng(
            png,
            mode: instagramMode!,
            isCurrent: () =>
                lifecycle == _lifecycleEpoch &&
                _isCurrent(generation) &&
                identical(png, _readyPng),
            dark: _theme == EqTheme.dark,
          );
          feedback = switch (handoff) {
            null => null,
            InstagramStoriesHandoff.opened =>
              EarthquakeShareFeedback.instagramOpened,
            InstagramStoriesHandoff.unavailable =>
              EarthquakeShareFeedback.instagramUnavailable,
            InstagramStoriesHandoff.failed =>
              EarthquakeShareFeedback.instagramLaunchFailed,
          };
      }
    } catch (error, stackTrace) {
      Log.handle(
        error,
        stackTrace,
        'Exporting the earthquake share image failed',
      );
      feedback = switch (action) {
        ShareAction.save => ImageSaveFailureReason.failed,
        ShareAction.copy => EarthquakeShareFeedback.copyFailed,
        ShareAction.share => EarthquakeShareFeedback.shareFailed,
        ShareAction.instagramStories =>
          EarthquakeShareFeedback.instagramLaunchFailed,
      };
    } finally {
      if (mounted) {
        setState(() {
          _activeExport = null;
          if (!_isCurrent(generation)) return;
          if (feedback == EarthquakeShareFeedback.instagramUnavailable &&
              _availabilityQueries[instagramMode] == availabilityQuery) {
            // A real handoff is newer evidence than this mode's entry query.
            _availabilityQueries.remove(instagramMode);
            _instagramAvailability[instagramMode!] =
                InstagramStoriesAvailability.unavailable;
          }
        });
        if (feedback != null && lifecycle == _lifecycleEpoch) {
          _showFeedback(generation, feedback);
        }
      }
    }
  }

  Future<ShareResult?> _sharePng(
    int generation,
    Uint8List bytes,
    String fileName,
    ShareOrigin shareOrigin,
    int lifecycle,
  ) async {
    Future<ShareResult?> present(XFile file) async {
      if (!_isCurrent(generation) || lifecycle != _lifecycleEpoch) return null;
      final origin = shareOrigin();
      if (origin == null || !origin.isFinite || origin.isEmpty) return null;
      final share = widget.share ?? SharePlus.instance.share;
      return share(
        ShareParams(
          files: [file],
          fileNameOverrides: widget.share == null ? null : [fileName],
          sharePositionOrigin: origin,
        ),
      );
    }

    if (widget.share != null) {
      return present(XFile.fromData(bytes, mimeType: 'image/png'));
    }
    return withEarthquakeSharePngFile(bytes, fileName, present);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final generation = _generation;
    final current = widget.isReportCurrent();
    final issue = current ? _issue : EarthquakeShareIssue.report;
    final png = current && issue == null ? _readyPng : null;
    final instagramMode = _instagramMode;
    final offerInstagram =
        InstagramStories.isEnabled &&
        instagramMode != null &&
        !_isInstagramUnavailable(instagramMode);
    final lifecycle = _lifecycleEpoch;
    final message = issue?.message(l10n);
    final canConfigure =
        issue != EarthquakeShareIssue.language &&
        issue != EarthquakeShareIssue.report &&
        issue != EarthquakeShareIssue.renderer;
    final preview = _buildPreview(
      context,
      message: message,
      coverage: issue == EarthquakeShareIssue.coverage,
      canRetry:
          issue == EarthquakeShareIssue.failed ||
          issue == EarthquakeShareIssue.timeout,
    );
    final header = earthquakeShareHeader(context);

    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideBySide =
              constraints.maxWidth >= 600 && constraints.maxHeight < 504;
          final width =
              (sideBySide ? constraints.maxWidth / 2 : constraints.maxWidth) -
              2 * AppSpacing.lg;
          final enabled = canConfigure && _canCustomize;
          final toolbar = EarthquakeShareFormatBar(
            availableWidth: width,
            format: _format,
            supportedFormats: _supportedFormats,
            enabled: enabled,
            onChanged: _selectFormat,
          );
          final settings = EarthquakeShareCustomization(
            availableWidth: width,
            appearanceOverride: _appearanceOverride,
            mode: _mode,
            showsMap: _options.showsMap,
            enabled: enabled,
            onAppearanceChanged: _selectAppearance,
            onModeChanged: _selectMode,
          );
          final actions = ShareActionRow(
            // Drop the overlay and any pending menu gesture with its source.
            key: ValueKey((
              generation,
              lifecycle,
              offerInstagram,
              current,
              _route?.isCurrent,
            )),
            offerInstagram: offerInstagram,
            busy: _activeExport,
            onAction: png == null
                ? null
                : (action, origin) {
                    if (lifecycle != _lifecycleEpoch) return;
                    unawaited(
                      _export(generation, png, action, shareOrigin: origin),
                    );
                  },
          );

          // SliverFillRemaining measures this minimum, then allocates all
          // surplus height to the preview. Never ask the image, spinner or
          // error text for its intrinsic height.
          final minimum = math.max(
            InstagramStories.isEnabled && _locale == kHomeLocale
                ? earthquakeShareFeedbackHeight(
                    context,
                    width,
                    l10n.reportShareInstagramOpened,
                  )
                : 3 * kMinInteractiveDimension,
            math.min(width * 9 / 16, constraints.maxHeight / 3),
          );
          return earthquakeShareLayout(
            sideBySide: sideBySide,
            header: header,
            imageArea: earthquakeShareImageArea(
              toolbar: toolbar,
              preview: preview,
              previewScrolls: message != null,
              minimumHeight: minimum,
              messengerKey: _previewMessenger,
              scaffoldKey: _previewScaffold,
            ),
            controls: earthquakeShareControls(
              settings: settings,
              actions: actions,
            ),
          );
        },
      ),
    );
  }

  void _selectFormat(EqShareFormat format) {
    if (!_canCustomize || format == _format) return;
    setState(() {
      _format = format;
      _start();
    });
  }

  void _selectAppearance(EqTheme? appearance) {
    if (!_canCustomize || appearance == _appearanceOverride) return;
    setState(() {
      final previousTheme = _theme;
      _appearanceOverride = appearance;
      if (previousTheme != _theme) _start();
    });
  }

  void _selectMode(EqMapMode mode) {
    if (!_canCustomize || mode == _mode || !_options.showsMap) return;
    setState(() {
      _mode = mode;
      _start();
    });
  }

  void _dismissFeedback() {
    if (_feedback == null) return;
    _feedback = null;
    _previewMessenger.currentState?.removeCurrentSnackBar();
  }

  void _showFeedback(int generation, Object feedback) {
    if (!_isCurrent(generation)) return;
    final messenger = _previewMessenger.currentState;
    final scaffold = _previewScaffold.currentState;
    if (messenger == null ||
        !messenger.mounted ||
        scaffold == null ||
        !scaffold.mounted ||
        ScaffoldMessenger.maybeOf(scaffold.context) != messenger) {
      return;
    }
    final box = scaffold.context.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        !box.size.isFinite ||
        box.size.isEmpty) {
      return;
    }
    // A page-level messenger sits behind the modal barrier. This scaffold
    // occupies only the preview, so even a large message leaves the controls
    // tappable. In a scrolled sheet reveal the preview only when needed.
    final snack = earthquakeShareFeedbackSnackBar(
      context,
      feedback,
      maxHeight: box.size.height,
    );
    box.showOnScreen();
    // showSnackBar queues by default. Keep the previous result until the
    // replacement and its local presentation target are both ready.
    _dismissFeedback();
    final bar = messenger.showSnackBar(
      snack,
      snackBarAnimationStyle: earthquakeShareReducesMotion(context)
          ? AnimationStyle.noAnimation
          : null,
    );
    _feedback = (message: feedback, closed: bar.closed);
    unawaited(
      bar.closed.then((_) {
        if (mounted && identical(_feedback?.closed, bar.closed)) {
          _feedback = null;
        }
      }),
    );
  }

  Widget _buildPreview(
    BuildContext context, {
    required String? message,
    required bool coverage,
    required bool canRetry,
  }) {
    if (message != null) {
      return earthquakeShareProblem(
        context,
        message: message,
        coverage: coverage,
        offerInformationCard:
            coverage &&
            _options.showsMap &&
            _supportedFormats?.contains(EqShareFormat.information4By5) == true,
        onInformationCard: _exporting
            ? null
            : () {
                if (_issue != EarthquakeShareIssue.coverage ||
                    !_options.showsMap ||
                    !_isCurrent(_generation)) {
                  return;
                }
                _selectFormat(EqShareFormat.information4By5);
              },
        onRetry: canRetry ? () => setState(_start) : null,
      );
    }
    return earthquakeSharePicture(
      context,
      _visiblePreview,
      current: _readyPng != null,
    );
  }
}
