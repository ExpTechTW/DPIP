import 'dart:io';

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/device_info.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// The first Android API level on which Hybrid Composition hands the map's
/// frames to the system compositor instead of copying them through the CPU.
///
/// Below 29 the engine reads every map frame back into memory before Flutter
/// can draw over it, which costs more than the virtual display it would
/// replace.
const int kHybridCompositionMinSdk = 29;

/// How the native map joins Flutter's scene on this device.
///
/// Three Android strategies exist, and the engine — not this choice — decides
/// the first:
///
/// - **HCPP** (API 34 + Vulkan, `EnableHcpp` in the manifest): the engine uses
///   it whenever the device supports it and ignores what is asked here.
/// - **Hybrid Composition** (API [kHybridCompositionMinSdk]+): the map's
///   `SurfaceView` sits in the activity's view hierarchy and the system
///   compositor draws it, with Flutter's UI on an overlay above. A map frame
///   costs one GPU draw.
/// - **Virtual display** (the plugin default): the map renders offscreen and
///   Flutter samples it as a texture, so every map frame is drawn twice and
///   every frame of a moving camera repaints Flutter's whole scene.
///
/// Measured on a Pixel 9 forced onto the GLES path these phones run, Hybrid
/// Composition against virtual display: 14–20 % less power while the camera
/// moves, the first idle frame 1.6 s → 1.0 s, and an orbit under a busy
/// Flutter UI 42 → 58 fps. So every Android phone that reaches this choice
/// (no HCPP) and has API 29 asks for Hybrid Composition.
///
/// [isAndroid] is injectable so the host platform (`dart:io`) doesn't leak
/// into tests; production callers omit it. An unknown API level keeps the
/// default — never switch strategy on a reading we didn't get.
AndroidComposition mapCompositionFor({int? sdkInt, bool? isAndroid}) {
  if ((isAndroid ?? Platform.isAndroid) == false || sdkInt == null) {
    return AndroidComposition.flutter;
  }
  return sdkInt >= kHybridCompositionMinSdk
      ? AndroidComposition.hybridComposition
      : AndroidComposition.flutter;
}

/// Sets the strategy every map in this process is created with.
///
/// Must finish before the first map is built: the plugin reads the choice when
/// it creates the platform view, so a map built earlier keeps the default for
/// its whole life. A probe that fails keeps the default, for the reason
/// [mapCompositionFor] gives.
Future<void> configureMapComposition() async {
  if (!Platform.isAndroid) return;
  try {
    final sdkInt = (await DeviceInfoService.load()).sdkInt;
    final composition = mapCompositionFor(sdkInt: sdkInt);
    MapLibreMap.androidComposition = composition;
    Log.info('map composition=${composition.name} sdk=$sdkInt');
  } catch (error) {
    Log.warning('Map composition probe failed, keeping the default: $error');
  }
}
