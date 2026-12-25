import 'dart:async';

import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/map/presentation/layers/radar_scan_range.dart';
import 'package:dpip/shared/map/map_camera_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

/// No coordinates, user-controlled camera parameters or extra query fields.
WidgetLocationLink? localRadarLink(Uri uri) {
  if (uri.scheme != 'dpip' ||
      !uri.hasAuthority ||
      uri.authority.isNotEmpty ||
      uri.path != AppRoutes.mapPath ||
      uri.hasFragment) {
    return null;
  }
  final link = WidgetLocationLink.parse(uri);
  if (link == null) return null;
  final encoded = Uri.encodeComponent(link.identifier);
  return uri.query == 'layer=radar&widgetLocation=$encoded' ? link : null;
}

/// Only a target is handed off. Resolve on the map's first usable style
/// or on a warm tap, after the layer switch.
final class LocalRadarNavigation {
  static String redirect(BuildContext context, WidgetLocationLink target) {
    final handoff = context.read<MapCameraHandoff>();
    final visibility = context.read<MapLayerVisibilityController>();
    if (visibility.isHidden('radar')) return AppRoutes.mapPath;
    final regions = context.read<RegionStore>();
    final towns = context.read<TownDirectory>();
    final service = context.read<LocationService>();
    final id = target.identifier;
    final code = id == 'current-location'
        ? null
        : id.substring('region:'.length);
    if (code != null &&
        (!regions.savedCodes.contains(code) || towns.byCode(code) == null)) {
      return AppRoutes.mapPath;
    }
    scheduleMicrotask(() {
      handoff.requestDeferred(() async {
        if (visibility.isHidden('radar')) return null;
        final GpsFix? center;
        if (code == null) {
          center = await resolveCurrent(service, towns);
        } else {
          final town = towns.byCode(code);
          if (town == null || !regions.savedCodes.contains(code)) return null;
          center = (lat: town.lat, lng: town.lng);
        }
        if (center == null || visibility.isHidden('radar')) return null;
        return CameraPosition(target: LatLng(center.lat, center.lng), zoom: 8);
      }, layerId: 'radar');
    });
    return AppRoutes.mapPath;
  }

  /// The native side checks the installed intent, permission and request
  /// generation both before and after a bounded one-shot location request.
  static Future<GpsFix?> resolveCurrent(
    LocationService service,
    TownDirectory towns,
  ) async {
    if (service.isManual) return null;
    const channel = MethodChannel('com.exptech.dpip/satellite_widget_launch');
    try {
      final reply = await channel
          .invokeMapMethod<String, Object?>('currentRadarCenter')
          .timeout(const Duration(seconds: 6));
      if (reply == null || service.isManual) return null;
      final GpsFix center;
      switch (reply) {
        case {'town': final String code} when reply.length == 1:
          final town = towns.byCode(code);
          if (town == null) return null;
          center = (lat: town.lat, lng: town.lng);
        case {'lat': final double lat, 'lng': final double lng}
            when reply.length == 2:
          center = (lat: lat, lng: lng);
        default:
          return null;
      }
      return RadarScanRange.covered(center.lng, center.lat) ? center : null;
    } on Exception {
      return null;
    }
  }
}
