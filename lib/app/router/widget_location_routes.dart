import 'package:dpip/app/router/route_params.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';

/// Retains the latest supported widget tap through onboarding. Stripping the
/// location parameter before building Home lets go_router deliver it again.
final class WidgetLocationRoutes {
  final requests = WidgetLocationRequests();
  Uri? _pendingSatellite;

  String? redirect({required bool onboardingComplete, required Uri uri}) {
    final atHome = uri.path == AppRoutes.homePath;
    final atOnboarding = uri.path == AppRoutes.onboardingPath;
    if (atHome &&
        uri.queryParametersAll.containsKey(WidgetLocationLink.queryKey)) {
      final location = WidgetLocationLink.parse(uri);
      if (location != null) _pendingSatellite = null;
      requests.request(location);
      return onboardingComplete ? AppRoutes.homePath : AppRoutes.onboardingPath;
    }
    if (!onboardingComplete) {
      if (uri.path == AppRoutes.mapPath && _opensSatellite(uri)) {
        // Keep the route, not a camera request, until the map can be opened.
        // A later weather-widget tap can replace it while onboarding is up.
        _pendingSatellite = uri;
        requests.takePending();
      }
      return atOnboarding ? null : AppRoutes.onboardingPath;
    }
    final satellite = _pendingSatellite;
    _pendingSatellite = null;
    if (satellite != null && (atHome || atOnboarding)) {
      return satellite.toString();
    }
    if (atOnboarding) return AppRoutes.homePath;
    return null;
  }

  bool _opensSatellite(Uri uri) {
    try {
      return isSatelliteMapLayer(uri.queryParametersAll['layer']);
    } on FormatException {
      return false;
    }
  }

  WidgetLocationLink? takePending() => requests.takePending();
}
