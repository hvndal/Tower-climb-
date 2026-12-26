# Factum: architecture

## Layout

```
FactumKit/Sources/
  FactumCore/      pure Swift. Models, protocols, fakes; engine code goes here too
  FactumRun/       pure Swift. Live run, distance filter, gating, notification decision
  FactumContent/   Foundation only. Bundled JSON and the loader (BundledCatalog)
  FactumShaders/   Metal, iOS only
  FactumDesign/    tokens (pure), SwiftUI components (guarded)
  FactumSystem/    HealthKit, Core Location, Core Motion, ActivityKit, StoreKit adapters (guarded)
App/               iPhone app. Features/<name>/, Intents/, AppIcon.icon, Resources/ (generated)
Watch/             watch app          WatchWidgets/  complications
Widgets/           iPhone widgets and Live Activity
Shared/Code/       compiled into app, watch and both widget extensions (must be extension safe)
Shared/Intents/    app and iPhone widgets
Shared/Resources/  fonts, asset catalog, privacy manifest, Localizable.xcstrings (generated)
Localization/<lang>/<area>.json
AppTests/  UITests/  Config/  scripts/  .github/workflows/
```

Modules depend only downward: everything may use `FactumCore`; `FactumSystem` also uses
`FactumRun`; features depend on FactumCore protocols, never on a concrete adapter.

## Ownership

Edit only your own folders. For a change to a shared contract or to `project.yml`, make the
smallest additive change and report it.

| Role | Owns | English string files |
|---|---|---|
| Foundation | `Package.swift`, `project.yml`, `FactumCore/{Measure,Time,Models,Protocols,Localization,Support,Fakes}`, `scripts/build_strings.py` | |
| Engine | `FactumCore/{Engine,Deck,Recap,Matching}/`, `FactumCoreTests/Engine*` | |
| Run | `FactumRun/`, `FactumRunTests/` | |
| Content | `FactumContent/`, `FactumContentTests/`, `scripts/build_content.py`, photos (`Shared/Photos/`, added to the iPhone app and widget sources) | `comparisons*.json`, `feats*.json` |
| Design system | `FactumDesign/`, `FactumShaders/`, `Shared/Resources/Assets.xcassets`, fonts | `design.json` |
| System adapters | `FactumSystem/`, `Shared/Code/` (wiring and stores) | `system.json`, `permissions.json` |
| Today and reveal | `App/Features/{Today,Onboarding}/`, `App/FactumApp.swift`, `App/RootView.swift` | `common.json`, `today.json`, `onboarding.json` |
| Recap screens | `App/Features/Recap/` | `recap.json` |
| Go | `App/Features/Go/` | `go.json` |
| Collection and Settings | `App/Features/{Collection,Settings}/` | `collection.json`, `settings.json` |
| Sharing | `App/Features/Share/` | `share.json` |
| Pro | `App/Features/Paywall/`, `Config/`, `PRICING.csv` | `paywall.json` |
| Watch | `Watch/`, `WatchWidgets/` | `watch.json` |
| Widgets and intents | `Widgets/`, `Shared/Intents/`, `App/Intents/` | `widgets.json`, `intents.json`, `shortcuts.json` |
| Localisation (one per language family) | `Localization/<lang>/` only | |
| Store listings | `STORE/` | |
| QA and CI | `AppTests/`, `UITests/`, `.github/`, `scripts/ci.py`, `LANGUAGES.md` | |

## Contracts

All in `FactumCore`; the doc comments are the specification.

- Values: `Length`, `LengthRange`, `DayStamp` (day 0 is 1 January 2001), `CalendarContext`,
  `ActivityPeriod`, `ActivitySnapshot`.
- Content: `Comparison`, `Feat`, `ContentCatalog`.
- Engine: `ComparisonEvaluating`, `ComparisonDealing` (`DealRequest`, `DeckHistory`),
  `RecapAssembling` (`RecapRequest` to `Recap`), `FeatMatching`.
- Run (implement in FactumRun): `ChainBuilding`, `DistanceFiltering`, `RunTracking`,
  `FeatureGating`, `NotificationDeciding`.
- System (implement in FactumSystem): `HealthDataSource`, `LocationSource`,
  `StepDistanceSource`, `WorkoutRecording`, `EntitlementSource`; `FactumStore` (SwiftData).
- Shared with widgets: `SharedStore` (app group `group.app.factum.shared`), `TodaySummary`.
- Fakes: `ExampleData`, `ExampleCatalog`, `FakeHealthDataSource`, `UnavailableHealthDataSource`,
  `SimulatedLocationSource`, `SimulatedRoute`, `InMemoryFactumStore`, `FakeEntitlementSource`.

`Shared/Code/AppEnvironment.swift` picks the implementations. Today only demo mode has data: the
non demo branches use "unavailable" fakes until the system adapter role wires in the real ones.

### Content JSON

`comparisons.json` is `[Comparison]`, `feats.json` is `[Feat]`, `content-version.json` is
`{"version": n}`. Lengths are integers in millimetres. `lines` is keyed by
`exact, almost, multiple, almost_multiple, more, more_multiple, about`. Every non optional
property must be present. `FactumCoreTests.ModelTests.decodesTheBundledRowShape` is the example.
While `comparisons.json` is empty the app falls back to `ExampleCatalog`.

Engine tests can read the CSVs in `brief/data/` with a path built from `#filePath`.

## Strings

```
Localization/en/<area>.json     {"key": {"en": "...", "comment": "...", "plural": {...}}}
Localization/<lang>/<area>.json {"key": "..."}
python3 scripts/build_strings.py [--check] [--require fr,de] [--verbose]
```

The script's header describes plurals, staleness and the special `shortcuts.json` and
`permissions.json`. The comment tells a translator where the text appears, what it means, what
each placeholder is, the rough maximum length and the tone.

In Swift, the same in package code, app, watch and widgets (lookups use `Bundle.main`):

```swift
Text(L10n.string("tab.today"))
Text(L10n.string("run.remaining", distanceText, featName))   // "%1$@ to %2$@"
TextKey("go.flights", [.int(3)]).resolved()                  // returned by pure logic
```

- Semantic keys only, one key per whole sentence. Never join pieces.
- `Text("some.key")` is fine for text without arguments. Never `Text("some.key \(value)")`.
- The script fails if a literal key used in Swift is missing from `Localization/en`.
- Permission texts are repeated in `project.yml` and Siri phrases in
  `App/Intents/FactumShortcuts.swift`; the script fails if they drift.
- Numbers, dates and distances come from system formatters.
- Widgets, complications and intents resolve the same catalog.

### Counted sentences

Key `cmp.<id>.<form>.<voice>` (`ComparisonKeys`). With a count above one:

```json
"cmp.colosseum_lap.almost_multiple.you": {
  "en": "You almost circled the Colosseum %2$@.",
  "comment": "... %1$lld is the count, %2$@ the count phrase such as 'ten times' ...",
  "plural": {"arg": 1, "selectorOnly": true,
             "one": "You almost circled the Colosseum %2$@.",
             "other": "You almost circled the Colosseum %2$@."}
}
```

Code passes `[.int(count), .string(countPhrase)]`. The count phrase follows the brief's rules
("twice", words up to ten in English, digits in Japanese, and so on).

## Launch arguments

`-factum.demo`, `-factum.simulatedRun`, `-factum.timeScale N`, `-factum.skipOnboarding`,
`-factum.reset`, `-factum.pro`, `-factum.seed N`, `-factum.today YYYY-MM-DD` (`LaunchOptions`).
The simulated run is 5.36 km at 6:00 per km and passes `ExampleData.chainFeats` up to the 5.3 km
one.

UI tests rely on these identifiers: `today.distance`, `today.exampleLabel`, `today.empty`,
`go.start`, `collection.empty`. Keep them or update `UITests/` with them.

## Build

```
python3 scripts/build_strings.py && xcodegen generate        # macOS
swift test --package-path FactumKit                          # macOS or Linux
```

`.github/workflows/build.yml` builds the iPhone app (with watch app and widgets), the watch app,
runs package, app and UI tests, and uploads the project, screenshots and logs.
