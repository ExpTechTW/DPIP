/// Year-in-review providers.
library;

import 'package:dpip/core/di/shared_deps.dart';
import 'package:dpip/features/earthquake/domain/report_repository.dart';
import 'package:dpip/features/year_review/data/native_review_pictures.dart';
import 'package:dpip/features/year_review/data/year_review_repository_impl.dart';
import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:dpip/features/year_review/domain/year_review_repository.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// Exposes [YearReviewRepository] for the More tab's year-in-review banner.
///
/// The catalogue is read from context rather than built here: [ReportRepository]
/// is the earthquake feature's provider, and a review that built its own would
/// be a second client for the same endpoint. Lazy, so the read happens on the
/// first open of the page — after every provider in the list exists.
List<SingleChildWidget> yearReviewProviders(SharedDeps deps) => [
  Provider<ReviewPictures>(create: (_) => const NativeReviewPictures()),
  Provider<YearReviewRepository>(
    create: (context) => YearReviewRepositoryImpl(
      deps.usageStore,
      context.read<ReportRepository>(),
      () async => _userCity(deps),
      deps.weatherDayStore,
      deps.townBoundaries,
      deps.townDirectory,
    ),
  ),
];

/// The city the review counts felt earthquakes for: the township pinned by
/// hand, else the one the GPS resolved.
///
/// The name is [Town.cityName] (`臺北市`), which is the key the report
/// catalogue's per-area intensities use and therefore the value its `city`
/// filter expects. Null when nothing is known — the card then says so instead
/// of counting for the wrong city.
String? _userCity(SharedDeps deps) {
  final manual = deps.locationMode.manualTown;
  if (manual != null) return manual.cityName;
  return deps.townDirectory.byCode(deps.regionStore.currentCode)?.cityName;
}
