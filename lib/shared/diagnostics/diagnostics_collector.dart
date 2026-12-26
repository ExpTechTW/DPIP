/// The diagnostics collector, wired to the app's services.
library;

import 'package:dpip/core/diagnostics/diagnostics_report.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/push/live_activity_registration.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:dpip/core/storage/app_database.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// A collector with the services [context] provides; [liveActivities] adds the
/// Live Activity section, which only the Developer page shows.
DiagnosticsCollector diagnosticsCollectorOf(
  BuildContext context, {
  bool liveActivities = false,
}) => DiagnosticsCollector(
  notifications: context.read<NotificationService>(),
  database: context.read<AppDatabase>(),
  backgroundLocation: context.read<BackgroundLocationService>(),
  etagCache: context.read<EtagCacheStore?>(),
  networkUsage: context.read<NetworkUsageStore?>(),
  liveActivities: liveActivities
      ? context.read<LiveActivityAuthorization>()
      : null,
  liveActivityRegistration: liveActivities
      ? context.read<LiveActivityRegistration?>()
      : null,
);
