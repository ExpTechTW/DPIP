# Medium weather accessibility coverage

Accessibility of the Medium widget is checked by XCUITest against the
`WidgetFixture` app, not by a hosted view in `RunnerTests`. On a simulator
without an initialized accessibility service,
`UIHostingController.view.accessibilityElement(at:)` can enumerate an empty
tree, so a hosted test may have nothing to check.

## XCUITest (`MediumWeatherUITests`)

| What must hold | Checked by |
| --- | --- |
| The observation time appears exactly once, formatted in Taipei time for each language, and is never replaced by the entry time. The card has its fixed size and the header stays inside the 16 pt margins. | `assertCurrentWeather`, in every case |
| A stale forecast shows the localized warning exactly once, as text or as an icon depending on the space. Location, warning and time run left to right, and the warning shares a row with the time. | `assertStale`: the five languages on the narrow card, `testWideStaleMediumUsesLocalizedWarningText`, `testWideAccessibilityStaleMediumUsesLocalizedWarningImage` |
| All five forecast hours show time, weather image, temperature and probability in one column, in that order. At accessibility sizes each column is one combined label. All of it stays inside the card. | `assertForecast` |
| Stale, expired and unavailable forecasts have exactly one enabled 44 × 44 pt refresh button that does not overlap the forecast. A fresh forecast has none. | `assertRefresh`, `assertNonStale` |
| Fresh, expired and unavailable forecasts show no warning, and the last two show no hourly value. | `assertNonStale`, and `testTraditionalChineseNonStaleStatesAtRegularAndAccessibilitySizes` for all six combinations |
| Narrow stale and fresh cards with the same long location both fit. | `testNarrowStaleAndFreshForecastsFitTheirCard` |

## XCTest (`ForecastWidgetTests` in `RunnerTests`)

- `testMediumForecastFixtureFreshness`: the freshness the fixture data stands
  for.
- `testPublicationAgeBoundaries`,
  `testTransitionEntriesUseOwnDatesAndKeepAutomaticRefresh` and
  `testValidForecastHidesActionAndExpiryRestoresItWithoutLosingCurrentWeather`:
  state transitions, forecast selection and when a refresh is offered.
- `testMediumAndLargeUnavailableSectionFitsAllLocalesAndLargestText`: the size
  of the unavailable section, including before iOS 17.
- `testStaleForecastLayoutDiagnostics`: ideal sizes and rendered Medium and
  Large cards across languages and text sizes.

## What this does not cover

The frames are accessibility frames, not drawn glyphs. The fixture has a 17.0
deployment target, so the iOS 15 and 16 fallbacks are outside its range. Real
WidgetKit presentation, VoiceOver interaction and glyph clipping need separate
QA.
