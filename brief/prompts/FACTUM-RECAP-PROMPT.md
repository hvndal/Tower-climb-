ultracode

# Factum add-on: surprise comparisons, a daily and weekly recap, and sharing

Factum is already built from `FACTUM-PROMPT.md`. Add this on top of the existing code. If an earlier version of this add-on was already built, this file replaces it: keep what matches, change what does not, and list the differences in `RECAP-PLAN.md` first. Read that brief and the current project first, reuse what is there, and do not rebuild finished screens. Where this file and the first brief disagree, this file wins. Section 1 lists what changes.

What you have:

- `design/recap-daily.png`, `design/recap-weekly.png`, `design/recap-surprise.png`, `design/recap-share.png`: the look to build. **These are the design authority**, together with `design/onboarding.png`
- `design/source/recap.html`: exact sizes, gradients and positions on a 393 x 852 pt screen. Open it with `#daily`, `#weekly`, `#surprise` or `#share` at the end of the address
- `data/comparisons.csv`: 246 sourced comparisons, from laps of the Colosseum to the edge of space, the deepest whale dive, pizzas, snails, and local ones for Japan, Korea, Taiwan, Hong Kong, Europe, the Americas and Australia
- `data/local-lines.csv`: 90 of them in the local language, starting with Japanese
- `data/comparison-tests.csv`: 75 inputs with the exact verdict and sentence expected
- `data/shuffle-tests.csv`, `data/deck-tests.csv`, `data/selection-tests.csv`: the surprise deck, with exact expected results
- `data/recap-copy.csv`: starter lines in 20 languages and regions
- `photos/`: new photos, with sources

Look at all the images before you write code. The names and numbers in them are sample data.

## 1. What changes

1. **The headline.** "You did a Colosseum." is gone everywhere: app, widgets, Watch, Siri, notifications, screenshots, all languages. The new voice is specific and visual: **"You almost circled the Colosseum ten times."**
2. **Matching.** The old "at least 98%" rule is replaced by the engine in section 2 for day, week and month. Year keeps its own matching, with the new wording. Near misses are now welcome, as a joke and never as a failure.
   - `comparisons.csv` is the main source for the recaps. Keep existing feats that have a distance or height by converting them to the same columns. Where both cover the same landmark, this file's figures win.
   - Retire the old day, week and month matching tests and use `comparison-tests.csv`. The live-run tests stay.
   - Feats already in someone's Collection stay as they were. The 60-day no-repeat rule becomes 30 days for Your day and 8 weeks for Your week.
3. **The Today reveal becomes the daily recap.** Its first two cards are the reveal, so there is one signature moment, not two competing ones. Today still rests on the comparison afterwards.
4. **Share cards** are replaced by section 5.
5. **Nobody knows what comes next.** Comparisons are dealt from a hidden, shuffled deck (section 2). Space one day, a sumo ring the next.
6. **Your week moves from Pro to free.** Month and year feats stay Pro. Update the paywall text, the feature gates and the purchase tests.
7. **Live runs do not change.** A hit during a run still needs 100% of the distance.

Everything else stays: no streaks, points, badges, leaderboards, accounts, server, analytics or third-party packages.

## 2. The comparison engine

Pure functions in `FactumCore`: no clock, no HealthKit, same input, same result.

Each comparison has a smallest and largest published size (`min_m`, `max_m`), because sources disagree. The person's value is also a range for climbs: one flight counts as 3.0 to 3.048 m. For distance both ends are equal. **A sentence may only appear if it is true at both ends.**

`least` and `most` are the lowest and highest the person can have done. `min` and `max` are the landmark's. For a whole number N of the landmark:

| Verdict | Rule |
|---|---|
| **almost N** | `most < N x min`, and `least >= 0.9 x N x max`, and `N x max - least <= max / 2` |
| **N times** | `least >= N x max`, and `most <= 1.05 x N x min` |
| **more than N** | `least > N x max`, and `most < (N + 0.5) x min` |
| **about** | N is 1, `least >= 0.95 x max`, `most <= 1.05 x min`, and the row has a `line_about` (heights only) |
| **none** | choose another landmark |

- Test N from 1 to 12. For each N, test the rows from top to bottom, and take the first that fits.
- Rows whose `use` is `multiples` skip that search: N is `least / max` rounded down, and the verdict is always "N times". Below 2 or above 99,999 the verdict is none. So 400 m is exactly 50 leaps, not 48. Format large counts for the person's language.
- `use` = `band` (jets, cirrus clouds, the Space Station: things that sit in a height range). "almost" when `most < min` and `least >= 0.9 x min`. "N times" with N = 1 when the value is inside the range. Otherwise none.
- `use` = `reach` (the edge of space): "almost" the same way. "N times" with N = 1 when `least >= max` and `most < 2 x min`. Otherwise none.
- `use` = `no multiples`: only N = 1.
- Compare in whole millimetres. Round the person's value **down**, so nobody is told they passed something half a millimetre early. Floating-point ratios wrongly say "almost" when someone lands exactly on the target.
- **Never say "almost" once the target may have been passed.** Never print the missing distance, never say "one more" or "just 200 m to go".
- **The sentence** comes from the matching column: `line_almost`, `line_exact`, `line_more`, `line_about` for one, and `line_almost_multiple`, `line_multiple`, `line_more_multiple` above one. An empty column means the verdict is not used for that row.
- For two, replace the whole phrase "{n} times" with "twice"; where {n} counts a thing, it becomes "two" ("You covered two marathons"). Three to ten are words, above ten are digits. That is for English. Japanese always uses digits (3周分). German writes one word up to twelve (zweimal, zehnmal), then 13-mal, so "{n}-mal" in the file needs both forms. Korean uses native numbers up to ten with a space (두 바퀴, 세 번), and no space after digits (11바퀴), so "{n}바퀴" needs both forms. Chinese uses 兩, not 二, before a measure word. Portuguese needs "duas" with feminine nouns. Follow `recap-copy.csv` for the rest.
- When the line says "about" and the count is above 999, print two significant figures: 14,857 pizzas become "about 15,000". Keep the exact count in the stored result.
- **Card headlines** may use a shorter line with the same verdict, such as "That's almost a marathon." or "You topped the Golden Gate." Write these as whole stored lines too, never assembled. The sentences in the test file are the defaults.
- `window`: `day` rows appear only in Your day, `week` rows only in Your week, `both` in either. Month feats (Pro) use `both` and `week` rows. In a month, almost everyone passes the edge of space.
- `share_ok` = no (Salt March, Selma, Titanic): respectful tone, no jokes. They never appear in a recap or on a share card, only in the Collection and as themed runs.
- Wheelchair mode: the value is the wheelchair distance, compared with rows whose metric is `wheelchair distance` **and** `distance` rows with `wheelchair_ok` = yes. Rows with `wheelchair_ok` = no are never shown.
- `as_of`: show the date in the detail text. Those figures can change.
- Swimming, cycling and wheelchair rows appear only when Health has that data.

- Some rows can never reach "N times", because their published sizes differ by more than 5%. That is intended. Do not loosen the limit.

**The surprise deck.** The point is that nobody can guess tomorrow's card. Every row has a `deck`: places, sport, space, creatures, food, transport, deep, science or odd. "Home" is a wild card: any row whose `region` contains the person's own.

1. A bag holds 11 cards: one of each deck plus **two home cards**. Order at the start, before shuffling: places, sport, space, creatures, food, transport, deep, science, odd, home, home.
2. Shuffle it with SplitMix64. State starts at `seed + bag number` (64-bit, wrapping). Then `for i in stride(from: 10, through: 1, by: -1) { j = next() % (i + 1); swap(i, j) }`. `seed` is a random 64-bit number made once per install and stored on the device. Your week has its own bags, shuffled with `seed + 1000000 + bag number`. `shuffle-tests.csv` has the exact orders.
3. For card 2, go through the bag from the front. Skip a card whose deck is the same as the last comparison's. Take the first card that has at least one candidate, and remove it. For a home card, leave out candidates whose own deck is the same as the last comparison's. If none fits, throw the rest of the bag away, open the next bag and try once more. If that fails too, leave that new bag untouched, drop the no-repeat rule, and take the candidate from any deck (still not the last one's) that was shown longest ago. Ties follow the sort order in step 5. For card 2 this happens only on very quiet days. A day nobody opened draws nothing and uses up no bag card.
4. **Candidates** for a card: right metric and `window`, true verdict, not shown on any card of that recap type in the last 29 days (or 7 weeks), `share_ok` = yes, and either `core` = yes or from the person's own region. Rows with `core` = no stay local, because the joke needs a local.
   - If the comparison card said "almost" in both of the last two recaps of that type, leave out every "almost" candidate before anything else.
   - Under 500 m in a day, leave out `sloth_day`, `garden_snail_day` and `snail_race_course`. On a quiet day that joke is a dig.
5. **Sort the candidates** by: for a week or month only, N of 4 or more last (does not apply to `multiples` rows); "almost" and "N times" before "more than" and "about"; has its own photo; higher `vivid`; "almost" before "N times"; smaller N (count `multiples` rows as 0); file order.
6. Take number `(seed + day number) mod min(4, how many there are)`, counting from 0. `seed` here is the install's own seed, for weeks too. The day number is whole calendar days since 1 January 2001, which is day 0. The week number is the day number of the week's first day, divided by 7 and rounded down. All sums with the seed are `UInt64` with `&+`.

Rows that count as having a photo for the tests: `colosseum_lap`, `colosseum_height`, `golden_gate_length`, `golden_gate_tower_height`, `marathon`, `zoo_elephant_day`, `zoo_elephant_week`, `tokyo_tower_height`, `challenger_deep`, `average_ocean_depth`, `deepest_whale_dive`, `garden_snail_day`, `space_karman_line`, `space_tenth`, `space_fifth`, `space_quarter`, `space_third`, `space_half`, `space_three_quarters`, `jet_cruise_altitude`, `jp_yamanote_loop`, `han_river_swim`.

**The other cards**
- **Twist and climb** (flights): the same `place` as card 2 if it has any true verdict, including "about". Otherwise sort and draw (steps 4 to 6) from all climb rows. There are few heights a person climbs on an ordinary day, so climbs repeat more often: when nothing is fresh, take the one shown longest ago, but only if that was at least 7 days (or 2 weeks) ago. Otherwise skip the card. Never "almost".
- **The odd one** (Your week only, not in wheelchair mode unless the row allows it) compares the same distance as card 2, never the climb. It draws from the creatures, food, science, odd, space and deep decks together, but not card 2's deck, sorted and drawn the same way, with the same no-repeat rule and fallback. Never "almost", so the recap ends on a win.
- Never put two distance comparisons in one recap when their `value_m` is within 5%: leave the second one out of the odd-one candidates.
- So there is one "almost" headline per recap at most (the share card repeating it does not count), and never three in a row.

**Keep the secret**
- No list of what is coming, no "next up", no locked silhouettes, no odds, no rarity labels. This is a surprise, not a loot box: nothing to buy, nothing to miss.
- A comparison someone has seen is theirs. Once card 2 has been opened, keep the same landmark for that recap and only refresh the verdict as the distance grows. Draw again only if it no longer has a true verdict, which will be common for people who look early. The bag card already used stays used, the replaced landmark counts as shown, and only the final card counts as "the last comparison" for the deck and "almost" rules. Keep the climb card and the odd one unless their verdict stops being true or they now clash with card 2.
- The notification never spoils it: "Your day is in. You won't guess this one." Write 8 per language, no numbers.
- The Collection shows only what the person has already had.

**Month and year** (Pro). Month uses the same deck with its own bags (`seed + 2000000 + bag number`), months counted from January 2001 as 0, and no repeats within 6 months. The week sort order applies. Year does not use the deck: too few rows fit such distances. Keep the year feats from the first build, with the new wording.

**Straight up, straight down.** A distance on foot stood on its end: "Straight up, you'd almost be in space." It is a picture, not a claim, so always start with "Straight up", "Straight down" or "Stood on end". Never write that someone climbed, flew, dived or "reached" space.

**Tests.** `deck-tests.csv` holds eight runs: 45 days in each of four countries, 20 weeks in two, 15 days in wheelchair mode and 30 very quiet days that force the fallback. Each run starts with an empty history and bag 0, and card 2 enters the history before the climb card and the odd one are drawn. Every column must match. `selection-tests.csv` covers single cards with an empty history. These files were made by a reference implementation in another language, so a mismatch means one of the two is wrong: find out which before changing anything.

**One truth.** Compute from unrounded values once, store the result with the landmark size and source used, and reuse it on every card, the share image and VoiceOver. An old recap never changes when a figure is updated.

A recap opened before the day or week is over is provisional: it says "so far" and is worked out again at each open. It becomes final, and is stored, at the first open after the period ends.

All 75 rows of `comparison-tests.csv` must pass. Add a property test over every row in `comparisons.csv` that no "almost" is ever shown at or past the target, and no "N times" below it.

## 3. The recaps

Full-screen stories, one idea per card, in the film style. Tap right or left to move, hold to pause, swipe down to close, thin progress line on top. The last card never advances by itself. Every card has one headline and one short line, and stays at least 4 seconds, longer in long languages.

**Your day** (5 cards)

| Card | Example | Data |
|---|---|---|
| 1. Your number | "Alex, you moved **5.2 km** today." / "On foot. 6,840 steps and 16 flights of stairs." | the day's distance on foot |
| 2. For comparison | "You almost circled the **Colosseum ten times.**" / "Nine full laps, and well into the tenth." | the surprise deck |
| 3. The detail | "You came alive **at 6 pm.**" / "2 km in one hour. On its own, almost four laps." | only if one hour holds 25% or more of the day |
| 4. The twist | "You also climbed **about its full height.**" / "16 flights of stairs, about 48 metres." | twist rule, section 2 |
| 5. Share it | "I almost circled the **Colosseum ten times.**" with the Factum mark | same stored values |

**Your week** (up to 7 cards)

| Card | Example | Data |
|---|---|---|
| 1. Your week | "Alex, your week was **38.4 km**" | total and flights |
| 2. For comparison | "That's **almost a marathon.**" / "91% of the way there. Nobody even fired a starting gun." | the surprise deck |
| 3. Best day | "**Saturday** did the heavy lifting." with seven bars of light | only if one day holds 20% or more; if two days are within 5%, name both |
| 4. The climb | "You **topped the Golden Gate.**" / "76 flights, about 230 metres. Its towers stand 227." | flights |
| 5. Your type | "You're a **last-light mover.**" / "61% of your distance came after 5 pm." | rules below |
| 6. The odd one | "You **outwalked an elephant.**" / "By 1.3 km. A zoo elephant averages 5.3 km a day, or 37.1 a week." | odd-one rule, section 2. In wheelchair mode: "You out-travelled an elephant." |
| 7. Share it | "I **almost did a marathon** this week." with three small totals | same stored values |

Skip any card whose data is missing or whose rule does not apply. Three good cards beat seven weak ones.

**Your type,** first match wins: half or more after 5 pm, *last-light mover*; half or more before 10 am, *first-light mover*; 35% or more between 11 am and 2 pm, *lunch-break mover*; half or more on the region's weekend, *weekend mover*. Otherwise skip the card. The label describes when, never how good. Never guess why.

**The opener varies.** "Alex, you moved 5.2 km today" every single day goes stale. Write at least 8 openers and 6 "for comparison" bridges per language, always starting with the real number. Vary the closing lines too.

**Name.** Ask once, inside the first recap, with a skip: "What should we call you?" First name only, stored on the device only. Without one, every line has its own natural version. Never cut a long name off; shrink the type.

**When.** The daily recap is ready in the evening at the time the person picked, or the next morning as "yesterday". Opened earlier, it says "so far today". The weekly recap covers the person's own calendar week. Its notification goes out on the evening of the week's last day, at the chosen time, instead of that day's daily one, so there is still at most one a day, with no numbers and no spoilers on the Lock Screen (`recap-surprise.png`, phone 1). Every recap is stored on the device.

**Notifications, exactly.** Health cannot be read while the phone is locked, so a repeating alarm would fire on empty days. Never schedule one. Schedule a single notification for tonight only after the app has actually read at least 100 m for today, either while open or in a HealthKit background wake with the phone unlocked. If that never happened, send nothing; the recap is waiting as "yesterday" at the next open. Test the locked-phone case.

**Naming.** Call them "Your day" and "Your week". Never use the word "Wrapped" in the app, store text, keywords, file names shown to people, or hashtags: it is a registered Spotify trademark in the US, and possibly the EU (check EUIPO eSearch before launch). Avoid "Rewind" and "Replay" too.

## 4. The signature visuals

Lime means "you". Everything else is photo and white type.

- **Around** (laps): glowing lime rings traced around the real building, passing behind and in front of it. Whole laps are closed. The last ring is brighter and drawn to its true fraction: 9.5 laps means the tenth ring is a little over half drawn.
- **Across** (bridges, roads): a line of light runs the length, returning for every extra crossing.
- **Up** (heights): a level line rises beside the photo to the person's real height.
- **Straight up and straight down** (space, jets, the deep sea): a vertical line from the horizon or the surface, with two or three quiet marks passed on the way. See `recap-surprise.png`.
- **Round a loop** (Yamanote Line, Seoul Line 2): a flat loop that stops just before it closes.
- **Towards** (marathon and races): a line along a route, stopping at the true percentage.
- Labels on climbs always say "about".
- Bars start at zero, with no fixed offset. A line that says someone topped a tower sits clear above its tip.
- The top 120 pt of every card is shaded enough for 4.5:1 contrast on the label, whatever the photo.
- **By hour:** 24 columns built from Colosseum arches. **By day:** seven bars of light.

**The almost gesture** is the same everywhere: the light races, slows near the end, and stops. Hold for half a second, then the headline lands with one soft haptic. When a target is reached, the shape closes with one clean flash and a firm haptic. No confetti.

Use SwiftUI shapes and `Canvas` for the geometry and a Metal shader for the glow, sharing the existing film grade and grain. Store each hero landmark's ring or line as normalized points with a foreground mask in JSON next to its photo. Do this for the landmarks that have photos; the rest use the plain version of the same shape over the dark gradient.

Cards join by moving the camera on the same place (above, down to the street, up the wall), not by sliding. Numbers count up in under 0.8 seconds with monospaced digits.

**Reduce Motion:** finished drawings, short fades, no counting. **VoiceOver:** each card is one sentence, and automatic advance stops. **Large text:** advance by tapping only. **Low Power Mode:** still images.

## 5. Sharing

**Every card has a small glass share button** next to the close button, because people share one card at a time. It opens the share sheet with that card as a finished image. The two exceptions are "You came alive at 6 pm" and "Your type": they reveal a routine, so they have no button. The last card has none either, because its glass bar replaces it. All of this is free.

**The last card** has a glass bar with five buttons, as in the design:

- **Share** (lime): the system share sheet with a finished image. This is how Instagram, TikTok, WhatsApp, Snapchat, X, Threads, Messages and the rest are reached
- **Share all:** the share sheet with every shareable card of the recap, in order, one JPEG per card. Not every app takes several images, so also offer "Save all" to Photos. Check in `DEVICE-TEST.md` what each app does with them
- **My photo:** pick a photo and place the Factum sticker on it. Drag, pinch and rotate. `PhotosPicker` needs no photo permission. It only picks; do not add a camera in this version. Load the photo through a custom `Transferable`, because the `Image` shortcut supports only PNG and JPEG and iPhones shoot HEIC. Downsample it, then re-render at 1080 px wide so its location data is dropped
- **Save:** add-only Photos access, asked for only when someone saves (here or with Save Image in the share sheet). Include a localized `NSPhotoLibraryAddUsageDescription` and handle "declined"
- **Edit:** choose the format, show or hide the name, the flights and the date, and turn the Factum mark on or off

**Formats:** story 1080 x 1920, post 1080 x 1350, and the sticker over the person's own photo. Design each one; do not crop one into another. The caption on the image switches to first person: "**I** almost circled the Colosseum ten times." Someone who has never heard of Factum must understand it in two seconds, so write "5.2 km on foot today", never a bare "5.2 km".

**The mark:** the runner in her lime tile (`design/share-mark.svg`), plus "Factum" in white, small, directly under the text on the story and week formats, and at the right end of the detail line on the post and sticker. On by default. Tapping the mark on the card hides or shows it, and Edit has the same switch. No link, no QR code, no "download", no store badge.

**Safe area on the story format:** all words, numbers and the mark stay between y 270 and y 1580, at least 65 px from the sides. Treat this as a working limit, not a platform rule: Meta's own advice for ads keeps the bottom 35% clear, which would end at y 1248. Check real Instagram Stories, Reels, TikTok and Snapchat on a phone, and move the text up if anything is covered.

**Rules that must hold**
- Share **only image files**. No caption, link or message next to it: added text is reported to make Instagram and TikTok vanish from the sheet.
- JPEG, under 5 MB, because X rejects bigger photos.
- `ImageRenderer` cannot draw everything: shaders, glass, blur and video may come out blank. Build share cards from plain text, images and shapes, with the glow and film grade already baked into an image by Metal or Core Image. Lay out the story at 360 x 640 pt and the post at 360 x 450 pt, both at scale 3. In `recap.html#share` the story and week are drawn 389 px wide and the post 432 px wide, so multiply every size and position by 360/389 or 360/432 first. Test this first.
- **No direct "Instagram Stories", "Facebook Stories" or "TikTok" button in this version.** Meta's developer policy says shared Stories "must not include any logos, watermarks, calls-to-action, or other promotional content". TikTok's says apps should not put a brand name, logo or watermark on content shared to TikTok, and warns of deleted posts or disabled accounts. Neither mentions the system share sheet, so our mark there is an open risk, not a safe route. That is why hiding it takes one tap. Quote both rules in `BEFORE-LAUNCH.md` and ask me to confirm on or off by default before release.
- Nothing leaves the phone until the person taps Share after seeing the exact card. Never post automatically, never record where it went, never reward sharing, never reuse people's cards.
- The card contains only what is visible: no route, location, heart rate, hour-of-day data or hidden metadata. The "came alive at 6 pm" and "your type" cards reveal a routine, so they are never shareable in this version, not even through Share all.
- Present `UIActivityViewController` through a small wrapper with one JPEG file (or one per card for Share all), and delete them only once the sheet has really been dismissed. `completionWithItemsHandler` can fire more than once while the sheet is still open, so do not delete on the first call. `ShareLink` gives no signal at all. Ignore which app was chosen. Clear leftovers at the next launch.

**Video, last and only if the images are finished and good:** the daily recap as a silent 16-second film (cards 1, 2, 4 and 5), 1080 x 1920, H.264, 30 fps, under 50 MB, made on the device with `AVAssetWriter`.

**Free and Pro.** Both recaps and their shared images are free, because they are why people tell a friend. Pro adds the video, extra sticker and poster styles, and recaps older than 30 days. Older ones are hidden on the free plan, never deleted. Never lock a card in the middle of a recap.

## 6. Awkward days

| Situation | What happens |
|---|---|
| No data | No recap, no notification. If opened: "No movement data for Thursday. Health access may be off, or your phone may have stayed behind." Never "you didn't move" |
| Under 100 m | No recap. If opened: "Only a little movement was recorded on Thursday." |
| 100 to 500 m | Cards 1, 2 and 5 only, with small true comparisons |
| First week | At least 3 days with data. "Your first 4 days: 18 km on foot." Never extrapolate |
| No flights | Skip the climb card. Never "0 flights" |
| Wheelchair mode | "Moved" and "pushed", never "walked", "steps", "on foot" or "climbed". Lead with wheelchair distance. Also offer the choice in Settings, because Health may not say |
| Cycled or swam | Say "on foot" for walking distance, so a 40 km ride is not reported as "you moved 5 km". Offer the ride or swim its own comparison |
| Quieter than last week | Never mentioned. Weeks are not compared |
| Resting or injured | "Pause recaps" in Settings, with no reason asked and no countdown |
| Travel and clock changes | Use calendar days, never 86,400 seconds. Hide hour-based cards when the time zone changed |
| Late Watch data, after a recap is final | The saved recap stays. Offer "Updated" |
| Impossible numbers (over 150 km on foot in a day) | "That's a big one. Is 160 km right?" No comparison until confirmed |

## 7. Language

- Follow section 12 of the first brief: write, don't translate. `recap-copy.csv` is a starting point, not finished copy. It corrects several traps, such as "Coliseu" being a concert hall in Portugal, and "failli" and "per poco non" sounding like an accident.
- Store every line as a whole sentence per comparison, per verdict, per language. Only the name, the number and the count are variables. Articles, cases, counters and particles break anything assembled from pieces.
- **Local first.** `local-lines.csv` has the local line in Japanese, Korean, Traditional Chinese (Taiwan and Hong Kong separately), Danish, Dutch, Finnish, French (France and Canada), German, Italian, Norwegian, Portuguese (Brazil and Portugal), Spanish (Spain and Mexico) and Swedish. Use a line only when the app runs in that language. Write the missing verdicts in the same voice. For everyone else the same place gets a normal line in their own language, with a word of context.
- **Japanese sets the bar.** Dry, polite, a little deadpan: 「電車で寝過ごすと、一周およそ64分です。」 Never translated English. No space between number and unit in Japanese and Korean (32km), on drawings too. Never start a Japanese line with a particle (の, を, は, が, で, に). Counters matter: 周 for loops, 本分 for towers, 杯 for cups. Use a real Japanese typeface weight, not a faux bold, and keep words whole at line breaks.
- Any row that is not in `local-lines.csv` for a language has no line there yet: write it fresh in that language, all 20 of them. Match language codes exactly first, then by language alone. Hong Kong gets its own copy, starting from `zh-Hant`.
- 100 or so rows have an empty `detail`. Write one short line for each, using only facts in its `note` and `source`, and include the `as_of` date where there is one.
- Lines compare, they never claim. "You climbed the height of", "You swam far enough to", never "You climbed Angel Falls".
- Some English lines and details name a size in metres. In the US write them in feet or miles, or leave the size out.
- Local jokes stay local. Do not translate one country's joke into another's.
- Each comparison needs these versions where they apply: almost one, one, almost N, N, more than N, and about; each in "you" and in "I". The file only shows the pattern for the Colosseum.
- Distances and decimals follow the person's own unit setting. US and UK default to miles. Check that a sentence still sounds right in miles.
- "Soccer field" in the US and Canada, "football pitch" elsewhere.
- Update the App Store screenshots and the first line of every description to the new headline.

## 8. Around the app

- **Watch:** cards 1 and 2 of the day. A share button hands over to the iPhone with `NSUserActivity` (Handoff) and shows "Open Factum on your iPhone", because the Watch cannot bring the phone app to the front by itself.
- **Widgets and Live Activity:** same stored sentence. Live runs are unchanged.
- **Siri and Shortcuts:** "Show my day in Factum" and "Show my week in Factum".

## 9. How to run it

1. **Look first (you alone).** Read the project, run the current tests, take screenshots of Today and the existing share card. Write `RECAP-PLAN.md`: what you reuse, what you replace, who owns which files. Then continue.
2. **Engine (you alone).** The comparison engine, the surprise deck, the data files and all their tests, before any screen.
3. **One perfect slice.** Daily card 2, the Colosseum laps, on a simulator with the motion, plus its share image. Compare both with the design side by side and repeat until they match. Everything else copies this.
4. **Parallel,** each agent in its own files or worktree: the rest of the daily recap; the weekly recap; the surprise visuals (straight up, straight down, loop) with their photos; sharing, sticker and Edit; Today, widgets, Watch and Siri; settings, notifications and awkward days. When the English is final: languages, one agent per language family, then a cold reader for each.
5. **Merge one at a time,** building and testing after each.
6. **Fresh reviewers** who did not write the code: design match, truth of every sentence against the CSV, privacy and sharing, accessibility, Swift correctness, tone (nothing that shames). A second agent confirms each finding before it is fixed.

Check Apple's current documentation for any API you are not sure of. Commit after each phase. Do not push, submit or publish unless I ask. Keep the photos and data files out of any public repository.

## 10. Done means

- Builds with no warnings; all old and new tests pass. Show the real output.
- A search finds no "You did a" headline left in any language, and no "Wrapped".
- Screenshots of all 12 cards, and the six comparison cards in `recap-surprise.png`, on a small and a large iPhone, and in German, Finnish and Japanese, with nothing clipped or overlapping.
- A 60-day simulation for a person in Japan, the US and Germany, printed as a list. It must show no card 2 repeated within 30 days at normal distances, never the same deck twice in a row, and read like someone is having fun.
- The three share formats exported as real files, with their pixel size and file size listed, the mark visible, and the safe area checked.
- Every row of section 6 has a test or a screenshot.
- Reduce Motion, VoiceOver, largest text and wheelchair mode checked for both recaps.
- `DEVICE-TEST.md` gains: which of Instagram, TikTok, Snapchat, WhatsApp, X, Threads, Facebook and LinkedIn appear in the share sheet and what each does with the image and where its buttons cover it; Watch handoff; locked-phone notifications; motion smoothness; haptics. None of this can be proven in a simulator.
- `BEFORE-LAUNCH.md` gains: permission for commercial images of the Colosseum (Italy's heritage law can require a fee), and for the names and photos of Tokyo Tower, the Yamanote Line train and other named operators, venues and events (Miniatur Wunderland, Vasaloppet, Asahiyama Zoo and so on). Drop a row if permission is needed and not given. Also list: no photos of the Eiffel Tower lit at night, the watermark decision for Instagram and TikTok, the EU trademark check on "Wrapped", native readers for all 20 languages, refreshing the figures with an `as_of` date, and rechecking every row that names a record.

Finish with a short summary: what works, what is untested, and what you need from me. If something failed or was skipped, say so plainly.
