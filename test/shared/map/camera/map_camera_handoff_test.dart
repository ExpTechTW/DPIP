/// A camera hand-off is one-shot: requesting the home view does nothing until
/// the backdrop has framed a box, and [MapCameraHandoff.takePending] clears
/// the request so a later pan is left alone.
library;

import 'package:dpip/shared/map/camera/map_camera_handoff.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

void main() {
  test('home view is a no-op until the backdrop has bounds', () {
    final handoff = MapCameraHandoff();
    var notices = 0;
    handoff.addListener(() => notices++);
    expect(handoff.hasPending, isFalse);
    handoff.requestHomeView(layerId: 'radar');
    expect(handoff.hasPending, isFalse);
    expect(handoff.takePending(), isNull);
    expect(notices, 0);

    final bounds = LatLngBounds(
      southwest: const LatLng(21, 119),
      northeast: const LatLng(26, 123),
    );
    handoff.homeBounds = bounds;
    handoff.requestHomeView(layerId: 'radar');
    expect(handoff.hasPending, isTrue);
    expect(notices, 1);
    final pending = handoff.takePending();
    expect(pending!.bounds, bounds);
    expect(pending.layerId, 'radar');
    expect(handoff.hasPending, isFalse);
    expect(handoff.takePending(), isNull);
  });

  test('an explicit request can omit the layer', () {
    final handoff = MapCameraHandoff();
    final bounds = LatLngBounds(
      southwest: const LatLng(22, 120),
      northeast: const LatLng(25, 122),
    );
    handoff.request(bounds);
    expect(handoff.takePending()!.layerId, isNull);
  });

  test('a layer-only request switches the overlay without a framing', () {
    final handoff = MapCameraHandoff();
    var notices = 0;
    handoff.addListener(() => notices++);

    handoff.requestLayer('satellite');
    expect(notices, 1);
    // Not a framing: a map coming back from a native recreate must still be
    // free to restore its own camera.
    expect(handoff.hasPending, isFalse);
    final pending = handoff.takePending();
    expect(pending, isNotNull);
    expect(pending!.bounds, isNull);
    expect(pending.layerId, 'satellite');
    expect(handoff.takePending(), isNull);
  });

  test('a layer-only request replaces a framing still waiting', () {
    final handoff = MapCameraHandoff()
      ..request(
        LatLngBounds(
          southwest: const LatLng(22, 120),
          northeast: const LatLng(25, 122),
        ),
        layerId: 'radar',
      )
      ..requestLayer('satellite');
    final pending = handoff.takePending()!;
    expect(pending.bounds, isNull);
    expect(pending.layerId, 'satellite');
  });

  test('a camera request moves to that camera instead of fitting bounds', () {
    final handoff = MapCameraHandoff();
    const camera = CameraPosition(target: LatLng(23.6, 120.85), zoom: 6.4);
    handoff.requestCamera(camera, layerId: 'radar');
    // A camera is a framing: the map must not restore its own over it.
    expect(handoff.hasPending, isTrue);
    final pending = handoff.takePending()!;
    expect(pending.camera, camera);
    expect(pending.bounds, isNull);
    expect(pending.layerId, 'radar');

    // The camera belongs to that one request, not to the hand-off.
    handoff.request(
      LatLngBounds(
        southwest: const LatLng(22, 120),
        northeast: const LatLng(25, 122),
      ),
    );
    expect(handoff.takePending()!.camera, isNull);
    handoff.requestLayer('radar');
    expect(handoff.takePending()!.camera, isNull);
  });
}
