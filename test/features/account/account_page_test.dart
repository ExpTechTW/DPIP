import 'dart:async';

import 'package:dpip/core/account/account_controller.dart';
import 'package:dpip/features/account/presentation/pages/account_page.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../core/account/fakes.dart';

class _Launcher extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

void main() {
  late AccountHarness phone;
  final l10n = lookupAppLocalizations(const Locale('en'));

  setUp(() => phone = AccountHarness());

  /// Requests take a few turns of the event loop and nothing on screen moves
  /// meanwhile, so settling alone returns too early.
  Future<void> settleRequests(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AccountController>.value(
        value: phone.controller,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: AccountPage(),
        ),
      ),
    );
    await settleRequests(tester);
  }

  testWidgets('signs in and shows who is signed in', (tester) async {
    await open(tester);
    expect(find.text(l10n.accountOptional), findsOneWidget);

    final answer = Completer<Uri?>();
    late Uri page;
    phone.browser.onPage = (url) {
      page = url;
      return answer.future;
    };
    await tester.tap(find.text(l10n.accountSignIn));
    await tester.pump();
    await tester.pump();
    // Waiting for the browser: the button cannot start a second sign-in.
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.text(l10n.accountSigningIn), findsOneWidget);

    answer.complete(phone.server.approve(page));
    await settleRequests(tester);
    expect(find.text('user@example.com'), findsOneWidget);
    expect(find.text(l10n.accountUserId('42')), findsOneWidget);
    expect(find.text(l10n.accountSignIn), findsNothing);
  });

  testWidgets('says why a sign-in failed', (tester) async {
    phone.server.tokenAnswer = (403, {'error': 'too_many_tokens'});
    await open(tester);
    phone.browser.onPage = (page) async => phone.server.approve(page);
    await tester.tap(find.text(l10n.accountSignIn));
    await settleRequests(tester);
    expect(find.text(l10n.accountErrorTooManyTokens), findsOneWidget);
    // It tells the user to go there, so it has to offer the way.
    expect(find.text(l10n.accountManage), findsOneWidget);
    expect(find.text(l10n.accountSignIn), findsOneWidget);
  });

  testWidgets('signing out asks first, and admits a token left behind', (
    tester,
  ) async {
    unawaited(phone.signIn());
    await settleRequests(tester);
    phone.server.unreachable.add('/revoke');
    await open(tester);

    await tester.tap(find.text(l10n.accountSignOut));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(find.text('user@example.com'), findsOneWidget);

    await tester.tap(find.text(l10n.accountSignOut));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, l10n.accountSignOut));
    await settleRequests(tester);
    expect(find.text(l10n.accountSignIn), findsOneWidget);
    expect(find.text(l10n.accountSignOutNotRevoked), findsOneWidget);
  });

  testWidgets('the web rows lead straight to their pages', (tester) async {
    final previous = UrlLauncherPlatform.instance;
    addTearDown(() => UrlLauncherPlatform.instance = previous);
    final launcher = _Launcher();
    UrlLauncherPlatform.instance = launcher;
    unawaited(phone.signIn());
    await settleRequests(tester);
    await open(tester);
    await tester.tap(find.text(l10n.accountManage));
    await tester.tap(find.text(l10n.accountDelete));
    await tester.pumpAndSettle();
    expect(launcher.opened, [
      'https://manager.exptech.com.tw/dashboard',
      'https://manager.exptech.com.tw/dashboard/delete-account',
    ]);
  });

  testWidgets('opening the page notices a token deleted on the web', (
    tester,
  ) async {
    unawaited(phone.signIn());
    await settleRequests(tester);
    phone.server.tokens.clear();
    await open(tester);
    expect(find.text(l10n.accountErrorExpired), findsOneWidget);
    expect(find.text(l10n.accountSignIn), findsOneWidget);
  });
}
