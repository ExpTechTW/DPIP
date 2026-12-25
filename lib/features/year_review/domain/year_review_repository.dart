/// Loads one year's review from everything the device already knows.
library;

import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';

/// The year-in-review screen's one dependency.
///
/// A single call rather than three, because the screen shows one story: the
/// sections are assembled together so the same year's numbers are consistent,
/// and a section that cannot be built is null inside the review rather than a
/// failure of the whole screen.
abstract interface class YearReviewRepository {
  /// The review for [year] (a Taipei calendar year).
  ///
  /// Never returns `Err` for a missing section: no usage history, no track and
  /// no known location are ordinary states and each shows its own empty card.
  /// An `Err` means the review itself could not be assembled.
  Future<Result<YearReview>> load(int year);
}
