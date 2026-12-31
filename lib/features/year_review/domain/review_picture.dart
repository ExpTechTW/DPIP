/// The pictures a year can be shared as, and what each one is given.
///
/// The pictures are drawn by the native `dpip_review_pic` library from a small
/// JSON document. This file is the only place that decides what goes into it,
/// because a shared picture leaves the device: which townships were visited,
/// but not for how long, no overnight place, no home city, no dates of where
/// the user was. The library rejects a field it does not know, so an addition
/// here is always a decision.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';

/// Which picture to draw. The index is the C ABI value.
enum ReviewPictureCard {
  /// Every section the review has.
  summary,

  /// Opens, and the hours of the day they happened in.
  usage,

  /// The townships visited, on a map.
  places,

  /// One month's movement, to about 1 km.
  track,
}

enum ReviewPictureFormat {
  post4By5(2, 1080, 1350),
  story9By16(3, 1080, 1920);

  const ReviewPictureFormat(this.nativeId, this.width, this.height);

  final int nativeId;
  final int width;
  final int height;

  double get aspectRatio => width / height;
}

/// The index is the C ABI value.
enum ReviewPictureTheme { light, dark }

/// Opens the renderer. A build without the native library is a normal state,
/// so opening is a [Result].
abstract interface class ReviewPictures {
  Future<Result<ReviewPictureRenderer>> open();
}

/// Draws pictures until it is disposed. Requests are served one at a time.
abstract interface class ReviewPictureRenderer {
  /// Draws one picture from [input] (see [reviewPictureInput]) as a PNG.
  Future<Result<Uint8List>> render(
    Uint8List input, {
    required ReviewPictureCard card,
    required ReviewPictureFormat format,
    required ReviewPictureTheme theme,
  });

  /// Frees the native renderer once the requests already made are done.
  Future<void> dispose();
}

/// The pictures [review] has something to show on, in the order they are
/// offered. Empty when there is nothing to share at all.
List<ReviewPictureCard> reviewPictureCards(YearReview review) {
  final usage = _usage(review);
  return [
    if (usage != null ||
        review.track != null ||
        _places(review) != null ||
        _weather(review) != null ||
        review.quakes != null)
      ReviewPictureCard.summary,
    if (usage != null &&
        usage.hours.length == 24 &&
        usage.hours.any((opens) => opens > 0))
      ReviewPictureCard.usage,
    if (_places(review) != null) ReviewPictureCard.places,
    if (review.track?.lastMonth != null) ReviewPictureCard.track,
  ];
}

/// [review] as Review Render Input v1, for drawing [card].
///
/// The movement is only put in for the one card that draws it, so a picture
/// the user did not choose for it cannot contain it.
Uint8List reviewPictureInput(YearReview review, ReviewPictureCard card) {
  final usage = _usage(review);
  final track = review.track;
  final path = card == ReviewPictureCard.track ? track?.lastMonth : null;
  final places = _places(review);
  final weather = _weather(review);
  final quakes = review.quakes;
  final strongest = quakes?.strongest;
  return utf8.encode(
    jsonEncode({
      'schema_version': 1,
      'locale': 'zh-Hant',
      'year': review.year,
      'usage': usage == null
          ? null
          : {
              'opens': usage.opens,
              'active_days': usage.activeDays,
              'foreground_minutes': usage.foregroundMinutes,
              'hours': usage.hours.length == 24 ? usage.hours : null,
            },
      'track': track == null
          ? null
          : {
              'total_km': track.totalKm,
              'last_month': path == null
                  ? null
                  : {
                      'month': path.month,
                      'km': path.km,
                      'segments': [
                        for (final segment in path.segments)
                          [
                            for (final point in segment)
                              [point.latitude, point.longitude],
                          ],
                      ],
                    },
            },
      'places': places == null
          ? null
          : {
              'counties': places.counties.toList(),
              // Sorted: the set's own order says where the time was spent.
              'town_codes': places.visitedTownCodes.toList()..sort(),
            },
      'weather': weather == null
          ? null
          : {
              'hottest_c': weather.hottest?.value,
              'coldest_c': weather.coldest?.value,
              'wettest_mm': weather.wettest?.value,
            },
      'quakes': quakes == null
          ? null
          : {
              'felt_count': quakes.feltCount,
              'max_intensity': quakes.maxIntensity,
              'monthly': quakes.monthly,
              'strongest': strongest == null
                  ? null
                  : {
                      'magnitude': strongest.magnitude,
                      'location': strongest.location,
                      'time': strongest.time,
                      'intensity': strongest.intensity,
                    },
            },
    }),
  );
}

UsageSummary? _usage(YearReview review) {
  final usage = review.usage;
  return usage == null || usage.isEmpty ? null : usage;
}

PlacesSummary? _places(YearReview review) {
  final places = review.places;
  return places == null || places.visitedTownCodes.isEmpty ? null : places;
}

WeatherYearSummary? _weather(YearReview review) {
  final weather = review.weather;
  return weather == null || weather.isEmpty ? null : weather;
}
