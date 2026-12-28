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

## Where it stands (28 December 2026)

- **Factum 1.0 is waiting for App Store review** (build `2612280818`), with the Factum Pro subscriptions and three custom product pages.
- The listing is in 50 languages, with screenshots and search banners for each. The app screens in the pictures are English.
- Translated fact lines use metric units. No translation has had a native speaker yet.

## App Store jobs

The `asc-factum-*.yml` workflows talk to App Store Connect with the repository's `ASC_*` secrets. Each runs when its own file changes on the branch. `submit` and `withdraw` change what Apple reviews, so run them on purpose. The older `media`, `setup-core` and `creative-iae` jobs do not know the eleven newest language codes; use `update` and `cpp`.

## Your to-do list

### Once 1.0 is approved
- [ ] Add search keywords to the three custom product pages (groups per language in `STORE/custom-pages.json`).
- [ ] Set up subscription retention messages.
- [ ] Give the In-App Event something dated in the app before submitting it.

### Try it
- [ ] Run it on a real iPhone and Apple Watch, and check the haptics, sounds and animations.
- [ ] Walk or run outside with GPS on, screen locked, and compare the distance with another tracker.
- [ ] Buy each plan in sandbox or TestFlight.

### Legal and photos
- [ ] Open each link in `brief/photos/SOURCES-replacements.md` and confirm the author and licence shown there.
- [ ] Check the name "Factum" for trademark clashes.
- [ ] Get `Content/needs-legal-review.json` reviewed, and check `Content/CONTENT-GAPS.md`.
- [ ] Check TikTok and Meta rules before posting share images with the watermark as ads.

### Languages
- [ ] Have native speakers check the translations; start with `Localization/NATIVE-REVIEW-NOTES.md`.

### Growth
- [ ] Check keywords in an ASO tool, and review ranks every 3 to 4 weeks.
- [ ] Prepare iPhone Duo screenshots (the ASO playbook gives April 2027).
- [ ] Before spending on Apple Ads, set up install tracking (AdServices).

## More

- `PLAN.md`: what is being built and what is left.
- `ARCHITECTURE.md`: how the code is organised.
- `brief/`: the original prompts, data and designs.
