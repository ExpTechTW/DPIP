import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/native_library.dart';
import 'package:dpip/shared/seismic/report_picture/eq_report_pic_bindings.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

export 'eq_report_pic_bindings.dart'
    show EqMapMode, EqShareFormat, EqTheme, reportPictureStoryQa;

enum _ShareSchema { v2, v3 }

/// Renders Share Render Input into a Dart-owned PNG at a native share format.
final class ReportPicture {
  ReportPicture._(
    this._render,
    this._release, {
    required this.supportedShareFormats,
    required this.supportsLegacyIntensity,
  });

  @visibleForTesting
  ReportPicture.forTesting(
    Future<Uint8List> Function(Uint8List, EqMapMode, EqTheme, EqShareFormat)
    render,
    this._release, {
    this.supportsLegacyIntensity = false,
    bool supportsProductionStory9By16 = false,
    bool supportsLandscape16By9 = true,
    bool supportsInformation4By5 = true,
  }) : supportedShareFormats = Set.unmodifiable({
         if (supportsLandscape16By9) EqShareFormat.landscape16By9,
         if (supportsInformation4By5) EqShareFormat.information4By5,
         if (supportsProductionStory9By16) EqShareFormat.story9By16,
       }),
       _render = ((_, input, mode, theme, format) =>
           render(input, mode, theme, format));

  static const libraryName = reportPictureStoryQa
      ? 'eq_report_pic_story_qa'
      : 'eq_report_pic';

  /// The verified manifest fingerprints the bundled fonts and embedded assets.
  static const cacheIdentity = (
    revision: String.fromEnvironment('DPIP_EQR_REVISION'),
    assets: String.fromEnvironment('DPIP_EQR_MANIFEST_SHA256'),
    profile: libraryName,
  );

  static const _maxInputBytes = 1024 * 1024;

  /// The bundled fonts, in the order the renderer takes them, each with the
  /// SHA-256 of the approved eq-report-pic package's copy.
  @visibleForTesting
  static const fontAssets = _fontAssets;
  static const _fontAssets = [
    (
      'mplus-2p-bold.ttf',
      '6f1d3d4e52a27922f613861ce7013570a0d3e7ced2a63133656764bbad8bb377',
    ),
    (
      'GenShinGothic-Bold.ttf',
      '5d2e4192894bf9c41c8fee25ff1c5a1af983e2d489f66f3d6f98f1ac6a6211dd',
    ),
    (
      'NotoSansTC-Black.ttf',
      '4dd7294060de686017dfa58c999f02ccbb2658a8519f897fa3681e33a66d6aaa',
    ),
  ];

  final Future<Uint8List> Function(
    _ShareSchema,
    Uint8List,
    EqMapMode,
    EqTheme,
    EqShareFormat,
  )
  _render;
  final void Function() _release;

  /// Whether a renderer in this process was created from fonts that hashed to
  /// [_fontAssets].
  ///
  /// The fonts are ~13.8 MB, and SHA-256 over that in Dart is a stall a
  /// low-end phone shows. So the hash runs once per process, and in the worker
  /// that creates the renderer, over the exact bytes that renderer is given.
  /// Later opens read the same assets again without hashing them: the asset
  /// bundle is part of the installed package, read-only and fixed for the life
  /// of the process (an update replaces the process), so what they read is
  /// byte for byte what was verified. Keeping the verified copies instead
  /// would hold 13.8 MB for the rest of the session to save a read.
  static bool _fontsVerified = false;

  /// Formats advertised by the loaded renderer for the app's v3 share flow.
  final Set<EqShareFormat> supportedShareFormats;
  final bool supportsLegacyIntensity;

  bool get supportsProductionStory9By16 =>
      supportedShareFormats.contains(EqShareFormat.story9By16);
  Future<void> _pending = Future.value();
  Future<void>? _disposal;

  /// Reads the loaded library's version without loading fonts or rendering.
  static Result<String> nativeVersion({Result<DynamicLibrary>? library}) {
    final probe = probeReportPictureBindings(
      library ?? NativeLibrary.open(libraryName),
      fromProcess: library == null && Platform.isIOS,
    );
    try {
      return probe.map((bindings) => bindings.version);
    } on FormatException catch (error) {
      return Err(
        ReportPictureFailure(
          ReportPictureFailureReason.unsupportedAbi,
          '$error',
        ),
      );
    }
  }

  /// Checks native support before loading fonts and creating the renderer.
  static Future<Result<ReportPicture>> open() => _open(_ShareSchema.v3);

  /// Opens an explicitly legacy renderer for v2 compatibility tooling.
  static Future<Result<ReportPicture>> openLegacyV2() => _open(_ShareSchema.v2);

  static Future<Result<ReportPicture>> _open(_ShareSchema schema) async {
    final probe = _openBindings(schema);
    final bindings = probe.valueOrNull;
    if (bindings == null) return Err(probe.failureOrNull!);

    try {
      final fonts = <Uint8List>[];
      for (final (name, _) in _fontAssets) {
        final data = await rootBundle.load('assets/fonts/report/$name');
        fonts.add(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
      final address = await _createRenderer(
        fonts,
        schema,
        verify: _fontsVerified ? null : _fontAssets,
      );
      _fontsVerified = true;
      return Ok(
        ReportPicture._(
          (schema, input, mode, theme, format) =>
              _renderInIsolate(address, schema, input, mode, theme, format),
          () => bindings.freeRenderer(address),
          supportsLegacyIntensity:
              schema == _ShareSchema.v3 && bindings.supportsLegacyIntensity,
          supportedShareFormats: schema == _ShareSchema.v3
              ? bindings.supportedShareFormats
              : const {},
        ),
      );
    } catch (error) {
      return Err(
        ReportPictureFailure(
          ReportPictureFailureReason.unavailable,
          'The native report renderer could not start: $error',
        ),
      );
    }
  }

  /// Renders schema 3 in the background, without falling back to schema 2.
  Future<Result<Uint8List>> renderSharePngV3(
    Uint8List json, {
    EqMapMode mode = EqMapMode.cluster,
    EqTheme theme = EqTheme.light,
    EqShareFormat format = EqShareFormat.landscape16By9,
  }) => _enqueue(_ShareSchema.v3, json, mode, theme, format);

  /// Explicit compatibility entry for original UTF-8 schema 2 bytes.
  Future<Result<Uint8List>> renderSharePngV2(
    Uint8List json, {
    EqMapMode mode = EqMapMode.cluster,
    EqTheme theme = EqTheme.light,
    EqShareFormat format = EqShareFormat.landscape16By9,
  }) => _enqueue(_ShareSchema.v2, json, mode, theme, format);

  // Bound the live PNG canvases and copy the caller's bytes before yielding.
  // A failed request leaves the renderer ready for the next one.
  Future<Result<Uint8List>> _enqueue(
    _ShareSchema schema,
    Uint8List json,
    EqMapMode mode,
    EqTheme theme,
    EqShareFormat format,
  ) {
    if (_disposal != null) {
      return Future.value(
        const Err(
          ReportPictureFailure(
            ReportPictureFailureReason.disposed,
            'The report picture renderer has been disposed',
          ),
        ),
      );
    }
    if (json.length > _maxInputBytes) {
      return Future.value(
        Err(
          ReportPictureFailure(
            ReportPictureFailureReason.limitExceeded,
            'Share Render Input ${schema.name} exceeds 1 MiB',
          ),
        ),
      );
    }

    final input = Uint8List.fromList(json);
    final render = _pending.then(
      (_) => _renderRequest(() => _render(schema, input, mode, theme, format)),
    );
    _pending = render.then((_) {});
    return render;
  }

  /// Stops accepting work and frees the handle once scheduled calls finish.
  /// Dropping a render Future does not cancel its synchronous FFI call.
  Future<void> dispose() => _disposal ??= _pending.then((_) => _release());
}

Result<EqReportPicBindings> _openBindings(_ShareSchema schema) =>
    probeReportPictureBindings(
      NativeLibrary.open(ReportPicture.libraryName),
      fromProcess: Platform.isIOS,
      legacyV2: schema == _ShareSchema.v2,
    );

@visibleForTesting
Result<EqReportPicBindings> probeReportPictureBindings(
  Result<DynamicLibrary> probe, {
  required bool fromProcess,
  bool legacyV2 = false,
}) {
  final library = probe.valueOrNull;
  if (library == null) {
    return Err(
      ReportPictureFailure(
        ReportPictureFailureReason.unavailable,
        probe.failureOrNull!.message,
      ),
    );
  }
  try {
    // iOS opens the process even when the optional static library is absent.
    if (fromProcess &&
        !library.providesSymbol('eqr_renderer_new') &&
        !library.providesSymbol('eqr_abi_info')) {
      return const Err(
        ReportPictureFailure(
          ReportPictureFailureReason.unavailable,
          'The native report library is not linked into this build',
        ),
      );
    }
    final bindings = EqReportPicBindings(library);
    final unavailable = legacyV2
        ? bindings.sharePngV2Unavailable
        : bindings.sharePngV3Unavailable();
    if (unavailable != null) {
      return Err(
        ReportPictureFailure(
          ReportPictureFailureReason.unsupportedAbi,
          unavailable,
        ),
      );
    }
    return Ok(bindings);
  } on ArgumentError catch (error) {
    return Err(
      ReportPictureFailure(
        ReportPictureFailureReason.unsupportedAbi,
        'The native report library does not export the expected symbols: $error',
      ),
    );
  }
}

EqReportPicBindings _workerBindings(_ShareSchema schema) {
  final probe = _openBindings(schema);
  final bindings = probe.valueOrNull;
  if (bindings != null) return bindings;
  throw probe.failureOrNull!;
}

// Top-level isolate entry points capture only sendable inputs. The handle
// stays process-local. Only ReportPicture.dispose frees it.
//
// [verify] is checked here, off the UI isolate, against the same bytes the
// renderer is then created from.
Future<int> _createRenderer(
  List<Uint8List> fonts,
  _ShareSchema schema, {
  required List<(String, String)>? verify,
}) => Isolate.run(() {
  if (verify != null) verifyReportFonts(fonts, verify);
  return EqReportPic.create(_workerBindings(schema), fonts).address;
}, debugName: 'report-picture-create');

/// Throws unless [fonts] are, in order, the files [expected] names by their
/// SHA-256.
@visibleForTesting
void verifyReportFonts(List<Uint8List> fonts, List<(String, String)> expected) {
  if (fonts.length != expected.length) {
    throw StateError(
      'Expected ${expected.length} report fonts, got ${fonts.length}',
    );
  }
  for (var i = 0; i < fonts.length; i++) {
    final (name, hash) = expected[i];
    if (sha256.convert(fonts[i]).toString() != hash) {
      throw StateError('Unexpected report font bytes: $name');
    }
  }
}

Future<Uint8List> _renderInIsolate(
  int address,
  _ShareSchema schema,
  Uint8List input,
  EqMapMode mode,
  EqTheme theme,
  EqShareFormat format,
) => Isolate.run(() {
  final renderer = EqReportPic.fromAddress(_workerBindings(schema), address);
  return switch (schema) {
    _ShareSchema.v2 => renderer.renderSharePngV2(
      input,
      mode: mode,
      theme: theme,
      format: format,
    ),
    _ShareSchema.v3 => renderer.renderSharePngV3(
      input,
      mode: mode,
      theme: theme,
      format: format,
    ),
  };
}, debugName: 'report-picture-render');

Future<Result<Uint8List>> _renderRequest(
  Future<Uint8List> Function() render,
) async {
  try {
    return Ok(await render());
  } on ReportPictureFailure catch (failure) {
    return Err(failure);
  } on EqShareRenderException catch (error) {
    Log.warning(
      'report picture: ${error.message} (native status ${error.nativeStatus})',
    );
    final reason = switch (error.reason) {
      EqShareRenderError.basemapCoverageOutsideVerifiedRegion =>
        ReportPictureFailureReason.basemapCoverageOutsideVerifiedRegion,
      EqShareRenderError.invalidArgument =>
        ReportPictureFailureReason.invalidInput,
      EqShareRenderError.unsupportedVersion =>
        ReportPictureFailureReason.unsupportedVersion,
      EqShareRenderError.unsupportedFeature =>
        ReportPictureFailureReason.unsupportedFeature,
      EqShareRenderError.limitExceeded =>
        ReportPictureFailureReason.limitExceeded,
      EqShareRenderError.internal ||
      EqShareRenderError.unknown => ReportPictureFailureReason.renderFailed,
    };
    return Err(
      ReportPictureFailure(
        reason,
        error.message,
        nativeStatus: error.nativeStatus,
      ),
    );
  } catch (error) {
    Log.warning('report picture: $error');
    return Err(
      ReportPictureFailure(
        ReportPictureFailureReason.renderFailed,
        'The native report renderer failed: $error',
      ),
    );
  }
}
