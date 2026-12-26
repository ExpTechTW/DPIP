/// How many bytes a response cost to download, for the traffic accounting.
library;

import 'dart:convert';

import 'package:dio/dio.dart';

/// Best-effort transferred-byte estimate: the server's `Content-Length` when
/// present (the compressed wire size), else the decoded body length (an upper
/// bound — the platform strips Content-Length when it transparently gunzips).
///
/// [encoded] hands over an already-serialised JSON body so the fallback
/// counts it (UTF-8, bit-identical metering) without encoding again.
int downloadedBytes(Response<dynamic> response, {String? encoded}) {
  final length = int.tryParse(
    response.headers.value(Headers.contentLengthHeader) ?? '',
  );
  if (length != null && length > 0) return length;
  if (encoded != null) return utf8Length(encoded);
  final data = response.data;
  if (data == null) return 0;
  if (data is List<int>) return data.length;
  return utf8Length(data is String ? data : jsonEncode(data));
}

/// `utf8.encode(s).length` without materialising the encoding.
///
/// The metering fallback runs on almost every JSON miss (the platform strips
/// `Content-Length` when it gunzips), and `utf8.encode` allocated and filled
/// a full byte copy of the body — 130 KB for a station catalogue — on the UI
/// isolate only to read its `.length`. Counting is the same number:
/// 1 byte below U+0080, 2 below U+0800, 4 for a surrogate *pair*, and 3 for
/// everything else — including a lone surrogate, which `Utf8Encoder`
/// replaces with U+FFFD (three bytes). Pinned by a test against the encoder.
int utf8Length(String s) {
  var bytes = 0;
  final length = s.length;
  for (var i = 0; i < length; i++) {
    final unit = s.codeUnitAt(i);
    if (unit < 0x80) {
      bytes += 1;
    } else if (unit < 0x800) {
      bytes += 2;
    } else if ((unit & 0xFC00) == 0xD800 &&
        i + 1 < length &&
        (s.codeUnitAt(i + 1) & 0xFC00) == 0xDC00) {
      bytes += 4;
      i++;
    } else {
      bytes += 3;
    }
  }
  return bytes;
}
