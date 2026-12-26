/// Publishing Home's observations to the home-screen Widget: what a publisher
/// is handed, and the ledger of what is still to be published.
library;

import 'dart:async';

import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';

/// A township, and whether it is named as the current location: the source a
/// Widget publication is addressed to.
typedef HomeObservationKey = (Town, bool);

/// Hands a new observation of one region to the platform's Widget.
typedef RealtimeWeatherLoadedCallback = Future<void> Function(
  String regionCode,
  WeatherRealtime weather,
);

/// Claims a place in the native order of publications to one Widget source, and
/// returns the callback that may use it — null when there is none.
typedef RealtimeWeatherReservation =
    Future<RealtimeWeatherLoadedCallback?> Function(
      String source,
      RealtimeWeatherLoadedCallback publish,
    );

/// What a publication tells the Widget: a new observation, or only that the
/// location is still the one it shows.
enum WidgetOfferPurpose { observation, location }

/// Only the actual acquisition can reach native ordering. Neither a retained
/// observation nor an earlier subscriber's publication callback can replace it.
typedef WidgetOffer = ({
  WidgetOfferPurpose purpose,
  WeatherRealtime actual,
  Duration until,
});

/// One request, including its original ordering reservation. Selection belongs
/// to the latest subscriber, never to the closure that happened to start HTTP.
final class WidgetAcquisition {
  WidgetAcquisition(this.subscriber, this.publish, this.peer);

  // Compare against the same-town sample seen at dispatch even if its TTL
  // expires during HTTP. Only retiring that source revokes the comparison.
  WeatherRealtime? peer;
  final id = Object();
  int subscriber;
  RealtimeWeatherLoadedCallback? publish;
  RealtimeWeatherReservation? reserve;
  final released = Completer<void>();
  bool shareable = false;
  WidgetOffer? offer;
}

/// The platform could not take delivery (for example, no calibrated time).
/// Keep the observation visible and retry with a new ticket on the next visit.
final class WidgetPublicationDeferred implements Exception {
  const WidgetPublicationDeferred();
}

/// What the Widget may still get or is owed: the requests whose observation can
/// be published to it, and the publications it has not taken delivery of.
final class WidgetPublicationLedger {
  final _acquisitions = <HomeObservationKey, WidgetAcquisition>{};

  // Keep only operation ids for failed or unclaimed deliveries. A location
  // confirmation cannot acknowledge a different, undelivered observation.
  final _undelivered = <(HomeObservationKey, WidgetOfferPurpose), Object>{};

  int get activeCount => _acquisitions.length;
  int get undeliveredCount => _undelivered.length;

  WidgetAcquisition? operator [](HomeObservationKey? key) => _acquisitions[key];

  void operator []=(HomeObservationKey key, WidgetAcquisition acquisition) =>
      _acquisitions[key] = acquisition;

  /// Whether [acquisition] is still the one [key] is published from.
  bool owns(HomeObservationKey? key, WidgetAcquisition? acquisition) =>
      identical(_acquisitions[key], acquisition);

  /// Ends [acquisition], and lets go of the native order it holds.
  void release(HomeObservationKey key, WidgetAcquisition acquisition) {
    if (identical(_acquisitions[key], acquisition)) _acquisitions.remove(key);
    if (!acquisition.released.isCompleted) acquisition.released.complete();
  }

  /// Drops what belongs to a source that [retired] answers true for. An
  /// acquisition for the other source of such a town stays, without the peer
  /// it was compared with.
  void retireWhere(bool Function(HomeObservationKey key) retired) {
    for (final entry in _acquisitions.entries.toList()) {
      if (retired(entry.key)) {
        release(entry.key, entry.value);
      } else if (retired((entry.key.$1, !entry.key.$2))) {
        entry.value.peer = null;
      }
    }
    _undelivered.removeWhere((slot, _) => retired(slot.$1));
  }

  /// Records that [operation] has something for the Widget. A new observation
  /// takes the place of a location still to be confirmed.
  void owe(
    HomeObservationKey key,
    WidgetOfferPurpose purpose,
    Object operation,
  ) {
    if (purpose == WidgetOfferPurpose.observation) {
      _undelivered.remove((key, WidgetOfferPurpose.location));
    }
    _undelivered[(key, purpose)] = operation;
  }

  /// Whether the Widget is owed anything for [key].
  bool owes(HomeObservationKey key) =>
      _undelivered.containsKey((key, WidgetOfferPurpose.observation)) ||
      _undelivered.containsKey((key, WidgetOfferPurpose.location));

  /// The Widget took what [operation] had for it. A later operation's own debt
  /// stays.
  void settle(
    HomeObservationKey key,
    WidgetOfferPurpose purpose,
    Object operation,
  ) {
    final slot = (key, purpose);
    if (identical(_undelivered[slot], operation)) _undelivered.remove(slot);
  }

  void forgive(HomeObservationKey key) {
    _undelivered.remove((key, WidgetOfferPurpose.observation));
    _undelivered.remove((key, WidgetOfferPurpose.location));
  }

  void clear() {
    for (final entry in _acquisitions.entries.toList()) {
      release(entry.key, entry.value);
    }
    _undelivered.clear();
  }
}
