import 'package:material_ui/material_ui.dart';

/// Whether the system asks for less motion; the share sheet then opens, loads
/// and reports without animation.
bool earthquakeShareReducesMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.reduceMotionOf(context);
