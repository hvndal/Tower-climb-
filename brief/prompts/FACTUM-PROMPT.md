ultracode

# Build Factum start to finish: a native iPhone and Apple Watch app in 20 store languages and regions

You are the lead engineer and design owner. Build a working, tested first version of Factum from this brief. Orchestrate it with workflows as described in section 14. This folder holds everything you need:

- `design/onboarding.png` (use version C, the teal runner), `design/you-did-it.png` and `design/so-close.png` (the live run): the look to build. **These three images are the design authority.** If this text and the images disagree about looks, the images win.
- `design/source/*.html`: the exact gradients, sizes and positions behind those images, drawn on a 393 x 852 pt screen
- `photos/`: starter photos and their sources
- `fonts/`: Archivo (SIL Open Font License)
- `data/checked-facts.csv`: 431 researched facts with sources
- `data/store-listings.csv`: 20 draft App Store listings with local keywords

Look at all three images before you write any code.

## 1. The product

Factum tells you which real-world feat your activity matched today. You climbed 16 flights of stairs, so: **"You did a Colosseum."**

Pitch: "You did something great today. See what."

- **Today** is the heart. It works by itself from Apple Health, with nothing to start.
- **Go** is a run or walk you start on purpose. GPS makes it live: you are always so close to the next feat, you hit it, and the next one appears.
- **Collection** holds every feat you have matched.

It is a Health & Fitness app for people who run, walk and track. It should be fun to open, and it is not a game.

**Never add:** streaks, points, levels, fake countdown offers, leaderboards, badges, guilt or "you missed a day" messages, calories, weight, readiness or health scores, "you vs. the world record", ads, third-party analytics, accounts, or a server.

A quiet day gets a small, warm feat (for example, the whole Apollo 11 moonwalk was about 1 km on foot). A day with no data gets a calm empty state. Neither ever reads as failure.

## 2. Platform

- Xcode 27.3 or the newest stable release, its iOS 27 and watchOS 27 SDKs, Swift 6 language mode with strict concurrency.
- Minimum deployment: iOS 26 and watchOS 26, so Liquid Glass and iPhone workout sessions are always available. Gate anything newer with `#available`.
- SwiftUI and Observation. SwiftData for the collection. Swift Testing for logic, XCUITest for flows.
- Apple frameworks only. No third-party packages.
- This needs a Mac with Xcode. First run `xcodebuild -version` and list the simulators. If Xcode is missing, stop and tell me.
- Check Apple's current documentation for every API you are not certain of. Never guess a signature.

Modules, as local Swift packages where that helps:
`FactumCore` (metrics, matching, models), `FactumContent` (feats and copy), `FactumDesign` (tokens, components, shaders), the iPhone app, the Watch app, widgets, and intents.

## 3. Design: one film, every screen

Every screen must look like a frame from the same film as the reference images.

**The recipe**
1. One full-bleed cinematic photo, graded dark, with low-key light and a teal-blue shadow.
2. A fade to ink at the bottom, where the text sits.
3. Heavy, wide white type, left-aligned.
4. One lime accent.
5. One idea per screen.

**It must feel like iOS, not like a poster.** The images set the mood, composition and color. Apple's own components set the behaviour. Where a mockup control is only an approximation, use the real one:

- A real `TabView` with the system Liquid Glass tab bar: Today, Collection, and **Go** as the prominent tab (`TabRole.prominent`, iOS 27). On iOS 26, use a glass Go button beside the bar. Let the bar shrink on scroll.
- During a run, the tab bar morphs into the live controls with `glassEffectID`. Other tabs show the run as a bottom accessory (`tabViewBottomAccessory`), like Now Playing in Music.
- System navigation, sheets with detents, menus, swipe back, context menus, share sheet, and zoom transitions from a Collection photo into its full screen.
- Settings is a standard grouped `Form`. Permissions, subscription management and location use the system screens.
- SF Symbols for every icon. **SF Pro for all small text, buttons and controls. Archivo only for hero numbers, headlines and the wordmark.**
- System status bar visible, safe areas respected, edge-to-edge photos under the glass so it has something to refract.
- If a custom control and a system control would do the same job, use the system one.

**Color tokens**

| Token | Value | Use |
|---|---|---|
| `ink` | `#050E14` | base background, bottom of every fade |
| `deepTeal` | `#07343A` | shadow tint, top fade |
| `lime` | `#C6FF3D` | the one accent |
| `textPrimary` | `#FFFFFF` | headlines, numbers |
| `textSecondary` | white at 82% | small details |

**Lime rule:** at most one lime text element and one lime button on a screen. During the reveal, lime is the feat's name. At rest, lime is the Go button. Text on lime is `#0B0B10`. Variety comes from the photos, never from new interface colors.

**Type:** Archivo variable, using its width and weight axes. Match these to the reference images:

| Role | Size | Weight | Width |
|---|---|---|---|
| Hero number | 250 pt, scales to fit | 900 | 100 |
| Reveal headline | 50 pt | 880 | 112 |
| Resting headline | 45 pt | 880 | 112 |
| Button | 17 to 18 pt, SF Pro | semibold | system |
| Detail | 17 to 19 pt, SF Pro | medium | system |

Headlines have tight tracking (about -3%) and line height near 1. Live numbers use tabular figures if the font supports them; otherwise give digits a fixed width. Use the system font for scripts Archivo lacks, such as Japanese, at the heaviest matching weight.

**Layout:** 28 pt text margins, 24 pt button margins, 60 pt tall primary buttons, continuous corners. Every photo needs a focal point so that faces and landmarks never sit under text or the Dynamic Island.

**Liquid Glass**
- Only on the floating layer: the Today / Collection / Go bar, secondary buttons, sheet controls and in-run controls.
- Never on photos, headlines, lists or cards.
- Use the native `glassEffect(_:in:)`, `GlassEffectContainer`, `glassEffectID` and glass button styles. Do not fake glass with blurs.
- Prefer the clear variant over photos when text stays legible, and regular where it does not.
- The Go button stays solid lime inside the glass bar, and morphs into the live-run controls.

**Copy:** short, warm, dry. Sentence case. No exclamation marks and no hype. "You did a Colosseum." is the whole headline.

## 4. Screens

**Onboarding**
1. Welcome: matches version C of the image. "Factum" top left, "You did something great today. **See what.**" and a lime "Connect Apple Health" button. The mockup's second button says "I already have an account". Factum has no accounts, so make it **"Not now"**, which opens the app with a clearly labelled example day.
2. The system Health permission. Ask only for the types you use.
3. The first reveal, straight away, from today's data. If today is empty, use the best recent day and say which day it was.

Ask for notifications only after the first reveal, and for location only the first time someone taps Go.

**Today and the reveal** (`design/you-did-it.png`). It plays the first time you open a new match, one thing at a time:
1. **The number:** nearly black, the landmark barely visible, "16", "flights of stairs today".
2. **The reveal:** the photo lights up. "You did a **Colosseum.**"
3. **It rests:** the headline turns white, "16 flights, 48 metres" appears, and the glass bar rises.

About 4 seconds in all. A tap skips ahead. Afterwards Today opens directly at rest. Pull down to replay. Swipe up for the story: one or two sentences, the source, and the truth label.

**Go: "so close"** (`design/so-close.png`). This is the most fun part of the app. Give it the same care as the reveal.

A run is a chain of feats passed by distance, each with its own photo. For example:

| Distance | Feat |
|---|---|
| 1.0 km | the Apollo 11 moonwalk |
| 1.9 km | the Champs-Élysées |
| 2.74 km | the Golden Gate Bridge |
| 3.4 km | York's city walls |
| 5.3 km | a zoo elephant's average day |
| 6.34 km | the Corinth Canal |

1. **Start:** full-bleed runner photo, outdoor run or walk, one lime Start button. "Just go" is the default; picking a target feat is optional.
2. **Cruising:** one huge number, the distance run. Below it, small: "Next: Golden Gate Bridge, 1.2 km". A thin lime line fills towards it.
3. **So close:** in the last 300 m the huge number flips to a countdown: "240 m to the **Golden Gate Bridge**". The runner photo's speed blur builds and the next landmark starts to show through the dark.
4. **Hit:** the photo lights up with the reveal shader, a firm haptic, and "You just ran the **Golden Gate Bridge.**" for about 4 seconds. Then "Next: York's city walls, 660 m", and back to cruising. The runner never has to touch anything.
5. **Finish:** hold to end. The route on a dark map with every feat pinned where it was hit, and "One run. Five feats."

Rules:
- Keep hits roughly 0.5 to 1.5 km apart on short runs and further apart on long ones. Build a different chain each time, so the same route never feels the same twice.
- Someone can always see what is next, and stopping early is fine. Say what they hit, never what they missed. "So close" is a tease while running, never a regret afterwards.
- A hit during a run needs 100% of the distance, using filtered distance so GPS jitter cannot trigger it early. Each feat hits once. Pausing freezes the countdown.
- Optional spoken lines, off by default: "300 metres to the Golden Gate Bridge." They duck music and work with the screen locked.
- The same chain runs on the Watch (big countdown, wrist tap on a hit) and in the Live Activity and Dynamic Island ("240 m to Golden Gate").
- Everything must be readable at arm's length in sunlight. Time, pace and distance stay in the glass bar with Pause.
- When the screen shows a lime feat name and progress line, Pause is white, so lime still means one thing: the next feat.
- Without GPS, the chain still works from step-based distance, only without the map.

**Route map:** dark, muted MapKit map, white route line, white pins, and lime for the last feat. It appears after the run and is optional during it.

**Collection:** a calm vertical set of full-width photo frames, newest first, each with its feat name and date. Filter by kind. No locked items, no completion percentage.

**Settings:** units, Health and location status with links to the system settings, notification time, which kinds of feats to include, photo and fact sources, privacy, delete all my data.

**Share card:** the resting screen without controls, rendered as an image. It never includes a route, heart rate or location.

## 5. GPS, only when needed

- Location is off by default. It runs only from tapping Go to ending an outdoor run or walk. Indoor sessions and the automatic Today mode never touch it.
- Request **When In Use** permission only, never Always. If someone declines, Go still works with steps and distance from Health and motion data, without a map.
- iPhone session: `HKWorkoutSession` with `HKLiveWorkoutBuilder`. Location: `CLLocationUpdate.liveUpdates(.fitness)`. Hold a `CLBackgroundActivitySession` while running and add the location and workout background modes that Apple's documentation requires.
- Drop invalid, stale and wildly inaccurate points, and impossible jumps. Pause sensibly when stationary. Handle precise location being off.
- Save the route with `HKWorkoutRouteBuilder`, attached to the workout.
- When a paired Apple Watch records the session, the Watch is the recorder. Never double count: use HealthKit statistics queries, which merge sources.
- Recover an active session after a crash or relaunch.
- Location stops the moment the run ends. Prove it with a test.
- Routes stay in HealthKit on the device. They are never uploaded, never written to iCloud, and never put on a share card.

## 6. Matching

Metrics for version one: steps, walking and running distance, flights climbed, cycling distance, swimming distance, wheelchair pushes and distance.

- One flight is about 3.05 m.
- A daily, weekly or monthly match requires at least 98% of the feat's value. Never claim a feat someone did not reach.
- Prefer the closest feat below the day's value, then the least recently shown, then variety of kind. Do not repeat a feat within 60 days while a good alternative exists.
- Longer windows (week, month) unlock big feats. Always say the window: "108 flights this month".
- Respect wheelchair users throughout: "pushes", never "steps".
- Pure functions, no clock or HealthKit inside, deterministic for a given input and history.

These must pass as tests:

| Input | Result |
|---|---|
| 16 flights in a day | Colosseum (about 48.5 m) |
| 5.3 km in a day | a zoo elephant's average day |
| 108 flights in a month | Eiffel Tower (330 m) |
| 42.2 km in a week | a marathon (42.195 km) |
| 1.0 km in a day | the Apollo 11 moonwalk (about 1 km) |
| live run passing 2.44 km | 300 m countdown to the Golden Gate Bridge begins |
| live run passing 2.74 km | one Golden Gate hit, then York's city walls next |
| 0 or no data | calm empty state, no feat |

## 7. Content

Build a versioned JSON catalogue of about 150 feats from `data/checked-facts.csv`.

- Use only rows marked `confirmed` or `corrected`, and only the wording in the "use this wording" column. Draw from `landmarks-nature`, `history-myth`, `athletes-races` and `science`, plus the real feats in `localization`.
- Every store region needs at least three feats that feel like home (Hakone Ekiden legs for Japan, Seoul's city wall for South Korea, Cologne Cathedral's 533 steps for Germany, São Silvestre for Brazil). They rank a little higher there and appear everywhere else too. List regions with gaps, such as the Nordics, in `CONTENT-GAPS.md`; research and source any additions with two sources each.
- Each feat has: id, name, headline, short story, metric, value, unit, window, kind, truth label (**Recorded**, **Disputed** or **Legend**), source URL, region, photo id, focal point.
- Mix monuments, races, history, myths, animals and everyday jobs. Do not let it become only history.
- The runner from Marathon to Athens is a Legend. Thermopylae was a battle, not a run.
- No jokes about sacred places. Do not present climbing Uluru as a goal; climbing is closed.
- Do not use living athletes' names or likenesses in version one. Put any such row in `needs-legal-review.json`, which does not ship.
- On-device Foundation Models may only rephrase a checked fact, and only as an optional extra. They never create facts or numbers. The app must be complete without them.

**Photos:** only `photos/` exists so far. For feats without one, use a graded dark ink-and-teal gradient with the headline, which must still look intentional. Generate `PHOTO-LIST.md` with the feat, the shot needed and search terms. Never draw illustrations, and never use AI-generated pictures of real places.

## 8. Shaders

Metal shaders through SwiftUI's `colorEffect`, `distortionEffect` and `layerEffect`. Four, each with a job:

1. **Reveal light:** the photo goes from nearly black to lit. Highlights catch first, then midtones, as a soft diagonal sweep, like dawn hitting stone. This is the signature moment, so spend your time here.
2. **Film grade:** pulls any photo into the same look (teal shadows, controlled highlights, lower saturation), so every feat belongs to the same film.
3. **Grain:** very fine, slow and barely visible.
4. **Speed blur:** a gentle directional blur on the live-run photo that follows pace. The numbers always stay sharp.

Each has a static fallback. Precompute the film grade per photo where possible, so scrolling stays smooth. These modifiers are not available on watchOS, so the Watch uses pre-rendered images. Under Low Power Mode, turn off grain and speed blur.

## 9. Motion, haptics, accessibility

- Calm and slow, never bouncy. Ease-out reveals, gentle springs on controls. No confetti.
- Items fade and rise 16 pt over 380 ms with a 50 ms stagger. Loading states use quiet skeletons in the final layout, with no layout shift.
- One soft haptic when the light hits, one firm one on Start and End.
- **Reduce Motion:** plain 200 ms fades, no grain, no speed blur. **Reduce Transparency:** solid ink-teal bars. **Increase Contrast** and the user's own Liquid Glass setting must all work.
- Full VoiceOver, including the reveal as one sentence: "16 flights of stairs today. You did a Colosseum."
- Dynamic Type to the accessibility sizes without clipping; the hero number may shrink to fit.
- Body text at 4.5:1 contrast or better over any photo. Touch targets of 44 pt or more.

## 10. Around the system

- **Apple Watch app:** today's feat, Go with its own workout session and GPS, and a complication.
- **Widgets:** small, medium, Lock Screen and Smart Stack, showing today's feat. Plan for 40 to 70 refreshes a day. They must survive tinted and clear Home Screens.
- **Live Activity** for Go: distance, time, and the countdown to the next feat. No route or location.
- **Siri and Shortcuts** through App Intents: "What did I do today in Factum", "Start a run in Factum". Phrases must include the app name. Do not depend on developer-preview Siri features.
- **Notifications:** at most one a day, only when there is a match, at a time the user picks. Hide the numbers on the Lock Screen by default.
- **HealthKit limits:** data may be unreadable while the phone is locked, and background step delivery is at most hourly. Design for it: refresh on open, never promise live totals. Apps cannot tell that read access was refused, so never accuse the user of refusing.

## 11. Privacy and App Store rules

- Everything stays on the device. No personal health data in iCloud, logs or crash text. Add the privacy manifest and honest permission texts.
- Do not submit, upload or publish anything.

Languages and store listings are in section 12. Pricing is in section 13.

## 12. Languages and App Store search

App Store search is the only growth channel, so treat this as a core feature, not a final chore.

**In the app.** Fully localize all text for: English (US, UK, Canada, Australia), Japanese, Korean, German, French (France, Canada), Italian, Spanish (Spain, Mexico/Latin America), Portuguese (Brazil, Portugal), Dutch, Swedish, Norwegian, Danish, Finnish, Traditional Chinese. Skip Hindi and other Indian languages; India sees the U.K. English listing, because Apple offers no separate English (India) one.

- String catalogues from the first commit. No hard-coded text.
- **Write, don't translate.** "You did a Colosseum" is a joke about grammar and dies when translated word for word. In each language, find the short, dry line a funny local friend would say. Agree on that pattern first, then write the rest around it.
- Every feat has its own complete headline per language. Never glue sentences from parts: articles, gender, cases, counters and particles differ.
- Real variants: Mexican Spanish is not Spain's with a flag, and the same goes for Brazilian and European Portuguese, and Canadian and European French. Choose formal or informal address per market, write the choice down, and keep it.
- Miles in the US and UK, kilometres elsewhere, following the user's settings. Use system formatters for numbers, dates and distances.
- Localize Siri phrases, widgets, Live Activity, notifications, permission texts, spoken countdowns, the paywall and accessibility labels too.
- Headlines must fit without clipping in German and Finnish, and break lines naturally in Japanese, Korean and Chinese. Use the heaviest system font there.

**Store listings.** Draft starting points, also in `data/store-listings.csv`:

| Listing | Reaches | Name | Subtitle | Starter keywords |
|---|---|---|---|---|
| `en-US` | US | Factum: Run & Step Tracker | Pedometer, stairs & GPS walks | counter,running,walking,distance,miles,jogging,landmark,marathon,floors,route,widget,fitness,mile |
| `en-GB` | UK, India, South Africa; also the default in Norway, Denmark, Finland, Belgium | Factum: Step Counter & Runs | Pedometer, walks & GPS routes | tracker,running,walking,distance,miles,jogging,stairs,landmark,marathon,fitness,hike,stroll,floors |
| `en-CA` | Canada | Factum: Pedometer & Run GPS | Step counter, walks & stairs | tracker,running,walking,kilometres,distance,jogging,hike,marathon,trail,landmark,route,floors |
| `en-AU` | Australia | Factum: Step Counter & Run | Pedometer, GPS walks & stairs | tracker,running,walking,kilometres,bushwalk,distance,jogging,hike,marathon,fun run,landmark |
| `ja` | Japan | Factum: 歩数計・ランニング | 万歩計とGPSで今日の偉業がわかる | ウォーキング,ジョギング,マラソン,散歩記録,歩数カウント,距離計測,階段,ウィジェット,運動記録,歩くアプリ,走る,名所,世界遺産,健康 |
| `ko` | South Korea | Factum: 만보기 & 러닝 | 걸음수, 계단, GPS 달리기 기록 | 걷기,산책,조깅,거리측정,마라톤,운동기록,워킹,만보걷기,층수,위젯,건강,걷기앱,러닝앱,랜드마크,세계유산 |
| `de` | Germany, Austria, Switzerland | Factum: Schrittzähler & Lauf | Joggen, Gehen, Treppen & GPS | pedometer,schritte,laufen,spazieren,wandern,strecke,distanz,kilometer,stockwerke,marathon,tracker |
| `fr-FR` | France, Belgium, Switzerland | Factum: Podomètre & Course | Compteur de pas, marche et GPS | running,courir,marcher,jogging,distance,escalier,étages,randonnée,marathon,kilomètres,parcours |
| `fr-CA` | Canada | Factum: Podomètre et course | Compteur de pas, marche, GPS | jogging,courir,marcher,distance,escaliers,étages,sentier,plein air,marathon,kilomètres,trajet |
| `it` | Italy, Switzerland | Factum: Contapassi e Corsa | Pedometro, camminata e GPS | camminare,correre,running,passi,distanza,scale,piani,maratona,chilometri,percorso,passeggiata |
| `es-ES` | Spain | Factum: Podómetro y Correr | Contador de pasos, GPS y rutas | andar,caminar,running,carrera,distancia,escaleras,plantas,maratón,kilómetros,paseo,senderismo |
| `es-MX` | Mexico, Latin America; also shown in the US | Factum: Contador de Pasos | Podómetro, correr y caminar | caminata,trotar,gps,distancia,escaleras,pisos,maratón,kilómetros,ruta,carrera,corredor,cuentapasos |
| `pt-BR` | Brazil | Factum: Contador de Passos | Pedômetro, corrida e caminhada | caminhar,correr,gps,distância,escada,andares,maratona,quilômetros,percurso,trilha,esteira,rua |
| `pt-PT` | Portugal | Factum: Podómetro e Corrida | Contador de passos e caminhada | correr,caminhar,andar,gps,distância,escadas,pisos,maratona,quilómetros,percurso,trilho,passeio |
| `nl` | Netherlands, Belgium | Factum: Stappenteller & Run | Hardlopen, wandelen en GPS | stappen,lopen,rennen,joggen,afstand,trappen,verdiepingen,marathon,kilometers,route,pedometer |
| `sv` | Sweden | Factum: Stegräknare & Löpning | Promenad, trappor och GPS | steg,löpa,springa,jogga,distans,våningar,maraton,kilometer,rutt,vandring,pedometer,motion |
| `no` | Norway | Factum: Skritteller og løping | Gåtur, trapper og GPS | skritt,løpe,gange,jogge,distanse,etasjer,maraton,kilometer,rute,fottur,pedometer,trening |
| `da` | Denmark | Factum: Skridttæller og løb | Gåtur, trapper og GPS | skridt,løbe,gang,jogge,distance,etager,marathon,kilometer,rute,vandring,pedometer,motion |
| `fi` | Finland | Factum: Askelmittari ja juoksu | Kävely, portaat ja GPS-lenkit | askeleet,juosta,kävellä,hölkkä,matka,kerrokset,maraton,kilometri,reitti,vaellus,liikunta |
| `zh-Hant` | Taiwan, Hong Kong | Factum: 計步器與跑步 | 走路、爬樓梯、GPS 路線紀錄 | 步數紀錄,散步,健走,慢跑,距離,馬拉松,里程,運動紀錄,萬步,健行,樓層,地標,世界遺產,健康,小工具 |
Apple's rules: name and subtitle up to 30 characters each. Keywords are separated by commas with no spaces. Apple's own pages disagree on the keyword limit (100 characters on one, 100 bytes on another) and one says each keyword needs more than two characters. Check the current rule first. For Japanese, Korean and Chinese, prepare a 100-character set and a 100-byte set, and put the best words first.

For each of the 20 listings:
1. Research that country's own store: look at the real top results for its main searches, and use the words local apps and people use. Several markets differ in useful ways. For example, in Norway, Denmark and Finland most leading step counters still show English names, so a native-language name stands out.
2. Improve the draft. Pack in distinct, relevant search words: no word repeated between name, subtitle and keywords, no plural duplicates, no "app", no filler, and no competitor, celebrity or race trademark names.
3. Put the strongest search term in the name, the second strongest in the subtitle. It must still read naturally to a local.
4. US, UK, Canadian and Australian English must each differ, using local words (stroll, kilometres, bushwalk).
5. Write promotional text, a description whose first two lines sell, and six screenshot captions. Lead with "You did a Colosseum" and "240 m to the Golden Gate Bridge" in the local voice, using a landmark that lands there.
6. Generate localized screenshots from the real app with UI tests.

Never invent search volumes or rankings. Mark each keyword as *seen in store results* or *judgement*. Write a validator script that fails on length, duplicates or banned words, and run it. Deliver `STORE/<locale>.md` for all 20, `STORE/keywords.csv`, and `STORE/ASO-PLAN.md` with what to measure and change after 2, 4 and 8 weeks, using App Store Connect data and Apple's product page tests. Mark every non-English text as needing a native speaker before release.

## 13. Pricing: Factum Pro

One subscription group, three plans, StoreKit 2:

| Plan | US price | Per month | Compared with monthly |
|---|---|---|---|
| Monthly | $5.99 | $5.99 | |
| 6 months | $19.99 | $3.33 | 44% less |
| **Yearly (preselected, "Best value")** | **$29.99** | **$2.50** | **58% less** |

Yearly is the obvious winner: two 6-month plans cost $39.98. Only yearly has a 7-day free trial.

**Lower prices by region.** Set these per storefront, at the nearest natural local price point:

| Group | Markets | Compared with US | Yearly, about |
|---|---|---|---|
| Full price | US, Canada, UK, Australia, Japan, South Korea, Germany, Austria, Switzerland, France, Netherlands, Belgium, Nordics, Italy, Spain, Taiwan, Hong Kong | Apple's equivalent, rounded to a natural local price | $29.99 |
| 30% lower | Portugal, Poland, Czechia, Greece, Chile, Uruguay | -30% | $20.99 |
| 50% lower | Brazil, Mexico, Colombia, Peru, Argentina, Türkiye, India, Indonesia, Philippines, Vietnam, South Africa, Egypt | -50% | $14.99 |

Keep the same shape everywhere: yearly always costs clearly less than two 6-month plans. Put every storefront and price in `PRICING.csv` for me to enter by hand. Never call a regional price a "discount" in the app.

**Free forever:** today's feat and its reveal, GPS runs with the live countdown, the route, the last 30 days of Collection, one widget. This part must be good enough to earn five-star reviews, because ratings help search.

**Pro:** the full Collection history, week, month and year feats, choosing a target feat and themed runs, spoken countdowns, the full Watch app with complications, all widgets, and extra share card styles.

**Paywall:** one screen in the film style, with a system glass close button visible at once. Show it after someone's third reveal or when they tap a Pro feature, never before their first reveal and never during a run. Rules:
- The full amount charged is the most prominent price; the monthly equivalent is smaller. Work out percentages from the live store prices, never hard-coded.
- State trial length, renewal and price plainly in every language. Include Restore Purchases, Terms, Privacy and Manage Subscription.
- A reminder two days before the trial ends, if notifications are allowed.
- No fake timers, no guilt on closing, and never use someone's health data to sell to them.
- If Pro ends, nobody loses data: older items are hidden, not deleted, and Health export still works.

Test purchase, trial, renewal, expiry, refund, billing grace period, plan change, restore and offline with a StoreKit configuration file covering US, Japanese and Brazilian prices.

## 14. How to run this with ultracode

Keep quality high by giving each agent one clear area and checking its work.

1. **Plan (you alone).** View the images, read the CSV header and samples, check the toolchain. Write `PLAN.md` with decisions, file ownership and risks. Then continue without waiting for me, unless something here is impossible.
2. **Foundation (you alone).** Project, targets, packages, design tokens, shared models and protocols, HealthKit and location fakes, build and test scripts. It must build before anyone else starts.
3. **One perfect slice.** Onboarding, the 16-flight Colosseum reveal, and one simulated run through the Golden Gate countdown and hit, with the shaders. Take simulator screenshots and compare them with the reference images side by side. Repeat until they match. Nothing else starts before this does, because every other screen copies it.
4. **Parallel work,** each agent in its own files or worktree: matching and content; Go and GPS; Collection, Settings and sharing; Watch; widgets, Live Activity and intents; Pro and paywall.
   Once the English text is final, localize: one agent per language family (English; Japanese, Korean and Chinese; German and Dutch; French and Italian; Spanish and Portuguese; Nordic), each doing both the app and the store listings. A second agent then reads each language cold, as a local would, and flags anything that sounds translated.
5. **Integration (you alone).** Merge one area at a time, building and testing after each.
6. **Fresh reviewers** who did not write the code, checking separately: design match, Swift concurrency and correctness, privacy and location, accessibility, native iOS feel, purchases, and fact accuracy against the CSV. Have a second agent confirm each finding, then fix the confirmed ones.

Commit after each phase with a clear message. Do not push or open a pull request unless I ask. The photos and fact file must not go into a public repository; if the repository is public, add them to `.gitignore` and tell me.

## 15. Done means

- The iPhone and Watch apps build with no warnings, and all tests pass. Show the real output.
- All 20 listings pass the validator, and no text is missing or clipped in any language. Include screenshots of Today, the live run and the paywall in German, Finnish and Japanese.
- The purchase tests pass, and every storefront has a price in `PRICING.csv`.
- Screenshots of every screen on a small and a large iPhone, at default and largest text sizes, plus Reduce Motion and Reduce Transparency, saved in `screenshots/`.
- Onboarding, the reveal and the live run look like the reference images.
- A simulated 5.3 km GPX run hits all five feats once each at the right distance, records a route, survives going to the background, and stops location at the end.
- The reveal and scrolling hold the display's frame rate on a real device, or are listed as untested.
- `DEVICE-TEST.md` lists what a simulator cannot prove: real GPS accuracy, battery use, haptics, Watch handoff and locked-phone behaviour.
- `BEFORE-LAUNCH.md` lists the open human tasks: trademark check on "Factum" (other apps use the name, including one in Health & Fitness), photo permissions (Italy may charge for commercial images of the Colosseum; the Eiffel Tower's night lighting is protected), removing the posters and shirt logo from the teal runner photo, native-speaker review of every language, enrolling in Apple's Small Business Program (15% commission instead of 30% for eligible developers), and entering prices.

Finish with a short summary: what works, what is untested, and what you need from me. If something failed or was skipped, say so plainly.
