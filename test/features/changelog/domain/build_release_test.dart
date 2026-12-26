import 'package:dpip/features/changelog/domain/build_release.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:flutter_test/flutter_test.dart';

ReleaseNote _note(String tag, {String name = '', int day = 1}) => ReleaseNote(
  tagName: tag,
  name: name,
  prerelease: false,
  publishedAt: DateTime.utc(2026, 8, day),
);

void main() {
  test('a plain major.minor label is a release, anything else is not', () {
    expect(isReleaseLabel('26.1'), isTrue);
    for (final label in ['26w33b', '26.1.0', 'v26.1', 'dev', '']) {
      expect(isReleaseLabel(label), isFalse, reason: label);
    }
  });

  test('a release names a build by its tag or its name, v or not', () {
    expect(releaseNamesBuild(_note('v26.1'), '26.1'), isTrue);
    expect(releaseNamesBuild(_note('26.1'), '26.1'), isTrue);
    expect(releaseNamesBuild(_note('x', name: 'v26w33b'), '26w33b'), isTrue);
    expect(releaseNamesBuild(_note('v26.10', name: '26.10'), '26.1'), isFalse);
  });

  group('the release of a build', () {
    test('is the first note that names it, however old', () {
      final notes = [_note('v26.2', day: 9), _note('v26.1', day: 2)];
      expect(releaseForBuild(notes, '26.1'), same(notes[1]));
    });

    test('is the newest note when none names it', () {
      final notes = [
        _note('v26.1', day: 2),
        _note('v26.3', day: 20),
        _note('v26.2', day: 9),
      ];
      expect(releaseForBuild(notes, 'dev'), same(notes[1]));
    });

    test('is null without any note', () {
      expect(releaseForBuild(const [], '26.1'), isNull);
    });
  });
}
