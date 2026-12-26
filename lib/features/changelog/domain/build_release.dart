/// Which published release an installed build is.
library;

import 'package:dpip/features/changelog/domain/release_note.dart';

// Compiled once: these run per fetched note on every rebuild, and every inline
// `RegExp(...)` compiles a fresh pattern.
final RegExp _releaseLabel = RegExp(r'^\d+\.\d+$');
final RegExp _vPrefix = RegExp(r'^v');

/// Whether [label] names a release: a plain `major.minor`, such as `26.1`.
/// Anything else (`26w33b`, `dev`, a local build) is a snapshot.
bool isReleaseLabel(String label) => _releaseLabel.hasMatch(label);

/// Whether [note] answers for the build named [label]: its tag or its name,
/// with a leading `v` stripped, is that label.
bool releaseNamesBuild(ReleaseNote note, String label) {
  final tag = note.tagName.replaceFirst(_vPrefix, '');
  final name = note.name.replaceFirst(_vPrefix, '');
  return tag == label || name == label;
}

/// The release of [notes] that answers for the build named [label], or null
/// when there are no notes at all.
///
/// A build no published release names (a dev/local label, or a snapshot newer
/// than the fetched page) falls back to the newest note. Newest by publish
/// time, not list position: a page's order is the API's to promise, and no
/// reader of this may depend on it.
ReleaseNote? releaseForBuild(List<ReleaseNote> notes, String label) {
  for (final note in notes) {
    if (releaseNamesBuild(note, label)) return note;
  }
  if (notes.isEmpty) return null;
  return notes.reduce((a, b) => a.publishedAt.isAfter(b.publishedAt) ? a : b);
}
