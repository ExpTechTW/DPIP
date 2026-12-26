/// How `EtagCacheStore` packs a body before it is stored and unpacks it when it
/// is read, and when that work leaves the calling isolate.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dpip/core/network/cache/etag_cache_entry.dart';
import 'package:dpip/core/network/cache/etag_cache_schema.dart';

/// A [BinaryWrite] after compression, ready to insert.
typedef EncodedWrite = ({
  String url,
  String etag,
  String? contentType,
  int kind,
  Uint8List body,
  int size,
});

/// Compression of cached bodies. Everything here is static, so what runs in a
/// worker isolate carries nothing but the bytes it works on.
abstract final class EtagBodyCodec {
  /// Content types that are already entropy-packed — never outer-gzip.
  /// (Vector tiles / protobuf are NOT here — raw PBF/MVT typically shrink ~40%.)
  static const _precompressedTypes = <String>{
    'application/gzip',
    'application/x-gzip',
    'application/zip',
    'application/x-zip-compressed',
    'application/wasm', // already LEB + often brotli on wire; leave raw
    'font/woff',
    'font/woff2',
  };

  /// Compressed bytes above which a batch inflate is worth an isolate hop.
  static const _isolateThreshold = 64 * 1024;

  static Uint8List gzipJson(String body) =>
      Uint8List.fromList(GZipCodec(level: 1).encode(utf8.encode(body)));

  /// JSON bodies are stored gzip-1; inflate off the UI isolate when large.
  static Future<String> decodeJsonBody(Uint8List blob) async {
    if (blob.length >= 2 && blob[0] == 0x1f && blob[1] == 0x8b) {
      if (blob.length > 16 * 1024) {
        return Isolate.run(() => utf8.decode(gzip.decode(blob)));
      }
      return utf8.decode(gzip.decode(blob));
    }
    // Uncompressed fallback.
    return utf8.decode(blob);
  }

  /// Compresses a whole batch, moving the work off the UI isolate **once** when
  /// it is big enough to be worth the hop.
  ///
  /// Kind tells `readBytes` whether to inflate: gzip-1 when the type is
  /// compressible and the result actually shrinks, otherwise raw.
  static Future<List<EncodedWrite>> encodeBinaryAll(
    List<BinaryWrite> writes,
  ) async {
    final compressible = <BinaryWrite>[];
    final out = <EncodedWrite>[];
    var compressibleBytes = 0;
    for (final write in writes) {
      if (shouldGzipBinary(write.bytes, write.contentType)) {
        compressible.add(write);
        compressibleBytes += write.bytes.length;
      } else {
        out.add(_raw(write));
      }
    }
    if (compressible.isEmpty) return out;

    final payload = [for (final write in compressible) write.bytes];
    final packed = compressibleBytes > _isolateThreshold
        ? await Isolate.run(() => _gzipAllSync(payload))
        : _gzipAllSync(payload);
    for (var i = 0; i < compressible.length; i++) {
      final write = compressible[i];
      final body = packed[i];
      out.add(
        body.length >= write.bytes.length
            ? _raw(write)
            : (
                url: write.url,
                etag: write.etag,
                contentType: write.contentType,
                kind: EtagCacheSchema.kindBinaryGzip,
                body: body,
                size: write.size > 0 ? write.size : write.bytes.length,
              ),
      );
    }
    return out;
  }

  static EncodedWrite _raw(BinaryWrite write) => (
    url: write.url,
    etag: write.etag,
    contentType: write.contentType,
    kind: EtagCacheSchema.kindBinary,
    body: write.bytes,
    size: write.size > 0 ? write.size : write.bytes.length,
  );

  static List<Uint8List> _gzipAllSync(List<Uint8List> payload) {
    final codec = GZipCodec(level: 1);
    return [
      for (final bytes in payload) Uint8List.fromList(codec.encode(bytes)),
    ];
  }

  /// Inflates a whole batch in at most one isolate hop (keyed by URL).
  static Future<Map<String, Uint8List>> gunzipAll(
    Map<String, Uint8List> blobs,
    int totalBytes,
  ) async {
    if (blobs.isEmpty) return const {};
    if (totalBytes > _isolateThreshold) {
      return Isolate.run(() => _gunzipAllSync(blobs));
    }
    return _gunzipAllSync(blobs);
  }

  static Map<String, Uint8List> _gunzipAllSync(Map<String, Uint8List> blobs) =>
      {
        for (final entry in blobs.entries)
          entry.key: _inflated(gzip.decode(entry.value)),
      };

  static Future<Uint8List> gunzip(Uint8List blob) async {
    if (blob.length > _isolateThreshold) {
      return Isolate.run(() => _inflated(gzip.decode(blob)));
    }
    return _inflated(gzip.decode(blob));
  }

  /// [gzip.decode] already returns the inflated bytes. Copying them again
  /// doubled the allocation of every cached tile. A view into a larger buffer
  /// is still copied, so what callers read — length and contents — matches
  /// [Uint8List.fromList].
  static Uint8List _inflated(List<int> decoded) {
    if (decoded is Uint8List &&
        decoded.offsetInBytes == 0 &&
        decoded.lengthInBytes == decoded.buffer.lengthInBytes) {
      return decoded;
    }
    return Uint8List.fromList(decoded);
  }

  /// Whether to *try* an outer gzip for this binary payload.
  ///
  /// Default is **yes** (basemap PBF is `application/octet-stream` and shrinks
  /// ~40%; MVT ~30%). Skip only when the type/magic is already packed (WebP /
  /// JPEG / PNG / zip / gzip / woff / video / audio). [encodeBinaryAll] still
  /// keeps the raw body if gzip does not shrink.
  static bool shouldGzipBinary(Uint8List bytes, String? contentType) {
    if (_looksPrecompressed(bytes)) return false;
    final ct = (contentType ?? '').split(';').first.trim().toLowerCase();
    if (ct.isEmpty) return true;
    if (_precompressedTypes.contains(ct)) return false;
    if (ct.startsWith('image/') && ct != 'image/svg+xml') return false;
    if (ct.startsWith('video/') || ct.startsWith('audio/')) return false;
    if (ct.startsWith('font/')) return false;
    return true;
  }

  static bool _looksPrecompressed(Uint8List b) {
    if (b.length < 3) return false;
    // gzip / zip / zstd — don't wrap again.
    if (b[0] == 0x1f && b[1] == 0x8b) return true;
    if (b[0] == 0x50 && b[1] == 0x4b) return true; // PK zip
    if (b.length >= 4 &&
        b[0] == 0x28 &&
        b[1] == 0xb5 &&
        b[2] == 0x2f &&
        b[3] == 0xfd) {
      return true; // zstd
    }
    // JPEG / PNG / GIF / WebP
    if (b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff) return true;
    if (b.length >= 4 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4e &&
        b[3] == 0x47) {
      return true;
    }
    if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return true; // GIF
    if (b.length >= 12 &&
        b[0] == 0x52 &&
        b[1] == 0x49 &&
        b[2] == 0x46 &&
        b[3] == 0x46 &&
        b[8] == 0x57 &&
        b[9] == 0x45 &&
        b[10] == 0x42 &&
        b[11] == 0x50) {
      return true; // RIFF....WEBP
    }
    return false;
  }
}
