import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';

/// Retains the latest Widget tap through onboarding and the one-time update
/// highlights interstitial. Stripping the parameter before building Home lets
/// go_router deliver a subsequent identical URL.
final class WidgetLocationRoutes {
  final requests = WidgetLocationRequests();

  String? redirect({
    required bool onboardingComplete,
    bool releaseHighlightsSeen = true,
    required Uri uri,
  }) {
    final atHome = uri.path == AppRoutes.homePath;
    final atOnboarding = uri.path == AppRoutes.onboardingPath;
    final atHighlightsIntro = uri.path == AppRoutes.releaseHighlightsIntroPath;
    if (atHome &&
        uri.queryParametersAll.containsKey(WidgetLocationLink.queryKey)) {
      requests.request(WidgetLocationLink.parse(uri));
      if (!onboardingComplete) return AppRoutes.onboardingPath;
      if (!releaseHighlightsSeen) return AppRoutes.releaseHighlightsIntroPath;
      return AppRoutes.homePath;
    }
    if (!onboardingComplete && !atOnboarding) return AppRoutes.onboardingPath;
    if (onboardingComplete && atOnboarding) {
      return releaseHighlightsSeen
          ? AppRoutes.homePath
          : AppRoutes.releaseHighlightsIntroPath;
    }
    // Insert the one-time release highlights before entering Home, while
    // never blocking a direct emergency/notification destination (e.g. /map).
    if (onboardingComplete && !releaseHighlightsSeen && atHome) {
      return AppRoutes.releaseHighlightsIntroPath;
    }
    if (onboardingComplete && releaseHighlightsSeen && atHighlightsIntro) {
      return AppRoutes.homePath;
    }
    return null;
  }

  WidgetLocationLink? takePending() => requests.takePending();
}
