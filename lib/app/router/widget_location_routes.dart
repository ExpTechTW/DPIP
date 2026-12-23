import 'package:dpip/app/router/local_radar_link.dart';
import 'package:dpip/app/router/route_params.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';

/// Retains the latest supported widget tap through onboarding and the one-time
/// release highlights. Stripping the location parameter before building Home
/// lets go_router deliver a subsequent identical URL.
final class WidgetLocationRoutes {
  final requests = WidgetLocationRequests();
  Uri? _pendingImagery;

  String? redirect({
    required bool onboardingComplete,
    bool releaseHighlightsSeen = true,
    required Uri uri,
  }) {
    final atHome = uri.path == AppRoutes.homePath;
    final atOnboarding = uri.path == AppRoutes.onboardingPath;
    final atHighlightsIntro = uri.path == AppRoutes.releaseHighlightsIntroPath;
    // Onboarding's permissions step opens the location-mode page (and its
    // township picker) for a phone that cannot be located, so that subtree is
    // reachable before onboarding completes.
    final atLocationMode =
        uri.path == AppRoutes.locationModePath ||
        uri.path.startsWith('${AppRoutes.locationModePath}/');
    final interstitial = !onboardingComplete
        ? AppRoutes.onboardingPath
        : !releaseHighlightsSeen
        ? AppRoutes.releaseHighlightsIntroPath
        : null;
    if (atHome &&
        uri.queryParametersAll.containsKey(WidgetLocationLink.queryKey)) {
      final location = WidgetLocationLink.parse(uri);
      if (location != null) _pendingImagery = null;
      requests.request(location);
      return interstitial ?? AppRoutes.homePath;
    }
    if (interstitial != null &&
        uri.path == AppRoutes.mapPath &&
        _opensImagery(uri)) {
      // Defer the route until the map can open. A location widget tap can
      // replace it while either interstitial is visible.
      _pendingImagery = uri;
      requests.takePending();
      return interstitial;
    }
    if (!onboardingComplete) {
      return atOnboarding || atLocationMode ? null : AppRoutes.onboardingPath;
    }
    if (!releaseHighlightsSeen) {
      // A plain map destination from an emergency notification bypasses the
      // highlights and leaves any widget route pending.
      return atHome || atOnboarding
          ? AppRoutes.releaseHighlightsIntroPath
          : null;
    }
    final imagery = _pendingImagery;
    _pendingImagery = null;
    if (imagery != null && (atHome || atOnboarding || atHighlightsIntro)) {
      return imagery.toString();
    }
    return atOnboarding || atHighlightsIntro ? AppRoutes.homePath : null;
  }

  bool _opensImagery(Uri uri) {
    try {
      if (uri.queryParametersAll.containsKey(WidgetLocationLink.queryKey)) {
        return localRadarLink(uri) != null;
      }
      return widgetMapLayer(uri.queryParametersAll['layer']) != null;
    } on FormatException {
      return false;
    }
  }

  WidgetLocationLink? takePending() => requests.takePending();
}
