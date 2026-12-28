# Factum — Submitted 1.0 Snapshot & Next Steps

Last updated: December 27, 2026

## 1.0 Submission Snapshot (`Waiting for Review`)
- **App:** Factum (`Run & Step Tracker: Factum`) — Apple ID **`6852703518`**, Bundle ID **`tech.mander.factum`**, App Group **`group.app.factum.shared`**
- **Submission ID:** `6232b714-e74a-45b4-a6d9-88c086e5b9f4` (5 items bundled, Dec 27, 2026):
  1. `iOS App 1.0` (`1.0.0`, build **`2612271041`**) — `Waiting for Review`
  2. Subscription Group `Factum Pro` (`22765419`) — `Waiting for Review`
  3. `Factum Pro Yearly` (`tech.mander.factum.pro.yearly`, `6852715830`) — `Waiting for Review` (`$29.99` US, `175/175` prices from `PRICING.csv`, `174/174` 7-day free trial)
  4. `Factum Pro 6 Months` (`tech.mander.factum.pro.sixmonths`, `6852720244`) — `Waiting for Review` (`$19.99` US, `175/175` prices)
  5. `Factum Pro Monthly` (`tech.mander.factum.pro.monthly`, `6852720994`) — `Waiting for Review` (`$5.99` US, `175/175` prices)
- **TestFlight:** Internal group `Internal` created (`automatic distribution` on), build **`2612271041`** is `Ready to Test`.
- **Pricing & Availability:** App Price **`$0.00 (Free)`**; Availability **`174/175`** (China mainland `CHN` unchecked).
- **Compliance & Privacy:**
  - App Privacy: Published as **`Data Not Collected`**
  - Age Rating (Jan 12, 2027 questions): **`4+`** (`Shared Location = No`, `Dating & Relationships = No`, `Social Media = No`, `Medical/Treatment = None`)
  - Content Rights: **`Yes, this app has the necessary rights to its third-party content.`**
  - Regulated Medical Device: **`No`**
  - EU Digital Services Act: Declared (`trader`)
- **Live Legal & Support Pages (`hvndal/ManderLabs`, `HTTP 200`):**
  - https://www.mander.tech/apps/factum
  - https://www.mander.tech/apps/factum/privacy (`Updated 27 December 2026`)
  - https://www.mander.tech/apps/factum/terms
  - https://www.mander.tech/apps/factum/support
- **Store Metadata & Creative Assets (All Live on `1.0`):**
  - **39 ASC-supported locales** uploaded (`bn`, `gu`, `kn`, `ml`, `mr`, `or`, `pa`, `sl`, `ta`, `te`, `ur` rejected by ASC as unsupported).
  - **iPhone 6.9" Screenshots (`1320×2868`):** `234/234` (`6/6` on all 39 locales; real simulator UI + Noto-font top headlines on slots `01–03`).
  - **Apple Watch Screenshot (`416×496`):** `1/1` (`APP_WATCH_SERIES_10`).
  - **Product Page Header (`3840×1646`, `21:9`):** `4/4` English locales (`en-US`, `en-GB`, `en-CA`, `en-AU`).
  - **Search Results Banners (`3840×2560`, `3:2`):** `39/39` localized 35mm cinematic banners attached (`Factum Search Alt Red Stairs en-US` reserved in Asset Library for future PPO test).
  - **3 Custom Product Pages (`Ready to Submit`):**
    - `Run tracking` (`05a3c18b-9934-4948-9f29-f313e74c6612`, `factum://go`, `3/3` screenshots)
    - `Step counting` (`7c9619ed-7eea-40b2-b8a0-19242f3f322e`, `factum://today`, `3/3` screenshots)
    - `Stairs and landmarks` (`73860001-d375-4e1a-967e-dbad7311c36b`, `factum://collection`, `3/3` screenshots)
  - **Subscription Review & Promotion Assets:** Full-res `1320×2868` paywall review screenshot + `1024×1024` `Factum Pro` promo image on all 3 plans (App Store Promotion enabled).
  - **In-App Event Draft (`6852721941`, NOT submitted):** `Find Your First Feat` (Jan 4 – Jan 31, 2027, `factum://today`, `16:9` card + `9:16` detail images, `174/175` availability).

---

## Next Steps (Priority Order)

### 0. Before `1.0` goes live (added 28 December)
- [ ] **Store pictures:** the script drew accents in the wrong place for Czech, Greek, Polish and other non-CJK languages, so the uploaded screenshots and banners for those languages likely have the fault. It is fixed in `scripts/render_store_assets.js`. The uploaded pictures also use photos that have since been replaced, and one frame with no headline.
- [ ] **Build:** `1.0.0` (`2612271041`) was built before the motion, haptics, bug-fix and photo changes on `claude/friendly-cray-5ktlhp`.
- [ ] **11 more store languages:** App Store Connect supports Bangla, Gujarati, Kannada, Malayalam, Marathi, Odia, Punjabi, Slovenian, Tamil, Telugu and Urdu since March 2026, with codes such as `pa-IN`. The `LOCALE_MAP` in the older `asc-factum-*.yml` jobs needs those codes before the next version's listing is uploaded (`asc-factum-cpp.yml` has them).
- [ ] **Custom product pages:** text for 50 locales is in `STORE/custom-pages.json`. Upload the new pictures and text, submit the three pages for review, and add keywords once a version is approved.

### 1. `1.0.1` Bug Fixes & Visual Polish (from Real-Device Recording)
- [ ] **Fix mid-word wrapping on `Today` headline** (`"championshi"` / `"p"` observed at `390pt` / `1170px` width when displaying long phrases like `"wife-carrying world championship"`).
- [ ] **Add soft top scroll edge fade / scrim on `TodayView`** (`scrollEdgeEffectStyle(.soft, for: .top)` or top ink gradient) so scrolled headline text doesn't bleed directly behind `"Your day | Your week"` and the status bar clock.
- [x] **Align units in fact stories:** translated fact and story lines now use metric figures (28 December). English is unchanged.
- [ ] **Optional UX polish:** verify small-screen paywall fold on iPhone SE/mini; add alternate app icon options if desired (only 1 design exists today in `brief/logo/logo-board.png`).
- [ ] **Clean up CI workflow noise:** commit `asc-*.yml` updates or trigger `workflow_dispatch` only so pushes don't spawn duplicate `build.yml` runs.

### 2. Right After `1.0` Is Approved
- [ ] **Assign mutually exclusive organic search keywords to the 3 CPPs** (ASC only enables this after an approved version exists):
  - `Run tracking`: `jogging,marathon,route,map,hike`
  - `Step counting`: `counter,mile,distance,wheelchair,widget`
  - `Stairs and landmarks`: `floor,climb,flight,landmark`
- [ ] **Set up Nov 2026 Subscription Retention Messages** in App Store Connect once `Factum Pro` is approved.
- [ ] **Run PPO A/B test** using the reserved `Factum Search Alt Red Stairs en-US` banner in Asset Library vs. default subway-steps banner.
- [ ] **Localize the `21:9` Product Page Header** for priority non-English storefronts (`ja`, `de-DE`, `fr-FR`, `es-MX`, `pt-BR`, `ko`, `zh-Hans`, `zh-Hant`, `ar-SA`, `hi`).
- [ ] **In-App Events:** build real dated event content in-app before submitting `Find Your First Feat` (`6852721941`) — per `STORE/events-and-pages.md`.
- [ ] **Verify `en-US` & top-market search ranking** after the 7-day launch boost; run the 3–4 week keyword iteration cycle (promote #6–#15 to Title/Subtitle, cut #80+).

### 3. Growth, Distribution & Deadlines
- [ ] **Add `AdServices` attribution** before spending on Apple Ads exact-match campaigns.
- [ ] **Prepare iPhone Duo screenshots** before the **April 2027** App Store deadline.
- [ ] **China mainland (`CHN`):** if distributing in China later, file the required **Security Assessment**, **AIGC Services Declaration**, and **ICP Filing Number** under App Compliance, then re-enable `CHN` (`175/175`) on the app, all 3 subscriptions (+ `CHN` 7d trial), and IAE.

### 4. Legal, Content & Localization Review
- [ ] Open each link in `brief/photos/SOURCES-replacements.md` and confirm the author and licence shown there (the pages were not opened when the photos were chosen). Pexels gives no model or property releases.
- [ ] Review `Content/needs-legal-review.json` (41 unshipped entries) and confirm `"Factum"` trademark clearance.
- [ ] Native speaker review of translations — start with `Localization/NATIVE-REVIEW-NOTES.md`.
- [ ] If using `gh` CLI locally: run `gh auth login -h github.com` (previous token returned `HTTP 401: Bad credentials`).

### 5. Repo Visibility Note
- Repository `hvndal/Tower-climb-` requested to be switched to **Private** (Dec 27, 2026). Note: private repos consume monthly GitHub Actions minutes (macOS runners use a 10× multiplier), so keep an eye on TestFlight build usage. Do **not** make `hvndal/ManderLabs` private if GitHub Pages/hosting depends on it.
