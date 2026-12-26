# Factum: plan

Factum turns the day's steps and flights into real world comparisons, and counts down to
landmarks during a run. iPhone, Apple Watch, widgets. The briefs are in `brief/prompts/`.
Where they disagree: languages beats recap, recap beats base.

## Decisions

- One local Swift package, `FactumKit`. All logic that can be pure Swift is pure Swift, so it
  builds and tests on Linux and macOS. Apple framework code is guarded by `#if os(iOS)` or
  `#if os(iOS) || os(watchOS)`.
- Xcode project from `project.yml` (XcodeGen). Nothing generated is committed.
- Swift 6 language mode. iOS 26 and watchOS 26 minimum, built with Xcode 27.2. Anything newer is
  behind `#available`.
- No third party packages, server, accounts or analytics. Data stays on the device.
- Lengths are whole millimetres. A person's value rounds down. Flights are a range, 3.0 to 3.048 m.
- The engine and the run logic never read a clock or a locale: callers pass dates, calendar, seed.
- Metal shaders sit in their own iOS only target (`FactumShaders`) because watchOS has no Metal.
- Strings use semantic keys, one English file per feature area, merged by a script. A language
  ships only when complete.
- The iPhone lists `location` and `audio` background modes. `workout-processing` is a watchOS
  only value in Apple's table, so only the watch lists it.
- CI is the only Apple build. It reports compiler errors as annotations and in a log summary.

## Order of work

1. Foundation (this step): contracts, fakes, project, strings, CI.
2. In parallel: engine, run, content, design system, system adapters.
3. Features: Today and reveal, recap, Go, Collection and Settings, sharing, Pro, Watch, widgets.
4. Localisation by language family, each checked by a second pass. Store listings.
5. QA: screenshots, right to left on a small phone, the checklists the brief asks for.

## Risks

- No Mac here. SwiftUI, HealthKit and ActivityKit code is only syntax checked until CI runs.
- The `xcode-27` runner may lack the Metal toolchain or an iPhone 17 simulator. The workflow
  downloads the first and falls back to another iPhone for the second.
- Background location plus a workout session on iPhone can only be proven on a real device
  (`DEVICE-TEST.md`, to be written).
- App Store review: background audio is justified only if spoken countdowns ship.
- About 250 comparisons times 7 sentence forms times 2 voices is a large translation load. Most
  languages will stay out of the build until complete and natively reviewed.
- Count words and plural agreement differ by language; see "Counted sentences" in
  `ARCHITECTURE.md`.
- The StoreKit configuration file is hand written and not yet opened in Xcode.
