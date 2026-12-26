/// The way from the read-only tracker to the Discord channel behind it.
library;

import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where new bugs are reported and discussed.
const String bugDiscordUrl = 'https://exptech.com.tw/dc';

/// Opens [bugDiscordUrl], and tells the reader when that fails.
Future<void> openBugDiscord(BuildContext context) async {
  final failed = AppLocalizations.of(context).moreLinkOpenFailed;
  try {
    final ok = await launchUrl(
      Uri.parse(bugDiscordUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failed)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failed)));
    }
  }
}
