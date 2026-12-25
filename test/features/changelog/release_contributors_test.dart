import 'dart:convert';
import 'dart:typed_data';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_contributors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One transparent pixel.
final Uint8List _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

/// Has a picture for `alice` and for nobody else.
class _Avatars implements ChangelogRepository {
  final requested = <String>[];

  @override
  Future<Result<Uint8List>> avatarBytes(String login) async {
    requested.add(login);
    return login == 'alice'
        ? Ok(_picture)
        : const Err(UnexpectedFailure('no picture'));
  }

  @override
  Future<Result<List<ReleaseNote>>> releases({int page = 1}) async =>
      const Ok([]);
}

void main() {
  testWidgets('a strip that moves on to other people drops the old picture', (
    tester,
  ) async {
    final repo = _Avatars();
    Widget strip(String body) => Provider<ChangelogRepository>.value(
      value: repo,
      child: MaterialApp(
        home: Scaffold(body: ContributorStrip(body: body)),
      ),
    );
    CircleAvatar avatar() => tester.widget(find.byType(CircleAvatar));

    await tester.pumpWidget(strip('- a change — @alice'));
    await tester.pumpAndSettle();
    expect(avatar().foregroundImage, isNotNull);

    // The same row of the list, now showing another release.
    await tester.pumpWidget(strip('- a change — @bob'));
    await tester.pumpAndSettle();
    expect(repo.requested, ['alice', 'bob']);
    expect(avatar().foregroundImage, isNull);
    expect(find.text('B'), findsOneWidget);
  });
}
