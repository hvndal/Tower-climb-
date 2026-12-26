# Factum add-on: every App Store language

Add all of this to the app you built. Where this file disagrees with an earlier Factum prompt, this file wins. In particular, ignore "skip Hindi and other Indian languages" and "20 listings".

## 1. Languages in the app (iPhone, Watch, widgets)

Ship these String Catalog localizations:

`en, en-GB, en-CA, en-AU, fr, fr-CA, es, es-MX, pt-BR, pt-PT, zh-Hans, zh-Hant, ar, bn, ca, cs, da, de, el, fi, gu, he, hi, hr, hu, id, it, ja, kn, ko, ml, mr, ms, nb, nl, or, pa, pl, ro, ru, sk, sl, sv, ta, te, th, tr, uk, ur, vi`

- Translate everything a person reads or hears: screens, every comparison and recap line, notifications, permission texts, widgets, Live Activity, Siri phrases, share cards, the paywall and accessibility labels.
- Every comparison gets its own whole sentence per language. Never join pieces. Use plural rules in the String Catalog.
- Write each line the way a local friend would say it. If a joke does not work, say it plainly.
- Do not ship a half translated language. Until a language is complete and passes the checks, leave it out of the build so people get English.
- Arabic, Hebrew and Urdu read right to left. Mirror layouts, progress lines and directional icons. Do not mirror the runner logo, photos, maps or numbers. The lap rings keep their direction.
- Use system fonts where the design font lacks the script. Check for clipped vowel marks in the Indian scripts and Thai at large text sizes.
- Numbers, dates and distances come from system formatters. Miles or kilometres follow the user's settings.
- Spoken countdowns and Siri do not cover every language. Check which voices exist on the device. If there is none, show the text and use haptics. Never read one language with another language's voice.
- Traditional Chinese must use Taiwan wording and read well in Hong Kong. Simplified Chinese is written separately, not converted.

## 2. App Store listings

`data/store-listings.csv` has 50 drafts: name, subtitle and keywords.

- Apple's limits: name and subtitle 30 characters, keywords 100 bytes, each keyword more than two characters. Run a check and fail on any break.
- The 30 new drafts are written from general language knowledge, not from research in each store. Improve them: look at local search results, and never invent search volumes.
- Write a description, promotional text and screenshot captions for each, and take screenshots from the app in that language. A listing must not show a language the app does not have yet.
- A listing shows only in the countries Apple lists for it. Punjabi shows in India only. For Punjabi speakers in Canada and the UK, try `sair` and `daur` in the en-CA and en-GB keywords, within the limit, and check after four weeks whether they bring anything.
- China mainland: leave it unticked in Availability until there is an ICP filing number. The Simplified Chinese listing is still used elsewhere, including the US.

## 3. Finish

- Work language family by language family, one agent each, then a second agent checks each.
- Test every language for missing text, English left over and clipping. Test right to left on a small iPhone.
- Deliver `LANGUAGES.md`: each language, done or not, and `NEEDS NATIVE REVIEW` until a native speaker has read it.
