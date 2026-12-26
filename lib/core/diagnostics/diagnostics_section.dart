/// What a diagnostics dump is made of, and the text it is pasted as.
library;

/// One labelled diagnostic value. A null value renders as a dash — the field
/// was asked for and the platform had no answer, which is itself information.
typedef DiagnosticsField = ({String label, String? value});

/// A titled group of fields: one card on the Developer page, one `[Heading]`
/// block in a pasted dump.
typedef DiagnosticsSection = ({String title, List<DiagnosticsField> fields});

/// Values that require explicit consent before a diagnostics upload.
///
/// One list owns the policy so the confirmation copy and the upload path cannot
/// drift. Without consent these labels stay visible but their values become the
/// literal `null`, making the omission unambiguous to whoever reads the dump.
const Set<String> diagnosticsSensitiveLabels = {
  'Centred on',
  'Live Activity token',
};

/// The sections as the text that gets pasted.
///
/// Labels in [redacted] are dropped entirely. Labels in [nulled] remain in the
/// report with the literal value `null`, so support can distinguish a privacy
/// choice from a platform that failed to answer the diagnostic.
String diagnosticsText(
  List<DiagnosticsSection> sections, {
  Set<String> redacted = const {},
  Set<String> nulled = const {},
}) {
  final buffer = StringBuffer('DPIP diagnostics');
  for (final section in sections) {
    final fields = [
      for (final field in section.fields)
        if (!redacted.contains(field.label)) field,
    ];
    if (fields.isEmpty) continue;
    buffer.writeln('\n[${section.title}]');
    for (final field in fields) {
      final value = nulled.contains(field.label) ? 'null' : field.value ?? '—';
      buffer.writeln('${field.label}: $value');
    }
  }
  return buffer.toString().trim();
}

/// How long ago or how far off, in one unit: `moments`, `5 min`, `3 h`, `2 d`.
String diagnosticsAge(Duration d) {
  if (d.inMinutes < 1) return 'moments';
  if (d.inHours < 1) return '${d.inMinutes} min';
  if (d.inDays < 1) return '${d.inHours} h';
  return '${d.inDays} d';
}
