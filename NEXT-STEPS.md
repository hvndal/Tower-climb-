# Factum — Submitted 1.0 Snapshot & Next Steps

Last updated: December 28, 2026

## 1.0 Submission Snapshot (`Waiting for Review`)
- **App:** Factum (`Run & Step Tracker: Factum`) — Apple ID **`6852703518`**, Bundle ID **`tech.mander.factum`**, App Group **`group.app.factum.shared`**
- **Submission ID:** `59ca3d8d-0d6f-4927-96cd-0060c33253dc` (8 items, submitted December 28, 2026; it replaces the withdrawn December 27 submission):
  1. `iOS App 1.0` (`1.0.0`, build **`2612280818`**)
  2. Subscription Group `Factum Pro` (`22765419`)
  3. `Factum Pro Yearly`, `6 Months` and `Monthly` (`$29.99`, `$19.99`, `$5.99` US; 7-day trial on yearly)
  4. Custom product pages `Run tracking`, `Step counting`, `Stairs and landmarks`
- **TestFlight:** Internal group `Internal` created (`automatic distribution` on), build **`2612280818`** is the one submitted.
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
- **Store Metadata & Creative Assets (on `1.0`):**
  - **50 locales** listed, including `pa-IN` and the other ten added in March 2026.
  - **iPhone 6.9" screenshots:** 300 (6 per locale). **Search banners:** 50. **Header:** 4 English locales. **Watch screenshot:** en-US.
  - **Custom product pages:** text and 3 screenshots each in 50 locales.
  - **Subscription Review & Promotion Assets:** Full-res `1320×2868` paywall review screenshot + `1024×1024` `Factum Pro` promo image on all 3 plans (App Store Promotion enabled).
  - **In-App Event Draft (`6852721941`, NOT submitted):** `Find Your First Feat` (Jan 4 – Jan 31, 2027, `factum://today`, `16:9` card + `9:16` detail images, `174/175` availability).

---

## Next Steps (Priority Order)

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
