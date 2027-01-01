/// The year-review pictures, drawn by the native `dpip_review_pic` library.
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/native_library.dart';
import 'package:dpip/features/year_review/data/dpip_review_pic_bindings.dart';
import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:flutter/services.dart';

const _libraryName = 'dpip_review_pic';

/// The renderer's fallback order. The earthquake pictures bundle the same
/// three files.
const _fonts = [
  'mplus-2p-bold.ttf',
  'GenShinGothic-Bold.ttf',
  'NotoSansTC-Black.ttf',
];

class NativeReviewPictures implements ReviewPictures {
  const NativeReviewPictures();

  @override
  Future<Result<ReviewPictureRenderer>> open() async {
    try {
      // Before the fonts: a build without the library should not read 13.8 MB
      // to find that out.
      final bindings = _bindings();
      final fonts = <Uint8List>[];
      for (final name in _fonts) {
        final data = await rootBundle.load('assets/fonts/report/$name');
        fonts.add(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
      final address = await _create(fonts);
      return Ok(_NativeRenderer(address, () => bindings.free(address)));
    } catch (error) {
      Log.warning('review picture: renderer unavailable: $error');
      return Err(UnexpectedFailure('No year-review renderer: $error'));
    }
  }
}

class _NativeRenderer implements ReviewPictureRenderer {
  _NativeRenderer(this._address, this._free);

  final int _address;
  final void Function() _free;
  Future<void> _pending = Future.value();
  Future<void>? _disposal;

  @override
  Future<Result<Uint8List>> render(
    Uint8List input, {
    required ReviewPictureCard card,
    required ReviewPictureFormat format,
    required ReviewPictureTheme theme,
  }) {
    if (_disposal != null) {
      return Future.value(
        const Err(UnexpectedFailure('The year-review renderer is disposed')),
      );
    }
    final result = _pending.then<Result<Uint8List>>((_) async {
      try {
        return Ok(await _render(_address, input, card, format, theme));
      } catch (error) {
        Log.warning('review picture: ${card.name} failed: $error');
        return Err(UnexpectedFailure('Drawing ${card.name} failed: $error'));
      }
    });
    _pending = result.then((_) {});
    return result;
  }

  @override
  Future<void> dispose() => _disposal ??= _pending.then((_) => _free());
}

/// A [DynamicLibrary] cannot cross an isolate boundary, so every isolate opens
/// its own. Throws when the library is missing.
ReviewPicBindings _bindings() {
  final library = NativeLibrary.open(_libraryName).when(
    ok: (library) => library,
    err: (failure) => throw StateError(failure.message),
  );
  // iOS answers with the process even when the library is not linked in.
  if (Platform.isIOS && !library.providesSymbol('drp_renderer_new')) {
    throw StateError('$_libraryName is not linked into this build');
  }
  return ReviewPicBindings(library);
}

// Top level, so the closures sent to the isolate capture only plain values.

Future<int> _create(List<Uint8List> fonts) => Isolate.run(
  () => ReviewPic.create(_bindings(), fonts).address,
  debugName: 'review-picture-create',
);

Future<Uint8List> _render(
  int address,
  Uint8List input,
  ReviewPictureCard card,
  ReviewPictureFormat format,
  ReviewPictureTheme theme,
) => Isolate.run(
  () => ReviewPic.fromAddress(
    _bindings(),
    address,
  ).renderPng(input, card: card, format: format, theme: theme),
  debugName: 'review-picture-render',
);
