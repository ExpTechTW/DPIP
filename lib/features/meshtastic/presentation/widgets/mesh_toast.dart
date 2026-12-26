import 'package:material_ui/material_ui.dart';

/// Shows [message] in a snack bar, replacing the one on screen.
void meshToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
