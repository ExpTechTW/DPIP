/// The author's picture beside a thread or a reply.
library;

import 'package:dpip/features/bug_tracker/domain/bug_repository.dart';
import 'package:dpip/features/bug_tracker/presentation/widgets/bug_avatar_image.dart';
import 'package:material_ui/material_ui.dart';

/// The fetcher of the avatars [repository] serves; no bytes on a failure.
BugAvatarFetch bugAvatarFetcher(BugRepository repository) =>
    (url) => repository.avatar(url).then((result) => result.valueOrNull);

/// A round avatar of [radius].
///
/// 部分作者的 id 不在 users 目錄（已刪除帳號等）——解析出空 URL，此時顯示人形
/// 佔位而非對空 URI 發請求。
class BugAuthorAvatar extends StatelessWidget {
  const BugAuthorAvatar({
    super.key,
    required this.url,
    required this.fetch,
    required this.radius,
    required this.placeholderSize,
  });

  /// The avatar's address; empty when the author has none.
  final String url;

  final BugAvatarFetch fetch;
  final double radius;

  /// The size of the person icon that stands in for a missing picture.
  final double placeholderSize;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundImage: url.isEmpty ? null : BugAvatarImage(url, fetch),
      onBackgroundImageError: url.isEmpty ? null : (_, _) {},
      child: url.isEmpty
          ? Icon(Icons.person_outline, size: placeholderSize)
          : null,
    );
  }
}
