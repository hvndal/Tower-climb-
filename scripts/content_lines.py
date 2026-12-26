#!/usr/bin/env python3
"""Comparison line translations from Content/lines/<lang>/, for build_strings.py and build_content.py.

See Content/lines/README.md for the file format translators write.
"""

from __future__ import annotations

import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LINES = ROOT / "Content" / "lines"
COMPARISONS = ROOT / "brief" / "data" / "comparisons.csv"
LINE_LANGUAGES = ROOT / "FactumKit" / "Sources" / "FactumContent" / "Resources" / "line-languages.json"

FORMS = ("exact", "almost", "multiple", "almost_multiple", "more", "more_multiple", "about")
COUNTED = ("multiple", "almost_multiple", "more_multiple")
VOICES = ("you", "me")

# Which app languages a region's rows are required in. A row is also required everywhere if core=yes.
REGION_LANGUAGES = {
    "AT": ("de",), "AU": ("en",), "BR": ("pt-BR",), "CA": ("en", "fr-CA"), "CH": ("de", "fr", "it"),
    "CN": ("zh-Hans",), "DE": ("de",), "DK": ("da",), "ES": ("es", "ca"), "FI": ("fi", "sv"),
    "FR": ("fr",), "GB": ("en",), "HK": ("zh-Hant", "en"), "IT": ("it",), "JP": ("ja",), "KR": ("ko",),
    "MX": ("es-MX",), "NL": ("nl",), "NO": ("nb",), "PT": ("pt-PT",), "SE": ("sv",), "TW": ("zh-Hant",),
    "US": ("en",),
}

PLURAL_CATEGORIES = {
    **{code: ("other",) for code in "ja ko zh th vi id ms".split()},
    **{code: ("one", "other") for code in "en de nl sv da nb fi el hu tr bn gu hi kn ml mr or pa ta te ur".split()},
    **{code: ("one", "other") for code in "fr es it pt ca".split()},
    "he": ("one", "two", "other"),
    "ar": ("zero", "one", "two", "few", "many", "other"),
    "cs": ("one", "few", "other"), "sk": ("one", "few", "other"),
    "pl": ("one", "few", "many", "other"), "ru": ("one", "few", "many", "other"),
    "uk": ("one", "few", "many", "other"),
    "hr": ("one", "few", "other"), "ro": ("one", "few", "other"),
    "sl": ("one", "two", "few", "other"),
}


def comparison_rows() -> list[dict[str, str]]:
    with COMPARISONS.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def keys_for(row: dict[str, str], has_detail: bool = True) -> list[str]:
    keys = [
        f"cmp.{row['id']}.{form}.{voice}"
        for form in FORMS if row[f"line_{form}"]
        for voice in VOICES
    ]
    if has_detail:
        keys.append(f"cmp.{row['id']}.detail")
    return keys


def is_required(row: dict[str, str], language: str) -> bool:
    return row["core"] == "yes" or any(
        language in REGION_LANGUAGES.get(region, ()) for region in row["region"].split()
    )


def optional_keys(language: str) -> set[str]:
    """Comparison keys a language does not need. They fall back to English, and the app's loader
    does not deal those rows in that language."""
    return {key for row in comparison_rows() if not is_required(row, language) for key in keys_for(row)}


def _placeholders(text: str, language: str) -> str:
    if language.startswith("en"):
        text = text.replace("{n} times", "%2$@")
    return text.replace("{n}", "%2$@")


def _counted(value: object, language: str) -> object:
    """A translator's string or plural object for a counted form, as a build_strings entry."""
    if isinstance(value, dict):
        forms = value.get("plural", value)
        return {"plural": {k: _placeholders(v, language) if isinstance(v, str) else v for k, v in forms.items()}}
    if isinstance(value, str):
        text = _placeholders(value, language)
        return {"plural": {category: text for category in PLURAL_CATEGORIES[language.split("-")[0]]}}
    return value


def translations(language: str, problems: list[str] | None = None) -> dict[str, dict]:
    """{area: {key: entry}} in the format of Localization/<lang>/<area>.json."""
    problems = problems if problems is not None else []
    folder = LINES / language
    result: dict[str, dict] = {"comparisons": {}, "feats": {}}
    if language == "en" or not folder.is_dir():
        return result
    known = {row["id"] for row in comparison_rows()}
    # local-lines.json is the pre-filled base; every other file overrides it.
    for path in sorted(folder.glob("*.json"), key=lambda p: (p.name != "local-lines.json", p.name)):
        where = f"Content/lines/{language}/{path.name}"
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as problem:
            problems.append(f"{where}: {problem}")
            continue
        if path.name.startswith("feats"):
            result["feats"].update(data)
            continue
        for comparison_id, entry in data.items():
            if comparison_id.startswith("_"):
                continue
            if comparison_id not in known or not isinstance(entry, dict):
                problems.append(f"{where}: {comparison_id!r} is not a comparison id with an object")
                continue
            for field, value in entry.items():
                if field.startswith("_"):
                    continue
                if field == "detail":
                    result["comparisons"][f"cmp.{comparison_id}.detail"] = value
                elif field in FORMS and isinstance(value, dict) and set(value) <= set(VOICES):
                    for voice, text in value.items():
                        key = f"cmp.{comparison_id}.{field}.{voice}"
                        result["comparisons"][key] = _counted(text, language) if field in COUNTED else text
                else:
                    problems.append(f"{where}: {comparison_id}.{field} must be a form with 'you' and 'me', or 'detail'")
    return result


def complete_comparisons(language: str) -> list[str] | None:
    """Ids with every line translated, or None if a required row is missing (not shipped)."""
    done = translations(language)["comparisons"]
    if not done:
        return None
    complete = []
    for row in comparison_rows():
        if all(key in done for key in keys_for(row)):
            complete.append(row["id"])
        elif is_required(row, language):
            return None
    return complete


def write_line_languages(languages: list[str]) -> bool:
    """Writes the loader's list of languages with their own lines. True if the file changed."""
    table = {}
    for language in languages:
        if language.startswith("en"):
            continue
        ids = complete_comparisons(language)
        if ids is not None:
            table[language] = ids
    text = json.dumps(table, indent=1, sort_keys=True) + "\n"
    if LINE_LANGUAGES.is_file() and LINE_LANGUAGES.read_text(encoding="utf-8") == text:
        return False
    LINE_LANGUAGES.parent.mkdir(parents=True, exist_ok=True)
    LINE_LANGUAGES.write_text(text, encoding="utf-8")
    return True
