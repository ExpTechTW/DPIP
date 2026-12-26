/// Opening a web page outside the app.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in the browser, reporting a failure to the user rather than
/// leaving a row that silently does nothing.
Future<void> openExternalLink(BuildContext context, String url) async {
  // Capture context-bound objects before the async gap.
  final messenger = ScaffoldMessenger.of(context);
  final failed = AppLocalizations.of(context).moreLinkOpenFailed;
  try {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok) throw Exception('launchUrl returned false for $url');
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, 'open external link $url');
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}

/// Opens [href] in the browser and says nothing when that fails: the failure
/// is only logged, as [failureLog].
///
/// For a link inside a text. Does nothing without an address, or with one that
/// is not a URL.
Future<void> openExternalLinkQuietly(
  String? href, {
  required String failureLog,
}) async {
  if (href == null || href.isEmpty) return;
  final uri = Uri.tryParse(href);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, failureLog);
  }
}
