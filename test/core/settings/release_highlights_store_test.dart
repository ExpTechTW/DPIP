import 'package:dpip/core/settings/release_highlights_store.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unseen by default, seen after markSeen, idempotent', () async {
    final settings = SettingsStore.inMemory();
    final store = ReleaseHighlightsStore(settings);
    var notifications = 0;
    store.addListener(() => notifications++);

    expect(store.seenVersion, isNull);
    expect(store.isSeen, isFalse);

    await store.markSeen();
    expect(store.seenVersion, ReleaseHighlightsStore.currentVersion);
    expect(store.isSeen, isTrue);
    expect(notifications, 1);

    await store.markSeen();
    expect(notifications, 1);
  });

  test('earlier seen version still prompts for current release cycle', () {
    final settings = SettingsStore.inMemory({
      SettingKeys.seenReleaseHighlights.name: '26.4',
    });
    final store = ReleaseHighlightsStore(settings);

    expect(store.seenVersion, '26.4');
    expect(store.isSeen, isFalse);
  });

  test('reload notifies listeners after external store updates', () async {
    final settings = SettingsStore.inMemory();
    final store = ReleaseHighlightsStore(settings);
    var notifications = 0;
    store.addListener(() => notifications++);

    await settings.setString(
      SettingKeys.seenReleaseHighlights,
      ReleaseHighlightsStore.currentVersion,
    );
    expect(store.isSeen, isTrue);
    expect(notifications, 0);

    store.reload();
    expect(notifications, 1);
  });
}
