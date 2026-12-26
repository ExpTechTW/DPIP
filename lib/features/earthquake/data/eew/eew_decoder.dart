/// The one mapping from the EEW endpoints' JSON to the alerts the app shows.
library;

import 'package:dpip/features/earthquake/domain/eew/eew.dart';

/// Decodes [raw]: JMA never, and only CWA when [cwaOnly] says the user asked
/// for that. It is read on every call, so a changed setting applies at once.
List<Eew> decodeEewAlerts(
  List<dynamic> raw, {
  required bool Function() cwaOnly,
}) {
  final all = [
    for (final item in raw) Eew.fromJson(item as Map<String, dynamic>),
  ];
  final onlyCwa = cwaOnly();
  return [
    for (final e in all)
      if (!e.isJma && (!onlyCwa || e.isCwa)) e,
  ];
}
