import 'package:flutter/foundation.dart';

/// A one-shot signal fired when the home tab is re-selected.
///
/// The home tab lives in a persistent [IndexedStack] branch, so its state
/// survives navigating away. Firing this on re-selection lets the page refresh
/// what would otherwise go stale: the sheet snaps back to its resting detent,
/// and the map backdrop re-captures with the latest radar frame.
class HomeResetSignal extends ChangeNotifier {
  /// Whether the latest [fire] asked for the sheet to go back to rest.
  bool get resetsSheet => _resetsSheet;
  bool _resetsSheet = true;

  /// Requests a reset. Listeners refresh the map, and restore the sheet unless
  /// [sheet] is false.
  ///
  /// Coming back to the app is not coming back to the tab: a pull of Control
  /// or Notification Centre can take the app through `hidden` and back, and a
  /// sheet the user had open must still be open when it closes. That refresh
  /// passes `sheet: false`.
  void fire({bool sheet = true}) {
    _resetsSheet = sheet;
    notifyListeners();
  }
}
