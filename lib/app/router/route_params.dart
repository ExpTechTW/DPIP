/// Route parameters read the way a link from outside the app has to be read:
/// as untrusted text that may be missing, empty or not a number.
///
/// A route builder is not a place to throw. Every route here can be reached by
/// a deep link, a notification payload or a URL typed by hand, and a builder
/// that `int.parse`s a query parameter turns a malformed one into a red error
/// screen (or, in release, a grey one) with no way back but the system back
/// gesture. So each parameterised route validates in a route-level `redirect`
/// — which sends a link that cannot be honoured to the nearest page that can
/// — and its builder reads the same parameter through the same non-throwing
/// parser, so it stays total even when called directly.
library;

import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/events/presentation/event_map_focus.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// [raw] as a positive integer, or null when it is missing, blank, not an
/// integer, or zero / negative. Surrounding whitespace is ignored.
int? positiveIntParam(String? raw) {
  final value = int.tryParse(raw?.trim() ?? '');
  return value != null && value > 0 ? value : null;
}

/// [raw] when it holds something other than whitespace, else null.
String? nonBlankParam(String? raw) =>
    raw == null || raw.trim().isEmpty ? null : raw;

/// The replay start instant (`?t=`, Unix ms) of an
/// [AppRoutes.earthquakeReplay] location, or null when it cannot be replayed.
int? replayTimestampOf(GoRouterState state) =>
    positiveIntParam(state.uri.queryParameters['t']);

/// The tracker thread id (`:id`) of an [AppRoutes.bugThread] location.
int? bugThreadIdOf(GoRouterState state) =>
    positiveIntParam(state.pathParameters['id']);

/// The first year there is anything to review: DPIP started keeping the
/// movement history in 2026.
const int firstReviewYear = 2026;

/// The year (`?year=`) of an [AppRoutes.yearReview] location, or null when the
/// link names none, or one before [firstReviewYear] or still to come. The page
/// then reviews the current year.
int? yearReviewYearOf(GoRouterState state) {
  final year = positiveIntParam(state.uri.queryParameters['year']);
  return year != null && year >= firstReviewYear && year <= AppTime.utc8.year
      ? year
      : null;
}

/// The card id (`:id`) of an [AppRoutes.eventDetail] location.
int? eventDetailIdOf(GoRouterState state) =>
    positiveIntParam(state.pathParameters['id']);

/// The township code (`?region=`) of an [AppRoutes.eventDetail] location, or
/// null for the nationwide text.
String? eventDetailRegionOf(GoRouterState state) =>
    nonBlankParam(state.uri.queryParameters['region'])?.trim();

/// An event link whose id is not a card number opens the Events tab, rather
/// than asking the server for card 0.
String? eventDetailRedirect(BuildContext context, GoRouterState state) =>
    eventDetailIdOf(state) == null
    ? state.namedLocation(AppRoutes.events)
    : null;

/// The event map is only reachable with the request that carries its area;
/// a link without one (a restored route, a typed URL) opens the card's detail,
/// or the Events tab when the id is not a card number either.
String? eventMapRedirect(BuildContext context, GoRouterState state) {
  if (state.extra is EventMapRequest) return null;
  final id = eventDetailIdOf(state);
  return id == null
      ? state.namedLocation(AppRoutes.events)
      : state.namedLocation(
          AppRoutes.eventDetail,
          pathParameters: {'id': '$id'},
          queryParameters: {'region': ?eventDetailRegionOf(state)},
        );
}

/// A year there cannot be a review of opens the More tab, where the review's
/// own banner is. A link that names no year is fine: it means this one.
String? yearReviewRedirect(BuildContext context, GoRouterState state) =>
    nonBlankParam(state.uri.queryParameters['year']) != null &&
        yearReviewYearOf(state) == null
    ? state.namedLocation(AppRoutes.more)
    : null;

/// A replay without a usable start instant opens the report it hangs off
/// instead — the page that has the 重播 chip, so the user is one tap from a
/// working replay rather than on a crash screen.
String? replayRedirect(BuildContext context, GoRouterState state) {
  if (replayTimestampOf(state) != null) return null;
  final id = nonBlankParam(state.pathParameters['id']);
  return id == null
      ? state.namedLocation(AppRoutes.earthquake)
      : state.namedLocation(
          AppRoutes.earthquakeReport,
          pathParameters: {'id': id},
        );
}

/// A report link without an id opens the catalogue.
String? reportRedirect(BuildContext context, GoRouterState state) =>
    nonBlankParam(state.pathParameters['id']) == null
    ? state.namedLocation(AppRoutes.earthquake)
    : null;

/// A thread link whose id is not a thread number opens the tracker's list,
/// rather than asking the server for thread 0.
String? bugThreadRedirect(BuildContext context, GoRouterState state) =>
    bugThreadIdOf(state) == null
    ? state.namedLocation(AppRoutes.bugTracker)
    : null;

/// A city link without a city opens the city list, keeping the picker's own
/// query parameters (`replace`, `returnToMore`) so the flow it was part of
/// still completes.
String? regionCityRedirect(BuildContext context, GoRouterState state) =>
    nonBlankParam(state.pathParameters['city']) == null
    ? state.namedLocation(
        AppRoutes.regionSelect,
        queryParameters: state.uri.queryParameters,
      )
    : null;
