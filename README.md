# Factum

An iPhone and Apple Watch app that tells you which real-world feat your walk, run or climb matched.

## Run it

Needs Xcode 27.

```
open Factum.xcodeproj
```

The project and the string catalogs are committed. After adding or removing files, or changing `project.yml` or `Localization/`, regenerate them (`brew install xcodegen` once):

```
python3 scripts/build_strings.py && xcodegen generate
```

Choose the **Factum** scheme and press Run. In the simulator, add the launch argument `-factum.demo` to get sample Health data. If the build reports a missing Metal toolchain: `xcodebuild -downloadComponent MetalToolchain`.

## Your to-do list

Things only you can do. Tick them as you go.

### Try it
- [ ] Run it in the simulator, then on a real iPhone and Apple Watch.
- [ ] On a device, pick your team under Signing & Capabilities for every app and widget target.
- [ ] Walk or run outside with GPS on, screen locked, and compare the distance with another tracker.
- [ ] Buy each plan with the local StoreKit file (`Config/Factum.storekit`), then in sandbox.

### Accounts and names
- [ ] Join the Apple Developer Program and sign the Paid Apps Agreement, with bank and tax details.
- [ ] Apply to the App Store Small Business Program.
- [ ] Check the name "Factum" for trademark clashes.
- [ ] Choose your bundle ID if `tech.mander.factum` is taken. It is also used in the App Group (`group.app.factum.shared`) and product IDs.

### App Store Connect
- [ ] Create the app, then put its App ID in the code so the Rate button shows.
- [ ] Create the subscriptions: `tech.mander.factum.pro.monthly`, `tech.mander.factum.pro.sixmonths`, `tech.mander.factum.pro.yearly` (7-day trial on yearly).
- [ ] Set country prices from `PRICING.csv`.
- [ ] Publish a privacy policy and a support page, and add both links. In code, set `ProLegalLinks.privacyPolicy`.
- [ ] Fill in the App Privacy answers and the age rating. The ASO playbook gives 12 January 2027 as the age-rating deadline.
- [ ] Declare your EU trader status.
- [ ] Leave China mainland unticked for now (it needs an ICP filing).

### Legal and photos
- [ ] Check the licence or permission for every photo (`Content/PHOTO-LIST.md`).
- [ ] Open each link in `brief/photos/SOURCES-replacements.md` and confirm the author and licence shown there.
- [ ] Confirm you own the Factum running mark: who drew it, and on what terms.
- [ ] Get `Content/needs-legal-review.json` reviewed.
- [ ] Check `Content/CONTENT-GAPS.md` for facts still to confirm.
- [ ] Check TikTok and Meta rules before posting share images with the watermark as ads.

### Languages
- [ ] Translations are in for every language. None has had a native speaker yet; start with `Localization/NATIVE-REVIEW-NOTES.md`.
- [ ] Decide on units: most translated fact sentences still use miles and feet.

### Growth
- [ ] Check keywords in an ASO tool (Astro, AppTweak, AppFollow or Appfigures).
- [ ] Record screenshots from the finished app.
- [ ] Set up In-App Events, Custom Product Pages and promoted purchases.
- [ ] Set up subscription retention messages.
- [ ] Prepare iPhone Duo screenshots (the ASO playbook gives April 2027).
- [ ] Before spending on Apple Ads, set up install tracking (AdServices).
- [ ] Review keyword ranks every 3 to 4 weeks.

## More

- `PLAN.md`: what is being built and what is left.
- `ARCHITECTURE.md`: how the code is organised.
- `brief/`: the original prompts, data and designs.
