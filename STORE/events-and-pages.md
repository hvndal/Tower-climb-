# In-App Events and Custom Product Pages

## Read first
1. **Deep links:** the app handles `factum://today`, `go`, `recap` and `collection` (`App/RootView.swift`).
2. **The app has no event content yet.** Apple expects an In-App Event to be a real, timely happening inside the app. The themes below only point at things Factum already does. Build something dated for an event (a themed set of feats, for example) before submitting it, or App Review may reject it.
3. **Custom product pages:** the three pages below are in App Store Connect in en-US. Text for 39 locales is in `STORE/custom-pages.json`; `node scripts/render_store_assets.js . <screenshots> <out> --parts cpp` draws their pictures. The phone in each picture shows the English screens.

## Apple limits (checked on developer.apple.com)
- Event name 30 characters, title case; short description 50 and long description 120, sentence case.
- An event lasts at most 31 days and can be promoted from 14 days before it starts.
- Up to 10 events published and 15 approved at a time.
- Badges: Challenge, Competition, Live Event, Major Update, New Season, Premiere, Special Event. No prices in event text.
- Custom product pages: up to 70. Screenshots, previews, promotional text and keywords can differ. Keywords come from the latest approved version's keyword list, and each should belong to one page only. A deep link per page works on iOS 18 or later.
- Source pages: developer.apple.com/app-store/in-app-events/, developer.apple.com/app-store/custom-product-pages/, developer.apple.com/help/app-store-connect/create-custom-product-pages/configure-multiple-product-page-versions

## 12-month In-App Event plan (2027)
Badge for all: Special Event. Month and year feats are part of Factum Pro, so no event below depends on them.

| Dates | Name | Short description | Long description | Deep link |
|---|---|---|---|---|
| Jan 4 – Jan 31 | Find Your First Feat | See what your day adds up to | Connect Apple Health and see which real feat your steps and stairs match. | factum://today |
| Feb 1 – Feb 28 | Stair Week by Week | Your flights, stacked into landmarks | Climb as you normally do and see your week of stairs beside real heights. | factum://recap |
| Mar 1 – Mar 31 | A Tower of Flights | How high did your stairs go? | The Eiffel Tower opened on March 31, 1889. See what your own climbing adds up to. | factum://today |
| Apr 1 – Apr 30 | Spring Run Countdown | Count down to the next feat | Start a GPS run or walk and watch the distance to your next real feat shrink. | factum://go |
| May 3 – May 31 | Bridge Month | Think in bridge lengths | The Golden Gate Bridge opened on May 27, 1937. Run and see real places pass by. | factum://go |
| Jun 1 – Jun 30 | Long Light Walks | Longer days, more to count | Take a walk with GPS on and pass real places and feats by distance as you go. | factum://go |
| Jul 5 – Jul 31 | Walk the Moonwalk | About a kilometre, like Apollo 11 | The Apollo 11 astronauts covered about a kilometre on foot. Walk yours this month. | factum://go |
| Aug 2 – Aug 31 | Your Summer Collection | Keep the feats you matched | Look back at your recent feats and share the ones you like. | factum://collection |
| Sep 1 – Sep 30 | Back to the Stairs | Small climbs, big places | Every flight counts toward a real height. See your week put into view. | factum://recap |
| Oct 1 – Oct 31 | Marathon in Pieces | See how your week compares | A marathon is 42.195 km. See where your week of running and walking lands. | factum://recap |
| Nov 1 – Nov 30 | Shorter Days, Real Feats | A quiet day still counts | Even a short walk matches something real. Open Factum and see what yours was. | factum://today |
| Dec 1 – Dec 31 | Your Collection This Year | Look through what you matched | Browse the feats you kept. The free plan shows the last 30 days; Pro shows all. | factum://collection |

## Custom Product Pages
Search keywords per page use only words from the en-US keyword field. No word is on two pages.

### Page 1: Run tracking
- Keywords: jogging,marathon,route,map,hike
- Promotional text: Start a GPS run or walk, count down to the next real feat and see your route on a map when you finish.
- Screenshots: countdown to the next feat; feat reached; route map.
- Deep link: factum://go

### Page 2: Step counting
- Keywords: counter,mile,distance,wheelchair,widget
- Promotional text: Your steps and miles from Apple Health, put next to a real feat. Wheelchair mode counts pushes.
- Screenshots: steps and miles; week recap; Today.
- Deep link: factum://today

### Page 3: Stairs and landmarks
- Keywords: floor,climb,flight,landmark
- Promotional text: Climb 16 flights and you did a Colosseum. See which real height or landmark your stairs add up to.
- Screenshots: week climb; feat with its source; Collection.
- Deep link: factum://collection
