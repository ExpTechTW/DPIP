/// Dart binding for the dpip_review_pic C ABI (`include/dpip_review_pic.h`).
///
/// Taken from that package's `dart/lib/dpip_review_pic.dart`. The option enums
/// live in the domain layer, and `NativeLibrary` opens the library.
library;

import 'dart:ffi';
import 'dart:typed_data';

import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:ffi/ffi.dart';

final class _Renderer extends Opaque {}

final class _Options extends Struct {
  @Uint32()
  external int size;

  @Uint32()
  external int format;

  @Uint32()
  external int theme;

  @Uint32()
  external int card;
}

typedef _NewC = Pointer<_Renderer> Function(
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Size,
);
typedef _NewDart = Pointer<_Renderer> Function(
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  int,
);
typedef _RenderC = Int32 Function(
  Pointer<_Renderer>,
  Pointer<Uint8>,
  Size,
  Pointer<_Options>,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
);
typedef _RenderDart = int Function(
  Pointer<_Renderer>,
  Pointer<Uint8>,
  int,
  Pointer<_Options>,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
);

enum ReviewPicError {
  invalidArgument,
  unsupportedVersion,
  unsupportedLocale,
  limitExceeded,
  internal,

  /// Valid input, but nothing for this card: leave the card out.
  noData,
  unknown,
}

class ReviewPicException implements Exception {
  ReviewPicException(this.reason, this.message);

  final ReviewPicError reason;
  final String message;

  @override
  String toString() => 'ReviewPicException(${reason.name}): $message';
}

/// The library's functions. A [DynamicLibrary] cannot be sent to another
/// isolate, so open it again inside each one.
class ReviewPicBindings {
  ReviewPicBindings(DynamicLibrary lib)
    : _new = lib.lookupFunction<_NewC, _NewDart>('drp_renderer_new'),
      _free = lib
          .lookupFunction<
            Void Function(Pointer<_Renderer>),
            void Function(Pointer<_Renderer>)
          >('drp_renderer_free'),
      _render = lib.lookupFunction<_RenderC, _RenderDart>('drp_render_png'),
      _bytesFree = lib
          .lookupFunction<
            Void Function(Pointer<Uint8>, Size),
            void Function(Pointer<Uint8>, int)
          >('drp_bytes_free'),
      _lastError = lib
          .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
            'drp_last_error',
          ) {
    final abi = lib.lookupFunction<Uint32 Function(), int Function()>(
      'drp_abi_version',
    )();
    if (abi >> 16 != 1) {
      throw ReviewPicException(
        ReviewPicError.unsupportedVersion,
        'Unsupported native ABI major ${abi >> 16}',
      );
    }
  }

  final _NewDart _new;
  final void Function(Pointer<_Renderer>) _free;
  final _RenderDart _render;
  final void Function(Pointer<Uint8>, int) _bytesFree;
  final Pointer<Utf8> Function() _lastError;

  /// Frees the renderer at [address], which no isolate may use afterwards.
  void free(int address) => _free(Pointer.fromAddress(address));

  ReviewPicException _error(int status) {
    final message = _lastError();
    return ReviewPicException(switch (status) {
      -1 => ReviewPicError.invalidArgument,
      -2 => ReviewPicError.unsupportedVersion,
      -3 => ReviewPicError.unsupportedLocale,
      -4 => ReviewPicError.limitExceeded,
      -5 => ReviewPicError.internal,
      -6 => ReviewPicError.noData,
      _ => ReviewPicError.unknown,
    }, message == nullptr ? 'status $status' : message.toDartString());
  }
}

/// A native renderer: create once, render many times, [dispose] when done.
///
/// Rendering blocks the calling isolate. To render in the background, pass
/// [address] to another isolate and use [ReviewPic.fromAddress] there. Only the
/// owner may [dispose], after every borrower has finished.
class ReviewPic {
  ReviewPic._(this._b, this._handle, this._owner);

  /// [fonts]: TTF bytes in fallback order — mplus-2p-bold, GenShinGothic-Bold,
  /// NotoSansTC-Black. The bytes are copied.
  factory ReviewPic.create(ReviewPicBindings b, List<Uint8List> fonts) =>
      using((arena) {
        final pointers = arena<Pointer<Uint8>>(fonts.length);
        final lengths = arena<Size>(fonts.length);
        for (var i = 0; i < fonts.length; i++) {
          pointers[i] = _copy(arena, fonts[i]);
          lengths[i] = fonts[i].length;
        }
        final handle = b._new(pointers, lengths, fonts.length);
        if (handle == nullptr) throw b._error(-1);
        return ReviewPic._(b, handle, true);
      });

  /// A non-owning view of a renderer created elsewhere.
  factory ReviewPic.fromAddress(ReviewPicBindings b, int address) =>
      ReviewPic._(b, Pointer.fromAddress(address), false);

  final ReviewPicBindings _b;
  Pointer<_Renderer> _handle;
  final bool _owner;

  int get address => _handle.address;

  /// Renders Review Render Input v1 [json] (UTF-8) to a Dart-owned PNG.
  Uint8List renderPng(
    Uint8List json, {
    ReviewPictureCard card = ReviewPictureCard.summary,
    ReviewPictureFormat format = ReviewPictureFormat.story9By16,
    ReviewPictureTheme theme = ReviewPictureTheme.dark,
  }) {
    if (_handle == nullptr) {
      throw ReviewPicException(
        ReviewPicError.invalidArgument,
        'renderer disposed',
      );
    }
    return using((arena) {
      final options = arena<_Options>()
        ..ref.size = sizeOf<_Options>()
        ..ref.format = format.nativeId
        ..ref.theme = theme.index
        ..ref.card = card.index;
      final out = arena<Pointer<Uint8>>();
      final length = arena<Size>();
      final input = _copy(arena, json);
      final status = _b._render(
        _handle,
        input,
        json.length,
        options,
        out,
        length,
      );
      if (status != 0) throw _b._error(status);
      try {
        return Uint8List.fromList(out.value.asTypedList(length.value));
      } finally {
        _b._bytesFree(out.value, length.value);
      }
    });
  }

  void dispose() {
    if (_owner && _handle != nullptr) _b._free(_handle);
    _handle = nullptr;
  }
}

Pointer<Uint8> _copy(Arena arena, Uint8List bytes) {
  final pointer = arena<Uint8>(bytes.isEmpty ? 1 : bytes.length);
  pointer.asTypedList(bytes.length).setAll(0, bytes);
  return pointer;
}
