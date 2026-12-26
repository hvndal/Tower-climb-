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
Shared/Code/App/   the app model: app and watch only
Shared/Code/Extension/  also compiled into both widget extensions (must be extension safe)
Shared/Intents/    app and iPhone widgets
Shared/Resources/  fonts, asset catalog, privacy manifest, Localizable.xcstrings (generated, committed)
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

`Shared/Code/App/AppServices.swift` picks the implementations: the `FactumSystem` adapters, or
fakes for `-factum.demo` and `-factum.simulatedRun`. Screens use only `AppModel`, below.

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

## App model

`Shared/Code/App/AppModel.swift`. One `@MainActor @Observable` object in the environment:
`@Environment(AppModel.self) private var model` (`AppEnvironment` is a typealias for it).
Read its properties, change things with its methods. Every `async` method loads the model first if
needed. Screens never touch HealthKit, the store or StoreKit themselves.

In app, watch and widgets `ComparisonResult` means ours (`Shared/Code/Extension/Names.swift`);
elsewhere write `FactumCore.ComparisonResult`, because Foundation has one too.

### State

```swift
var isReady: Bool                  // false until settings and entitlement are loaded
var isExample: Bool                // show the "Example day" label
var today: DayStamp;  var calendar: CalendarContext
var settings: UserSettings         // change with updateSettings
var usesWheelchair: Bool           // say "moved" and "pushed", never "steps"
var todayState: TodayState         // .loading .noData .tooLittle(s) .paused(s) .confirm(recap, s, metres:) .ready(recap, s)
                                   // .snapshot, .recap, .comparison
var revealPending: Bool            // play the reveal, then call markRevealed()
var healthAccessRequestNeeded: Bool
var notificationPermission: NotificationPermission
var collection: [CollectionEntry]; var lockedCollectionCount: Int; var runs: [RunRecord]
var entitlement: Entitlement;  var isPro: Bool;  var offers: [ProOffer]
var pendingAction: SharedStore.PendingAction?
let run: RunController;  let catalog: any ContentCatalog;  let photos: PhotoManifest?
```

### Lifecycle, Health, Today

```swift
func sceneChanged(active: Bool) async     // the root view calls this on every scene phase change
func refresh() async
func connectHealth() async -> Bool        // system sheet; leaves the example day
func showExampleDay() async               // "Not now"
func completeOnboarding() async
func loadToday() async                    // Today's .task and pull to refresh
func markRevealed() async                 // after the reveal or a tap to skip it
func firstRevealDay() async -> DayStamp?  // today, else the best of the last 7 days
func snapshot(for period: ActivityPeriod) async -> ActivitySnapshot?
func consumePendingAction() -> SharedStore.PendingAction?   // notification tap, intent
```

### Recaps and Collection

```swift
func recap(_ type: RecapType, containing day: DayStamp) async -> RecapOutcome
// .recap(Recap, hasUpdate:) .unavailable(RecapAvailability) .needsConfirmation(Recap, metres:)
// .paused .locked(ProFeature);  outcome.recap
func confirmBigNumber(_ type: RecapType, containing day: DayStamp) async -> RecapOutcome
func updatedRecap(_ stored: Recap) async -> Recap?
func pastRecaps() async -> [Recap]
static func period(_ type: RecapType, containing: DayStamp, calendar: CalendarContext) -> ActivityPeriod
func markRecapOpened(_ recap: Recap) async                  // the story was opened
func markSeen(_ card: RecapCardKind, in recap: Recap) async // each card as it appears
func markSeen(_ result: ComparisonResult, in recap: Recap) async  // ride or swim comparison
func sentence(for result: ComparisonResult, voice: LineVoice = .you) -> String?  // .me on shares
func featMatch(_ window: PeriodKind) async -> (feat: Feat, verdict: Verdict)?   // .month, .year (Pro)
func markSeen(_ feat: Feat, window: PeriodKind) async
func reloadCollection() async
func item(_ id: String) -> CatalogItem?                     // .comparison or .feat, .photoID
```

Recaps are provisional until their period ends, then stored once. A card is drawn from the deck
only by `loadToday` and `recap`, never in the background. `-factum.demo` deals the Colosseum.

### Run

```swift
func startRun(activity: RunActivity, targetFeatID: String? = nil) async   // target needs Pro
func runChain(activity: RunActivity, targetFeatID: String? = nil) async -> [ChainLink]  // preview

// model.run (RunController, FactumSystem)
var state: RunState?;  var route: [RoutePoint];  var finished: RunRecord?;  var isActive: Bool
var locationAuthorization: LocationAuthorization;  var isPreciseLocationOff: Bool
var isWorkoutRecording: Bool;  var eventCount: Int;  var lastEvent: RunEvent?   // haptics
func pause() async;  func resume() async
func end() async -> RunRecord?            // stops location, saves workout, run and Collection
func discard() async;  func dismissSummary()
```

`RunSummary(record:)` (FactumRun) makes the finish screen's pins. The model handles spoken
countdowns, the Live Activity and crash recovery; the screen handles haptics and animation.

### Settings, notifications, Pro

```swift
func updateSettings(_ change: (inout UserSettings) -> Void) async
var featKinds: [String]                   // for settings.excludedKinds
func deleteAllData() async
func requestNotificationPermission() async -> Bool          // after the first reveal
var location: any LocationSource          // await model.location.authorization()
func isAllowed(_ feature: ProFeature) -> Bool;  func isAllowed(window: PeriodKind) -> Bool
func isVisible(_ day: DayStamp) -> Bool
func shouldShowPaywall(_ trigger: PaywallTrigger) -> Bool
func loadOffers() async                   // fills offers: displayPrice, monthlyDisplayPrice, savingPercent, trialDays
func purchase(_ plan: ProPlan, using action: PurchaseAction) async -> PurchaseOutcome   // iOS
func purchase(_ plan: ProPlan) async -> PurchaseOutcome                                 // watchOS
func restorePurchases() async -> Bool
```

### Extension safe (widgets, complications, intents too)

```swift
TodayContent.load(shared: SharedStore = SharedStore()) // .summary (nil: empty state) .headline .distance
FactumFormat.distance(_ metres:, units:)  .countdown(_:units:spoken:)  .height(_:units:)
FactumFormat.count(_:)  .duration(_ seconds:)  .pace(secondsPerKilometre:units:) -> String?
FactumFormat.usesMiles(_ units:)
```

The app reloads widget timelines whenever the stored `TodaySummary` changes.

### Behaviour to know

- Health and recap data stay on the device: the SwiftData folder is excluded from backup, CloudKit
  is off, and run routes are files in that folder. The small `TodaySummary` in the app group
  defaults cannot be excluded from backup.
- The iPhone sends the Watch its settings and today's recap (`SyncPayload`); Collection and runs are
  not synced. The Watch schedules no notifications (the iPhone's are mirrored).
- Time zone travel is noticed only on days the app ran.

## Launch arguments

`-factum.demo`, `-factum.simulatedRun`, `-factum.timeScale N`, `-factum.skipOnboarding`,
`-factum.reset`, `-factum.pro`, `-factum.seed N`, `-factum.today YYYY-MM-DD` (`LaunchOptions`).
The simulated run is 5.36 km at 6:00 per km and passes `ExampleData.chainFeats` up to the 5.3 km
one.

Any `-factum.` argument also switches rating requests off (`ReviewPolicy.isSuppressed`).

## Links, ratings and promoted purchases

- `factum://today`, `go`, `recap` (`recap/week`, `recap/month`), `collection`, `pro`: parsed by
  `DeepLink` (FactumCore), routed by the root view once loaded and past onboarding.
- Views report a finished run, recap or share with `model.recordWin(_:)`; `ReviewPolicy` (FactumRun)
  decides, and only the root view calls `requestReview`. `AppStoreListing.appStoreID` is empty
  until App Store Connect assigns one; "Rate Factum" is hidden until then.
- `PurchaseIntent` is read by the app model; the root view buys through `model.purchase`.

UI tests rely on these identifiers: `today.distance`, `today.exampleLabel`, `today.empty`,
`go.start`, `collection.empty`. Keep them or update `UITests/` with them.

## Build

```
python3 scripts/build_strings.py && xcodegen generate        # macOS
swift test --package-path FactumKit                          # macOS or Linux
```

`.github/workflows/build.yml` builds the iPhone app (with watch app and widgets), the watch app,
runs package, app and UI tests, and uploads the project, screenshots and logs.
