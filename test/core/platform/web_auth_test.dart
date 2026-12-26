import 'package:dpip/core/platform/web_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.exptech.dpip/web_auth');
  const auth = PlatformWebAuth();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final page = Uri.parse('https://example.com/a?b=c%20d');

  void answer(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  test('passes the page on and returns the callback', () async {
    answer((call) async {
      expect(call.method, 'authenticate');
      expect(call.arguments, {'url': '$page', 'callbackScheme': 'app'});
      return 'app://oauth/callback?code=1';
    });
    final callback = await auth.authenticate(page, callbackScheme: 'app');
    expect(callback?.queryParameters, {'code': '1'});
  });

  test('a closed page is null, a refusal is not', () async {
    answer((_) async => null);
    expect(await auth.authenticate(page, callbackScheme: 'app'), isNull);

    answer((_) async => throw PlatformException(code: 'no_browser'));
    await expectLater(
      auth.authenticate(page, callbackScheme: 'app'),
      throwsA(isA<WebAuthUnavailable>()),
    );
    expect(await auth.takeLaunchCallback(), isNull);
  });

  test('without a platform side there is no browser', () async {
    await expectLater(
      auth.authenticate(page, callbackScheme: 'app'),
      throwsA(isA<WebAuthUnavailable>()),
    );
    expect(await auth.takeLaunchCallback(), isNull);
  });
}
