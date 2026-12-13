/// Which screen go_router currently has on screen, as a route name.
library;

import 'package:go_router/go_router.dart';

/// The name of the innermost named [GoRoute] in a matched location.
///
/// go_router's match list is outermost-first. A `StatefulShellRoute` is one
/// [ShellRouteMatch] holding the active branch's own matches, and a `push`ed
/// page arrives as an [ImperativeRouteMatch] (a [RouteMatch]) after it — so
/// walking from the deep end finds the page the user is actually looking at:
/// the tab's route while a tab is showing, the pushed page when one is on top.
///
/// A shell is skipped rather than reported: its name would be the container,
/// and every tab would then count as the same screen. A match without a name
/// (an error page, a dialog's own route) is skipped the same way, and a
/// location with no named route at all is null — not a screen to count.
String? deepestRouteName(List<RouteMatchBase> matches) {
  for (final match in matches.reversed) {
    if (match is ShellRouteMatch) {
      final nested = deepestRouteName(match.matches);
      if (nested != null) return nested;
      continue;
    }
    if (match is RouteMatch) {
      final name = match.route.name;
      if (name != null) return name;
    }
  }
  return null;
}
