/// Copying a text out of the assistant's pages.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Puts [text] on the clipboard, then says [message] in a snackbar.
Future<void> copyWithToast(
  BuildContext context,
  String text, {
  required String message,
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
