/// Reading the screen on top out of go_router's match list.
///
/// The shapes are the ones the app really produces: a shell holding the active
/// tab's route, and a pushed page appended after the shell. Getting this wrong
/// is silent — the year-in-review card would simply have no "most visited
/// screen" — so the walk is pinned here rather than trusted.
library;

import 'dart:async';

import 'package:dpip/app/router/route_visits.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

GoRoute _route(String? name) => GoRoute(
  path: '/${name ?? 'unnamed'}',
  name: name,
  builder: (_, _) => const SizedBox.shrink(),
);

RouteMatch _leaf(String? name) => RouteMatch(
  route: _route(name),
  matchedLocation: '/',
  pageKey: ValueKey(name ?? 'unnamed'),
);

ShellRouteMatch _shell(List<RouteMatchBase> matches) => ShellRouteMatch(
  route: ShellRoute(
    routes: [_route('shellBranch')],
    builder: (_, _, child) => child,
  ),
  matches: matches,
  matchedLocation: '/',
  pageKey: const ValueKey('shell'),
  navigatorKey: GlobalKey<NavigatorState>(),
);

ImperativeRouteMatch _pushed(String name) => ImperativeRouteMatch(
  pageKey: ValueKey('pushed-$name'),
  matches: RouteMatchList(
    matches: [_leaf(name)],
    uri: Uri.parse('/$name'),
    pathParameters: const {},
  ),
  completer: Completer<Object?>(),
);

void main() {
  test('a plain branch is its own route', () {
    expect(deepestRouteName([_leaf('home')]), 'home');
  });

  test('a shell reports the branch inside it, not itself', () {
    expect(
      deepestRouteName([
        _shell([_leaf('map')]),
      ]),
      'map',
    );
  });

  test('a pushed page wins over the tab underneath', () {
    expect(
      deepestRouteName([
        _shell([_leaf('home')]),
        _pushed('yearReview'),
      ]),
      'yearReview',
    );
  });

  test('an unnamed route is skipped, not reported as a visit', () {
    expect(
      deepestRouteName([
        _shell([_leaf(null)]),
      ]),
      isNull,
    );
    expect(deepestRouteName(const []), isNull);
  });
}
