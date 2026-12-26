import 'dart:io';
import 'dart:ui' as ui;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Decodes [png] at [targetWidth]; throws when it is not a picture of
/// [format]'s size.
Future<ui.Image> decodeEarthquakeSharePng(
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
      final codec = await descriptor.instantiateCodec(targetWidth: targetWidth);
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

/// Runs [present] with [bytes] as a temporary file named [fileName], and
/// removes the file when it returns.
Future<ShareResult?> withEarthquakeSharePngFile(
  Uint8List bytes,
  String fileName,
  Future<ShareResult?> Function(XFile file) present,
) async {
  final cache = await getTemporaryDirectory();
  final directory = await cache.createTemp('dpip-earthquake-share-');
  try {
    final file = File.fromUri(directory.uri.resolve(fileName));
    await file.writeAsBytes(bytes);
    return await present(XFile(file.path, mimeType: 'image/png'));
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
