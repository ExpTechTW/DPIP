/// The `live_eew` highlight: Live Activities and Android Live Updates.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/highlight_mini_tag.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Faithfully reproduces `EEWLockScreenView` and the Dynamic Island compact
/// layout (`ios/Shared/EEWActivityViews.swift`, `EEWPresentation.swift`) using
/// DPIP's real CWA intensity palette and the shared test scenario vector
/// (`live_activity_scenarios.dart`), clearly labelled as a test layout.
class LiveEewVisual extends StatelessWidget {
  const LiveEewVisual({super.key});

  // Exact constants from ios/Shared/EEWPresentation.swift (standard TREM usable).
  static const Color _tintBg = Color(0xFF211B04);
  static const Color _kindBadgeBg = Color(0xFFFFC800);
  static const Color _precisionUsableDot = Color(0xFFFFC800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _islandPill(),
        const SizedBox(height: AppSpacing.md),
        _lockScreen(theme, l10n),
        const SizedBox(height: AppSpacing.sm + 2),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            HighlightMiniTag(
              icon: Icons.phone_iphone,
              label: 'iOS · ${l10n.notifyTestLiveActivityIos}',
            ),
            const HighlightMiniTag(icon: Icons.watch_outlined, label: 'Watch'),
            HighlightMiniTag(
              icon: Icons.android,
              label: 'Android 16+ · ${l10n.notifyTestLiveActivityAndroid}',
            ),
          ],
        ),
      ],
    );
  }

  /// Dynamic Island compact pill (EEWIslandCompactLeading / Trailing).
  Widget _islandPill() {
    final published4Fill = IntensityColors.published(4);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF000000),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: published4Fill,
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Text(
              '4',
              style: TextStyle(
                color: Colors.black,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                height: 1,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 42),
          Icon(
            Icons.schedule,
            size: 12,
            color: Colors.white.withValues(alpha: 0.72),
          ),
          const SizedBox(width: 4),
          const Text(
            '15s',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  /// Lock-screen EEWLockScreenView (exact tint #211B04 + 3-column table).
  Widget _lockScreen(ThemeData theme, AppLocalizations l10n) {
    // Real CWA intensity 4 fill (respects AppColorVision).
    final level4Fill = IntensityColors.discrete(4);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: _tintBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lockScreenTitle(theme, l10n),
          const SizedBox(height: 12),
          // Exact 3-column EEWLockScreenView body (local · epicenter · ETA).
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _localIntensityColumn(theme, l10n, level4Fill),
              const SizedBox(width: 10),
              _epicenterColumn(theme, l10n, level4Fill),
              const SizedBox(width: 8),
              _countdownColumn(theme, l10n),
            ],
          ),
        ],
      ),
    );
  }

  /// EEWLockScreenTitle: kind badge · #3 · HH:mm:ss ... ● TREM
  Widget _lockScreenTitle(ThemeData theme, AppLocalizations l10n) {
    final originClock = clockSecondsFormat.format(AppTime.utc.toLocal());

    return Row(
      children: [
        Flexible(
          flex: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _kindBadgeBg,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              l10n.eewTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: Colors.black,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          '#3',
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          flex: 3,
          child: Text(
            originClock,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.65),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: _precisionUsableDot,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          'TREM',
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  /// Column 1: Local intensity (52×52 radius 13 block).
  Widget _localIntensityColumn(
    ThemeData theme,
    AppLocalizations l10n,
    Color level4Fill,
  ) {
    // Contrast ink for the CWA intensity 4 fill (respects AppColorVision).
    final level4Ink = IntensityColors.onDiscrete(4);

    return SizedBox(
      width: 56,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.eewLocalIntensity,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.64),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: level4Fill,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '4',
              style: TextStyle(
                color: level4Ink,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Column 2: Shared test scenario vector (tremPrecision).
  Widget _epicenterColumn(
    ThemeData theme,
    AppLocalizations l10n,
    Color level4Fill,
  ) {
    return Expanded(
      child: SizedBox(
        height: 70,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              l10n.notifyTestTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                height: 1.15,
              ),
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  const Text(
                    'M5.8',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '20 km',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // EEWMaxEstimate: 8×8 intensity square + max label.
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: level4Fill,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '${l10n.seismometerSessionMax} 4',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Column 3: Arrival countdown (EEWCountdown — no fake bar).
  Widget _countdownColumn(ThemeData theme, AppLocalizations l10n) {
    return SizedBox(
      width: 60,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            l10n.eewSWave,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.64),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 52,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.eewCountdown(15),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
