# Comparison lines

One folder per language, `Content/lines/<lang>/`, with any number of `.json` files. `en/comparisons.json`
is the template: copy its shape, translate the values. Do not edit `en`, `en-GB`, `en-CA`, `en-AU` or any
`local-lines.json`; `scripts/build_content.py` writes them.

```json
{
  "colosseum_lap": {
    "exact":    {"you": "...", "me": "..."},
    "multiple": {"you": "... {n} ...", "me": "... {n} ..."},
    "almost_multiple": {"you": {"plural": {"one": "...", "few": "... {n} ...", "many": "...", "other": "..."}}, "me": "..."},
    "detail": "..."
  }
}
```

- `you` is what the person reads about themselves. `me` is the share card, said in the first person.
- Every verdict is its own whole sentence. Never build one from pieces.
- `{n}` is the count, in `multiple`, `almost_multiple` and `more_multiple` only. **In languages other than
  English, `{n}` is only the number.** Write the counter or the word for "times" after it: `{n}mal`,
  `{n}바퀴`, `{n}圈`, `{n} vezes`. The app chooses number words and spacing
  (`FactumCore/Engine/CountPhrasing.swift`): no hyphen before German "mal", no spaces around `{n}` in Chinese.
- A string is enough when the wording is the same for every number. Otherwise give a `plural` object with
  the categories of your language.
- A file read later wins over `local-lines.json`, the lines the brief already provides.
- Lines needed: every comparison with `core` = yes, plus those whose region speaks the language
  (`scripts/content_lines.py`, `REGION_LANGUAGES`). Rows outside that set are optional. A row with no
  translation is never shown in that language.
- A language whose required rows are not all done, or whose other strings are not all done, is left out of
  the build, so people get English.

Then run `python3 scripts/build_strings.py`, which validates everything and updates
`FactumContent/Resources/line-languages.json`.
