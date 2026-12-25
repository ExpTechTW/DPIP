/// Work tied to a page being on screen: every way a page stops being seen.
library;

import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/navigation/run_while_on_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('outside the shell only the app\'s own state counts', (
    tester,
  ) async {
    await tester.pumpWidget(const _Page());
    final page = tester.state<_PageState>(find.byType(_Page));
    expect(page.running, isTrue);

    void app(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    app(AppLifecycleState.inactive);
    expect(page.running, isTrue, reason: 'a transient overlay');
    app(AppLifecycleState.hidden);
    expect(page.running, isFalse);
    app(AppLifecycleState.paused);
    expect(page.running, isFalse);
    app(AppLifecycleState.resumed);
    expect(page.running, isTrue);
  });

  testWidgets('another tab or a page over the shell stops it', (tester) async {
    final tabs = VisibleTab(1);
    addTearDown(tabs.dispose);
    await tester.pumpWidget(
      VisibleTabScope(visibleTab: tabs, child: const _Page()),
    );
    final page = tester.state<_PageState>(find.byType(_Page));
    expect(page.running, isFalse, reason: 'built behind another tab');

    tabs.value = 0;
    expect(page.running, isTrue);
    tabs.shellOnTop = false;
    expect(page.running, isFalse);
    tabs.shellOnTop = true;
    expect(page.running, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    tabs.value = 1;
    expect(page.running, isTrue, reason: 'no longer listening');
  });

  testWidgets('a route on its way out does not start again', (tester) async {
    final tabs = VisibleTab(1);
    addTearDown(tabs.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      VisibleTabScope(
        visibleTab: tabs,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) => _route(const SizedBox.shrink()),
          ),
        ),
      ),
    );
    navigator.currentState!.push(_route(const _Page()));
    await tester.pumpAndSettle();
    final page = tester.state<_PageState>(find.byType(_Page));

    // Popped in the frame its tab comes back, before the tab says so.
    navigator.currentState!.pop();
    tabs.value = 0;
    await tester.pump(const Duration(milliseconds: 50));
    expect(page.mounted, isTrue);
    expect(page.running, isFalse);
    await tester.pumpAndSettle();
  });
}

Route<void> _route(Widget child) => PageRouteBuilder<void>(
  transitionDuration: const Duration(milliseconds: 300),
  reverseTransitionDuration: const Duration(milliseconds: 300),
  pageBuilder: (_, _, _) => child,
);

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page>
    with WidgetsBindingObserver, RunWhileOnScreen {
  var running = false;

  @override
  int get tabIndex => 0;

  @override
  void startRunning() => running = true;

  @override
  void stopRunning() => running = false;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
