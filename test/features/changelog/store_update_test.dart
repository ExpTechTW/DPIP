import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/features/changelog/domain/store_update_check.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 8, 20, 12);
  final released = now.subtract(const Duration(hours: 1));

  StoreUpdate? check(
    StoreUpdate? update, {
    InstallSource source = InstallSource.appStore,
    String currentVersion = '26.3',
    int currentBuild = 100,
    String? osVersion,
    String? promptedVersion,
    int promptedBuild = 0,
  }) => findStoreUpdate(
    update: update,
    source: source,
    currentVersion: currentVersion,
    currentBuild: currentBuild,
    now: now,
    osVersion: osVersion,
    promptedVersion: promptedVersion,
    promptedBuild: promptedBuild,
  );

  group('App Store update', () {
    test('a missing response stays silent', () {
      expect(check(null), isNull);
    });

    test('offers the same update at the exact one-hour boundary', () {
      final update = StoreUpdate(version: '26.4', releasedAt: released);
      expect(check(update), same(update));
    });

    test('offers an update older than one hour', () {
      final update = StoreUpdate(
        version: '26.4',
        releasedAt: now.subtract(const Duration(days: 1)),
      );
      expect(check(update), same(update));
    });

    test('waits when the release is only 59 minutes 59 seconds old', () {
      expect(
        check(
          StoreUpdate(
            version: '26.4',
            releasedAt: now.subtract(const Duration(minutes: 59, seconds: 59)),
          ),
        ),
        isNull,
      );
    });

    test('rejects a future release time', () {
      expect(
        check(
          StoreUpdate(
            version: '26.4',
            releasedAt: now.add(const Duration(seconds: 1)),
          ),
        ),
        isNull,
      );
    });

    test('requires a release time', () {
      expect(check(StoreUpdate(version: '26.4')), isNull);
    });

    test('requires a store version', () {
      expect(check(StoreUpdate(releasedAt: released)), isNull);
    });

    for (final version in [
      '',
      'v26.4',
      '26w34a',
      '26.4-beta',
      '26.4+1',
      '26..4',
      '26.4.',
      '-26.4',
      '26.4junk',
    ]) {
      test('rejects malformed store version "$version"', () {
        expect(
          check(StoreUpdate(version: version, releasedAt: released)),
          isNull,
        );
      });

      test('rejects malformed current version "$version"', () {
        expect(
          check(
            StoreUpdate(version: '26.4', releasedAt: released),
            currentVersion: version,
          ),
          isNull,
        );
      });
    }

    for (final current in ['26.4', '26.4.0', '26.5', '27.0']) {
      test('does not offer 26.4 over current version $current', () {
        expect(
          check(
            StoreUpdate(version: '26.4', releasedAt: released),
            currentVersion: current,
          ),
          isNull,
        );
      });
    }

    test('normalizes the offered version as well as the installed version', () {
      expect(
        check(
          StoreUpdate(version: '26.4.0', releasedAt: released),
          currentVersion: '26.4',
        ),
        isNull,
      );
    });

    test('compares numeric components rather than lexical ordering', () {
      final update = StoreUpdate(version: '26.10', releasedAt: released);
      expect(check(update, currentVersion: '26.9'), same(update));
    });

    for (final prompted in ['26.4', '26.4.0', '26.5']) {
      test('does not repeat a normalized or newer prompt $prompted', () {
        expect(
          check(
            StoreUpdate(version: '26.4', releasedAt: released),
            promptedVersion: prompted,
          ),
          isNull,
        );
      });
    }

    test('offers a version newer than the previous prompt', () {
      final update = StoreUpdate(version: '26.4', releasedAt: released);
      expect(check(update, promptedVersion: '26.3.0'), same(update));
    });

    test('does not confuse the Apple version with a build ordinal', () {
      final update = StoreUpdate(
        version: '26.4',
        buildCode: 1,
        releasedAt: released,
      );
      expect(
        check(update, currentBuild: 426000100, promptedBuild: 426000101),
        same(update),
      );
    });
  });

  group('App Store minimum OS', () {
    StoreUpdate needs(String minimum) => StoreUpdate(
      version: '26.4',
      releasedAt: released,
      minimumOsVersion: minimum,
    );

    for (final os in ['15.8', '15.8.1', '9.3']) {
      test('holds back a build iOS $os cannot install', () {
        expect(check(needs('16.0'), osVersion: os), isNull);
      });
    }

    for (final os in ['16', '16.0', '16.0.1', '17.2', '26.1']) {
      test('offers a build iOS $os can install', () {
        final update = needs('16.0');
        expect(check(update, osVersion: os), same(update));
      });
    }

    test('a device that cannot name its OS is not held back', () {
      final update = needs('16.0');
      expect(check(update), same(update));
      expect(check(update, osVersion: ''), same(update));
    });

    test('a store that names no minimum is not held back', () {
      final update = StoreUpdate(version: '26.4', releasedAt: released);
      expect(check(update, osVersion: '15.0'), same(update));
    });
  });

  group('App Store version name', () {
    for (final (apple, app) in [
      ('26.4.0', '26.4'),
      ('26.10.0', '26.10'),
      ('26.4.0.0', '26.4'),
      ('27.0.0', '27.0'),
      ('27.0', '27.0'),
      ('26.4', '26.4'),
      ('26.4.1', '26.4.1'),
      ('26.0.1', '26.0.1'),
      ('26', '26'),
      ('26.4.00', '26.4'),
      ('26w48a', '26w48a'),
      ('', ''),
    ]) {
      test('Apple\'s "$apple" is the app\'s "$app"', () {
        expect(trimStoreVersion(apple), app);
      });
    }
  });

  group('Google Play update', () {
    test('offers a newer build without a version or release timestamp', () {
      final update = StoreUpdate(buildCode: 101);
      expect(check(update, source: InstallSource.playStore), same(update));
    });

    test('a missing response stays silent', () {
      expect(check(null, source: InstallSource.playStore), isNull);
    });

    for (final build in <int?>[null, -1, 0, 99, 100]) {
      test('rejects missing, nonpositive or non-newer build $build', () {
        expect(
          check(StoreUpdate(buildCode: build), source: InstallSource.playStore),
          isNull,
        );
      });
    }

    for (final prompted in [101, 102]) {
      test('does not repeat a build already prompted at $prompted', () {
        expect(
          check(
            StoreUpdate(buildCode: 101),
            source: InstallSource.playStore,
            promptedBuild: prompted,
          ),
          isNull,
        );
      });
    }

    test('offers a build newer than both installed and prompted builds', () {
      final update = StoreUpdate(buildCode: 102);
      expect(
        check(update, source: InstallSource.playStore, promptedBuild: 101),
        same(update),
      );
    });

    test(
      'requires a positive store build even with a negative current build',
      () {
        expect(
          check(
            StoreUpdate(buildCode: 0),
            source: InstallSource.playStore,
            currentBuild: -1,
          ),
          isNull,
        );
      },
    );

    test(
      'does not use display versions or release age to rank Play builds',
      () {
        final update = StoreUpdate(
          version: 'invalid',
          buildCode: 101,
          releasedAt: now.add(const Duration(hours: 1)),
        );
        expect(
          check(
            update,
            source: InstallSource.playStore,
            currentVersion: 'invalid',
            promptedVersion: '99.0',
          ),
          same(update),
        );
      },
    );
  });

  group('store check rate', () {
    StoreUpdateHold? hold({Duration? checked, Duration? prompted}) =>
        storeCheckHold(
          now: now,
          checkedAt: checked == null ? null : now.subtract(checked),
          promptedAt: prompted == null ? null : now.subtract(prompted),
        );

    test('a first launch asks the store', () {
      expect(hold(), isNull);
    });

    test('asks again only after six hours', () {
      expect(
        hold(checked: const Duration(hours: 5, minutes: 59)),
        StoreUpdateHold.checked,
      );
      expect(hold(checked: const Duration(hours: 6)), isNull);
    });

    test('prompts again only after three days', () {
      expect(
        hold(prompted: const Duration(days: 2, hours: 23)),
        StoreUpdateHold.tooSoon,
      );
      expect(hold(prompted: const Duration(days: 3)), isNull);
    });

    test('a recent prompt is named before a recent check', () {
      expect(
        hold(checked: Duration.zero, prompted: Duration.zero),
        StoreUpdateHold.tooSoon,
      );
    });

    test('a stamp from a clock since set back holds nothing', () {
      expect(
        hold(
          checked: const Duration(days: -365),
          prompted: const Duration(days: -365),
        ),
        isNull,
      );
    });
  });

  group('names why nothing was offered', () {
    StoreUpdateHold? hold(
      StoreUpdate? update, {
      InstallSource source = InstallSource.appStore,
      String? osVersion,
      String? promptedVersion,
      int promptedBuild = 0,
    }) => decideStoreUpdate(
      update: update,
      source: source,
      currentVersion: '26.3',
      currentBuild: 100,
      now: now,
      osVersion: osVersion,
      promptedVersion: promptedVersion,
      promptedBuild: promptedBuild,
    ).hold;

    test('no answer', () {
      expect(hold(null), StoreUpdateHold.none);
      expect(hold(null, source: InstallSource.playStore), StoreUpdateHold.none);
    });

    test('already running it', () {
      expect(
        hold(StoreUpdate(version: '26.3', releasedAt: released)),
        StoreUpdateHold.current,
      );
      expect(
        hold(
          const StoreUpdate(buildCode: 100),
          source: InstallSource.playStore,
        ),
        StoreUpdateHold.current,
      );
    });

    test('the release gate', () {
      expect(
        hold(StoreUpdate(version: '26.4', releasedAt: now)),
        StoreUpdateHold.gate,
      );
    });

    test('the minimum OS', () {
      expect(
        hold(
          StoreUpdate(
            version: '26.4',
            releasedAt: released,
            minimumOsVersion: '16.0',
          ),
          osVersion: '15.8',
        ),
        StoreUpdateHold.minOs,
      );
    });

    test('already offered', () {
      expect(
        hold(
          StoreUpdate(version: '26.4', releasedAt: released),
          promptedVersion: '26.4',
        ),
        StoreUpdateHold.prompted,
      );
      expect(
        hold(
          const StoreUpdate(buildCode: 101),
          source: InstallSource.playStore,
          promptedBuild: 101,
        ),
        StoreUpdateHold.prompted,
      );
    });

    test('an offer holds nothing back', () {
      final decision = decideStoreUpdate(
        update: StoreUpdate(version: '26.4', releasedAt: released),
        source: InstallSource.appStore,
        currentVersion: '26.3',
        currentBuild: 100,
        now: now,
      );
      expect(decision.hold, isNull);
      expect(decision.offer?.version, '26.4');
    });
  });

  for (final source in [
    InstallSource.testFlight,
    InstallSource.development,
    InstallSource.github,
    InstallSource.unknown,
  ]) {
    test('${source.name} does not receive store update prompts', () {
      expect(
        check(
          StoreUpdate(version: '26.4', buildCode: 101, releasedAt: released),
          source: source,
        ),
        isNull,
      );
    });
  }
}
