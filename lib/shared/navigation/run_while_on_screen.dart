/// Runs a page's work only while someone can see the page.
library;

import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:flutter/widgets.dart';

/// Calls [startRunning] while the page is on screen and [stopRunning] while it
/// is not: its tab is selected with nothing over the shell, its own route is
/// not on its way out, and the app is in the foreground.
///
/// `ActiveWhileVisible` is the looser sibling: it stops for an `inactive` app,
/// where this one keeps a measurement going, and it does not see the page's
/// own route being popped.
///
/// Either may be called again without the answer having changed, so both must
/// be idempotent. A page still has to stop its work in `dispose`.
mixin RunWhileOnScreen<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  VisibleTab? _visibleTab;
  ModalRoute<Object?>? _route;
  var _foreground = true;

  /// The shell branch the page lives in.
  @protected
  int get tabIndex;

  @protected
  void startRunning();

  @protected
  void stopRunning();

  @override
  void initState() {
    super.initState();
    _foreground = _inForeground(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final visibleTab = VisibleTabScope.of(context);
    if (!identical(visibleTab, _visibleTab)) {
      _visibleTab?.removeListener(_syncRunning);
      _visibleTab = visibleTab;
      visibleTab?.addListener(_syncRunning);
    }
    _syncRunning();
  }

  /// `inactive` stays in the foreground: it is a transient overlay and the
  /// page is still on screen. A null state has not reported a background
  /// transition.
  bool _inForeground(AppLifecycleState? state) => switch (state) {
    AppLifecycleState.paused ||
    AppLifecycleState.hidden ||
    AppLifecycleState.detached => false,
    AppLifecycleState.resumed || AppLifecycleState.inactive || null => true,
  };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = _inForeground(state);
    if (foreground == _foreground) return;
    _foreground = foreground;
    _syncRunning();
  }

  /// No [VisibleTabScope] means the page is outside the shell, so only the
  /// app lifecycle can hide it.
  ///
  /// A route that is being popped is off screen whatever the tab says. Coming
  /// back to the Data tab after the page's switch went off closes the page in
  /// the same frame the tab appears, and the tab is announced after that frame
  /// — without this, the work would run again for the length of the exit
  /// animation.
  bool get _onScreen =>
      (_route?.isActive ?? true) && (_visibleTab?.isOnScreen(tabIndex) ?? true);

  void _syncRunning() {
    if (_foreground && _onScreen) {
      startRunning();
    } else {
      stopRunning();
    }
  }

  @override
  void dispose() {
    _visibleTab?.removeListener(_syncRunning);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
