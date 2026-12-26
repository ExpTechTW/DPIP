/// Turning a locally drawn map icon into the bytes `addImage` takes.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

/// Rasterises what [recorder] holds to a [size]-pixel square and encodes it as
/// PNG, ending the recording.
///
/// The picture and image are disposed on the way: the bytes are an independent
/// copy, and both native handles used to leak on every icon bake.
Future<Uint8List> encodeIconPng(ui.PictureRecorder recorder, int size) async {
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
