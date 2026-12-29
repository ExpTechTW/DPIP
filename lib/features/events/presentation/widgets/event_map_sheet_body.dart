/// The event map sheet's content: the card's detail.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/presentation/event_map_focus.dart';
import 'package:dpip/features/events/presentation/pages/event_detail_page.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_event_banner.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:dpip/shared/widgets/error_view.dart';
import 'package:material_ui/material_ui.dart';

/// The detail page's content ([EventDetailSections]) under the event map's
/// grip, from the same request that drew the area: its header is what the
/// sheet shows at rest, and dragging it up reads the rest.
///
/// Until the detail lands — or when it fails — the card's heading from the
/// list ([MapEventBanner]) stands in, saying which.
class EventMapSheetBody extends StatefulWidget {
  const EventMapSheetBody({
    super.key,
    required this.request,
    required this.focus,
  });

  final EventMapRequest request;

  /// The hand-off's current focus.
  final MapEventFocus focus;

  @override
  State<EventMapSheetBody> createState() => _EventMapSheetBodyState();
}

class _EventMapSheetBodyState extends State<EventMapSheetBody> {
  late Future<Result<EventCardDetail>> _detail = widget.request.detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: FutureBuilder<Result<EventCardDetail>>(
        future: _detail,
        // A retry's snapshot keeps the old failure until the new answer lands;
        // reading it only when done takes the retry button away meanwhile.
        builder: (context, snapshot) => switch (snapshot.connectionState ==
                ConnectionState.done
            ? snapshot.data
            : null) {
          null => MapEventBanner(focus: widget.focus),
          Err(:final failure) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MapEventBanner(focus: widget.focus),
              ErrorView(
                headline: l10n.commonFetchFailed,
                detail: failure.message,
                onRetry: () => setState(() {
                  _detail = retryEventDetail(context, widget.request);
                }),
              ),
            ],
          ),
          Ok(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EventDetailSections(detail: value),
              // An empty map must say why: the area failed, or there is none.
              if (widget.focus.failed)
                ErrorView(
                  headline: l10n.mapEventAreaFailed,
                  onRetry: () => retryEventArea(context, widget.request, value),
                )
              else if (!widget.focus.loading && !widget.focus.hasArea) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.mapEventNoArea,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        },
      ),
    );
  }
}
