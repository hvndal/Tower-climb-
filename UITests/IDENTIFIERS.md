# Accessibility identifiers used by UITests

Screen builders: add `.accessibilityIdentifier("...")`. On a container (a whole screen or card)
use `.accessibilityElement(children: .contain)` first, or the identifier spreads to every child.

| Identifier | On |
|---|---|
| `tab.today`, `tab.collection`, `tab.go` | the three tabs (optional: tests fall back to the label) |
| `onboarding.connect`, `onboarding.notNow` | welcome buttons |
| `onboarding.continue`, `onboarding.notifications.skip` | any later onboarding button that moves on (only if it exists) |
| `today.reveal` | Today while the reveal plays, gone once it rests |
| `today.headline`, `today.distance`, `today.exampleLabel`, `today.empty` | Today at rest |
| `today.openDay`, `today.openWeek` | buttons that open "Your day" and "Your week" |
| `today.openMonth` | the calendar button that opens "Your month" (Pro, or once a paywall may show) |
| `recap.card.<RecapCardKind raw value>` | the card on screen (only that one), e.g. `recap.card.forComparison` |
| `recap.close`, `recap.share.card` | close, and `RecapCardShareButton` |
| `recap.name.skip` | "What should we call you?" skip |
| `share.share`, `share.all`, `share.myPhoto`, `share.save`, `share.edit` | `RecapShareBar` |
| `share.preview`, `share.edit.done` | the finished image in Edit, and the button that closes Edit |
| `go.start`, `go.distance` | start button, the huge number while running |
| `go.countdown` | exists only in the "so close" state |
| `go.hit` | exists only while a hit is celebrated (see below) |
| `go.pause`, `go.end` | controls; `go.end` (paused bar) is press and hold (tests press 3 s) |
| `go.summary`, `go.summary.done`, `go.summary.headline` | finish screen; the headline is "One run. Five feats." |
| `collection.empty`, `collection.item`, `collection.detail` | empty text, each photo frame, its full screen |
| `settings.open` | the button that opens Settings (on Today or Collection) |
| `settings.form`, `settings.pro` | the Settings form, the row that opens the paywall |
| `paywall.screen`, `paywall.close`, `paywall.plan.yearly`, `paywall.restore` | `PaywallView` |

Optional launch argument for the recap player: when `ProcessInfo.processInfo.arguments` contains
`-factum.holdStories`, cards do not advance by themselves. It makes the screenshots repeatable.

Go: keep `go.hit` up for about 4 seconds of wall time (`RunState.display` alone is timed by the
samples, which run 20 times faster in tests).

`-factum.demo` needs no permissions, so no system sheet appears in any test.
