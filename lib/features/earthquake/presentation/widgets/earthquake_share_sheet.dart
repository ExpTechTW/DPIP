import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/core/platform/image_clipboard.dart';
import 'package:dpip/core/platform/image_saver.dart';
import 'package:dpip/core/platform/instagram_stories.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/earthquake/domain/earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/earthquake_report_snapshot.dart';
import 'package:dpip/features/earthquake/domain/earthquake_share_input_v3.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share_customization.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share_png_cache.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_image_save_feedback.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:dpip/shared/widgets/share_action_row.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

enum _ShareIssue {
  language,
  report,
  renderer,
  incompatible,
  coverage,
  timeout,
  failed,
}

enum _ExportFeedback {
  saved,
  copied,
  copyFailed,
  shareFailed,
  instagramOpened,
  instagramUnavailable,
  instagramLaunchFailed,
}

enum _ExportAction { save, copy, share, instagramStories }

typedef _SnapshotKey = ({
  String reportId,
  String bodySha256,
  String contentSha256,
});

typedef _RenderKey = ({
  _SnapshotKey snapshot,
  int schemaVersion,
  ({String revision, String assets, String profile}) renderer,
  EqShareFormat format,
  EqMapMode mode,
  EqTheme theme,
  Locale locale,
});

/// Displays and exports the current PNG rendered for one report.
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
  ({ui.Image image, EqShareFormat format})? _visiblePreview;
  Uint8List? _readyPng;
  _ShareIssue? _issue;
  Set<EqShareFormat>? _supportedFormats;
  Timer? _previewTimer;
  final _cache = EarthquakeSharePngCache<_RenderKey>();
  final _inFlight = <_RenderKey, Future<Uint8List>>{};

  /// The renderer this sheet opened, kept until the sheet closes.
  ///
  /// Opening one loads ~13.8 MB of fonts and creates the native renderer;
  /// opened per render, every format, style or theme tap paid for it again.
  /// One renderer queues its own requests, so every render can share it.
  Future<Result<ReportPicture>>? _renderer;
  Future<void> _renderTail = Future.value();
  EarthquakeShareInputV3? _input;
  _RenderKey? _requested;
  int _cacheEpoch = 0;
  int _generation = 0;
  int _instagramLifecycleEpoch = 0;
  _ExportAction? _activeExport;
  bool get _exporting => _activeExport != null;
  final _systemShareButton = GlobalKey();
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
  Object? _feedback;

  bool get _canCustomize => !_exporting && _supportedFormats?.isEmpty != true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshInstagramAvailability();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) ++_instagramLifecycleEpoch;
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
          _feedback == _ExportFeedback.instagramUnavailable) {
        _feedback = null;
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
    _requested = null;
    _inFlight.clear();
    ++_cacheEpoch;
    _cache.clear();
    _replacePreview(null);
  }

  void _replacePreview(({ui.Image image, EqShareFormat format})? preview) {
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
    _feedback = null;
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
        _issue = _ShareIssue.timeout;
        _readyPng = null;
        _replacePreview(null);
      });
    });
    unawaited(_preparePreview(generation));
  }

  Future<void> _preparePreview(int generation) async {
    try {
      final locale = _locale!;
      if (locale != kHomeLocale) throw _ShareIssue.language;
      if (!_isCurrent(generation)) throw _ShareIssue.report;
      final input = _input ??= _adaptDisplayedSource();
      if (_supportedFormats == null) {
        final renderer = await _openRenderer();
        if (!_isCurrent(generation)) throw _ShareIssue.report;
        final supported = renderer.supportedShareFormats;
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
        throw _ShareIssue.incompatible;
      }
      final png = await _generate(locale, input, options);
      if (!_isActive(generation)) return;
      if (!widget.isReportCurrent()) throw _ShareIssue.report;
      // The PNG cache stores compressed bytes. Keep the displayed frame
      // until the selected PNG has decoded, including on a cache hit.
      final image = await _decodePreview(
        png,
        options.format,
        targetWidth: math.min(
          options.format.width,
          (1440 * options.format.width / options.format.height).round(),
        ),
      );
      if (!_isCurrent(generation)) {
        image.dispose();
        if (_isActive(generation)) throw _ShareIssue.report;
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
        _issue = _issueFor(error);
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
    final key = (
      snapshot: (
        reportId: input.snapshot.reportId,
        bodySha256: input.snapshot.bodySha256,
        contentSha256: input.contentSha256,
      ),
      schemaVersion: 3,
      renderer: ReportPicture.cacheIdentity,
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
      throw _ShareIssue.report;
    }
    final snapshot = source.valueOrNull!;
    if (snapshot.reportId != widget.report.id ||
        snapshot.report != widget.report) {
      Log.warning(
        'Earthquake sharing source does not match ${widget.report.id}',
      );
      throw _ShareIssue.report;
    }
    return adaptEarthquakeShareSnapshotV3(snapshot);
  }

  Future<Uint8List> _scheduleRender(_RenderKey key, Uint8List input) {
    late final Future<Uint8List> render;
    bool isPending() =>
        mounted &&
        _route?.isCurrent == true &&
        widget.isReportCurrent() &&
        identical(_inFlight[key], render);

    render = _renderTail
        .then((_) async {
          // Only start queued work for the selection the user landed on.
          if (!isPending() || _requested != key) throw _ShareIssue.report;
          final cacheEpoch = _cacheEpoch;
          final renderer = await _openRenderer();
          if (!isPending() || _requested != key) throw _ShareIssue.report;
          final response = await renderer.renderSharePngV3(
            input,
            mode: key.mode,
            theme: key.theme,
            format: key.format,
          );
          final png = (response.valueOrNull ?? (throw response.failureOrNull!))
              .asUnmodifiableView();
          if (!isPending()) throw _ShareIssue.report;
          final validation = await _decodePreview(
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

  Future<ui.Image> _decodePreview(
    Uint8List png,
    EqShareFormat format, {
    required int targetWidth,
  }) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(png);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (descriptor.width != format.width ||
            descriptor.height != format.height) {
          throw const FormatException('Unexpected report PNG dimensions');
        }
        final codec = await descriptor.instantiateCodec(
          targetWidth: targetWidth,
        );
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<void> _export(
    int generation,
    Uint8List png,
    _ExportAction action, {
    Rect? shareOrigin,
  }) async {
    if (_exporting || !_isCurrent(generation) || !identical(png, _readyPng)) {
      return;
    }
    final instagramMode = _instagramMode;
    if (action == _ExportAction.instagramStories &&
        (!InstagramStories.isEnabled ||
            instagramMode == null ||
            _isInstagramUnavailable(instagramMode))) {
      return;
    }
    final availabilityQuery = _availabilityQueries[instagramMode];
    setState(() {
      _activeExport = action;
      _feedback = null;
    });
    final fileName =
        'dpip-earthquake-${widget.report.id}-${_options.fileSuffix}.png';
    Object? feedback;
    try {
      switch (action) {
        case _ExportAction.share:
          final result = await _sharePng(
            generation,
            png,
            fileName,
            shareOrigin!,
          );
          if (result?.status == ShareResultStatus.unavailable) {
            feedback = _ExportFeedback.shareFailed;
          }
        case _ExportAction.save:
          final result = await widget.saver.saveToGalleryIfCurrent(
            bytes: png,
            fileName: fileName,
            isCurrent: () => _isCurrent(generation),
          );
          feedback = result?.when(
            ok: (_) => _ExportFeedback.saved,
            err: imageSaveFailureReason,
          );
        case _ExportAction.copy:
          if (await copyPngToClipboard(png)) feedback = _ExportFeedback.copied;
        case _ExportAction.instagramStories:
          final lifecycleEpoch = _instagramLifecycleEpoch;
          final handoff = await InstagramStories.sharePng(
            png,
            mode: instagramMode!,
            isCurrent: () =>
                lifecycleEpoch == _instagramLifecycleEpoch &&
                _isCurrent(generation) &&
                identical(png, _readyPng),
            dark: _theme == EqTheme.dark,
          );
          feedback = switch (handoff) {
            null => null,
            InstagramStoriesHandoff.opened => _ExportFeedback.instagramOpened,
            InstagramStoriesHandoff.unavailable =>
              _ExportFeedback.instagramUnavailable,
            InstagramStoriesHandoff.failed =>
              _ExportFeedback.instagramLaunchFailed,
          };
      }
    } catch (error, stackTrace) {
      Log.handle(
        error,
        stackTrace,
        'Exporting the earthquake share image failed',
      );
      feedback = switch (action) {
        _ExportAction.save => ImageSaveFailureReason.failed,
        _ExportAction.copy => _ExportFeedback.copyFailed,
        _ExportAction.share => _ExportFeedback.shareFailed,
        _ExportAction.instagramStories => _ExportFeedback.instagramLaunchFailed,
      };
    } finally {
      if (mounted) {
        setState(() {
          _activeExport = null;
          if (!_isCurrent(generation)) return;
          _feedback = feedback;
          if (feedback == _ExportFeedback.instagramUnavailable &&
              _availabilityQueries[instagramMode] == availabilityQuery) {
            // A real handoff is newer evidence than this mode's entry query.
            _availabilityQueries.remove(instagramMode);
            _instagramAvailability[instagramMode!] =
                InstagramStoriesAvailability.unavailable;
          }
        });
      }
    }
  }

  Future<ShareResult?> _sharePng(
    int generation,
    Uint8List bytes,
    String fileName,
    Rect origin,
  ) async {
    if (widget.share case final share?) {
      return share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: [fileName],
          sharePositionOrigin: origin,
        ),
      );
    }

    final cache = await getTemporaryDirectory();
    final directory = await cache.createTemp('dpip-earthquake-share-');
    try {
      final file = File.fromUri(directory.uri.resolve(fileName));
      await file.writeAsBytes(bytes);
      if (!_isCurrent(generation)) return null;
      return await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      // Android's chooser uses Share Plus's separate shared cache. On iOS
      // the activity controller has completed before the future returns.
      try {
        await directory.delete(recursive: true);
      } on FileSystemException catch (error) {
        Log.warning('Could not remove temporary earthquake image: $error');
      }
    }
  }

  _ShareIssue _issueFor(Object error) => switch (error) {
    _ShareIssue issue => issue,
    EarthquakeReportSourceException() => _ShareIssue.report,
    ReportPictureFailure(
      reason: ReportPictureFailureReason.basemapCoverageOutsideVerifiedRegion,
    ) =>
      _ShareIssue.coverage,
    ReportPictureFailure(reason: ReportPictureFailureReason.unavailable) =>
      _ShareIssue.renderer,
    ReportPictureFailure(
      reason: ReportPictureFailureReason.unsupportedAbi ||
          ReportPictureFailureReason.unsupportedFeature,
    ) =>
      _ShareIssue.incompatible,
    ReportPictureFailure(
      reason: ReportPictureFailureReason.invalidInput ||
          ReportPictureFailureReason.unsupportedVersion ||
          ReportPictureFailureReason.limitExceeded,
    ) =>
      _ShareIssue.report,
    _ => _ShareIssue.failed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final generation = _generation;
    final current = widget.isReportCurrent();
    final issue = current ? _issue : _ShareIssue.report;
    final png = current && issue == null ? _readyPng : null;
    final showInstagram = InstagramStories.isEnabled;
    final instagramReason = showInstagram ? _instagramReason(l10n) : null;
    final message = switch (issue) {
      _ShareIssue.language => l10n.reportShareUnsupportedLanguage,
      _ShareIssue.report => l10n.reportShareUnsupportedReport,
      _ShareIssue.renderer => l10n.reportShareRendererUnavailable,
      _ShareIssue.incompatible => l10n.reportShareRendererIncompatible,
      _ShareIssue.coverage => l10n.reportShareCoverageMessage,
      _ShareIssue.timeout => l10n.reportShareTimeout,
      _ShareIssue.failed => l10n.reportShareRenderFailed,
      null => null,
    };
    final theme = Theme.of(context);
    final showOptions =
        issue != _ShareIssue.language &&
        issue != _ShareIssue.report &&
        issue != _ShareIssue.renderer;
    final preview = _buildPreview(
      context,
      message: message,
      coverage: issue == _ShareIssue.coverage,
      canRetry: issue == _ShareIssue.failed || issue == _ShareIssue.timeout,
    );
    final options = showOptions
        ? EarthquakeShareCustomization(
            format: _format,
            supportedFormats: _supportedFormats,
            appearanceOverride: _appearanceOverride,
            mode: _mode,
            showsMap: _options.showsMap,
            enabled: _canCustomize,
            onFormatChanged: _selectFormat,
            onAppearanceChanged: _selectAppearance,
            onModeChanged: _selectMode,
          )
        : null;
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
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
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: l10n.commonClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sideBySide =
                      constraints.maxWidth >= 568 &&
                      constraints.maxHeight < 440;
                  final width = sideBySide
                      ? (constraints.maxWidth - AppSpacing.lg) / 2
                      : constraints.maxWidth;
                  final actions = _buildActionArea(
                    l10n,
                    generation,
                    png,
                    showInstagram: showInstagram,
                    instagramReason: instagramReason,
                    feedback: _feedback,
                    width: width,
                  );
                  final controls = [
                    ?options,
                    actions,
                    const SizedBox(height: AppSpacing.sm),
                  ];
                  if (sideBySide) {
                    return Row(
                      children: [
                        Expanded(
                          child: message == null
                              ? preview
                              : Center(
                                  child: SingleChildScrollView(
                                    primary: false,
                                    child: preview,
                                  ),
                                ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          child: _fillOrScroll(
                            Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: controls,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return _fillOrScroll(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: message == null
                              // When controls need more room, retain a useful
                              // preview and scroll the sheet as a single column.
                              ? SizedBox(
                                  height: math.min(
                                    width * 9 / 16,
                                    constraints.maxHeight / 2,
                                  ),
                                  child: preview,
                                )
                              : preview,
                        ),
                        if (options != null)
                          const SizedBox(height: AppSpacing.sm),
                        ...controls,
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fillOrScroll(Widget child) => CustomScrollView(
    primary: false,
    slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
  );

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

  String? _instagramReason(AppLocalizations l10n) {
    final mode = _instagramMode;
    if (mode == null) return l10n.reportShareInstagramUnsupportedFormat;
    if (_isInstagramUnavailable(mode)) {
      return l10n.reportShareInstagramUnavailable;
    }
    return null;
  }

  Widget _buildExportStatus(
    AppLocalizations l10n, {
    required Object? feedback,
    String? instagramReason,
  }) {
    final message = switch (feedback) {
      _ExportFeedback.saved => l10n.reportDetailImageSaved,
      _ExportFeedback.copied => l10n.reportShareCopied,
      _ExportFeedback.copyFailed => l10n.reportShareCopyFailed,
      ImageSaveFailureReason reason => reason.message(l10n),
      _ExportFeedback.instagramOpened => l10n.reportShareInstagramOpened,
      _ExportFeedback.instagramUnavailable =>
        l10n.reportShareInstagramUnavailable,
      _ExportFeedback.instagramLaunchFailed =>
        l10n.reportShareInstagramLaunchFailed,
      _ExportFeedback.shareFailed => l10n.reportShareExportFailed,
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (instagramReason != null && instagramReason != message)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            // The disabled Instagram button also exposes this reason as a hint.
            child: ExcludeSemantics(child: Text(instagramReason)),
          ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Semantics(liveRegion: true, child: Text(message)),
          ),
        if (feedback == ImageSaveFailureReason.permissionSettingsRequired)
          TextButton(
            onPressed: openAppSettingsPage,
            child: Text(l10n.permissionOpenSettings),
          ),
      ],
    );
  }

  Widget _buildActionArea(
    AppLocalizations l10n,
    int generation,
    Uint8List? png, {
    required bool showInstagram,
    required String? instagramReason,
    required Object? feedback,
    required double width,
  }) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (feedback != null || instagramReason != null) ...[
          _buildExportStatus(
            l10n,
            feedback: feedback,
            instagramReason: instagramReason,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (showInstagram)
          _buildSocialActions(l10n, generation, png, instagramReason, width)
        else
          _buildActions(l10n, generation, png),
      ],
    ),
  );

  Widget _buildSocialActions(
    AppLocalizations l10n,
    int generation,
    Uint8List? png,
    String? instagramReason,
    double width,
  ) {
    VoidCallback? callback(_ExportAction action) {
      if (png == null || _exporting) return null;
      return () {
        final box = action == _ExportAction.share
            ? _systemShareButton.currentContext!.findRenderObject()!
                  as RenderBox
            : null;
        unawaited(
          _export(
            generation,
            png,
            action,
            shareOrigin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      };
    }

    String? progress(_ExportAction action) =>
        _activeExport == action ? l10n.reportShareExporting : null;

    return ShareActionRow(
      availableWidth: width,
      actions: [
        ShareActionButton(
          icon: Icons.photo_camera_outlined,
          label: l10n.reportShareInstagram,
          accessibilityLabel: l10n.reportShareInstagramAccessibility,
          disabledReason: instagramReason,
          onPressed: instagramReason == null
              ? callback(_ExportAction.instagramStories)
              : null,
          progressLabel: progress(_ExportAction.instagramStories),
        ),
        ShareActionButton(
          icon: Icons.content_copy_outlined,
          label: l10n.reportShareCopy,
          onPressed: callback(_ExportAction.copy),
          progressLabel: progress(_ExportAction.copy),
        ),
        ShareActionButton(
          icon: Icons.download_outlined,
          label: l10n.reportShareSave,
          onPressed: callback(_ExportAction.save),
          progressLabel: progress(_ExportAction.save),
        ),
        ShareActionButton(
          key: _systemShareButton,
          icon: Icons.share_outlined,
          label: l10n.reportShareSend,
          accessibilityLabel: l10n.reportShareSystemShare,
          primary: true,
          onPressed: callback(_ExportAction.share),
          progressLabel: progress(_ExportAction.share),
        ),
      ],
    );
  }

  Widget _buildPreview(
    BuildContext context, {
    required String? message,
    required bool coverage,
    required bool canRetry,
  }) {
    final l10n = AppLocalizations.of(context);
    if (message != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (coverage) ...[
            Semantics(
              header: true,
              child: Text(
                l10n.reportShareCoverageTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Semantics(liveRegion: true, child: Text(message)),
          if (coverage &&
              _options.showsMap &&
              _supportedFormats?.contains(EqShareFormat.information4By5) ==
                  true)
            TextButton(
              onPressed: _exporting
                  ? null
                  : () {
                      if (_issue != _ShareIssue.coverage ||
                          !_options.showsMap ||
                          !_isCurrent(_generation)) {
                        return;
                      }
                      _selectFormat(EqShareFormat.information4By5);
                    },
              child: Text(l10n.reportShareSwitchToInformationCard),
            ),
          if (canRetry)
            TextButton(
              onPressed: () => setState(_start),
              child: Text(l10n.commonRetry),
            ),
        ],
      );
    }

    final preview = _visiblePreview;
    return Center(
      child: preview == null
          ? CircularProgressIndicator(semanticsLabel: l10n.commonLoading)
          : Semantics(
              image: true,
              liveRegion: true,
              // Keep the label constant across pending selections. It changes
              // only once when updating starts and once when the PNG is ready.
              label: _readyPng == null
                  ? l10n.reportSharePreviewUpdating
                  : l10n.reportSharePreview,
              child: AspectRatio(
                aspectRatio: preview.format.width / preview.format.height,
                child: RawImage(image: preview.image, fit: BoxFit.contain),
              ),
            ),
    );
  }

  Widget _buildActions(AppLocalizations l10n, int generation, Uint8List? png) {
    final enabled = png != null && !_exporting;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        OutlinedButton.icon(
          onPressed: enabled
              ? () => _export(generation, png, _ExportAction.copy)
              : null,
          icon: const Icon(Icons.content_copy_outlined),
          label: Text(l10n.reportShareCopy),
        ),
        OutlinedButton.icon(
          onPressed: enabled
              ? () => _export(generation, png, _ExportAction.save)
              : null,
          icon: const Icon(Icons.download_outlined),
          label: Text(l10n.reportShareSave),
        ),
        Builder(
          builder: (buttonContext) => FilledButton.icon(
            onPressed: enabled
                ? () {
                    final box = buttonContext.findRenderObject()! as RenderBox;
                    _export(
                      generation,
                      png,
                      _ExportAction.share,
                      shareOrigin: box.localToGlobal(Offset.zero) & box.size,
                    );
                  }
                : null,
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.reportShareSend),
          ),
        ),
      ],
    );
  }
}
