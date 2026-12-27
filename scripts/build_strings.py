#!/usr/bin/env python3
"""Merge Localization/<lang>/<area>.json into Xcode string catalogs.

Inputs
  Localization/en/<area>.json        English source. One file per feature area.
  Localization/<lang>/<area>.json    Translations, same file names and keys.

Special areas
  shortcuts.json    Siri phrases       -> App/Resources/AppShortcuts.xcstrings
  permissions.json  Info.plist texts   -> App|Watch/Resources/InfoPlist.xcstrings
  everything else                      -> Shared/Resources/Localizable.xcstrings

English entry
  "some.key": {"en": "...", "comment": "where it appears, what it means, placeholders, length, tone",
               "plural": {"arg": 1, "one": "%lld flight", "other": "%lld flights"}}   (plural optional)

  "selectorOnly": true inside "plural" means the number only picks the grammatical form and the
  words for it arrive in another placeholder, so any form may leave the number out:
  {"arg": 1, "selectorOnly": true, "one": "You ran it %2$@.", "other": "You ran it %2$@."}

Translation entry, any of
  "some.key": "..."
  Comparison lines may instead come from Content/lines/<lang>/ (see Content/lines/README.md).
  "some.key": {"value": "...", "source": "the English it was translated from"}
  "some.key": {"plural": {"one": "...", "few": "...", "many": "...", "other": "..."}}
  shortcuts only: "shortcut.today": ["phrase", "another phrase"]   (or {"value": [...]})

Rules
  * Placeholders must match English. With two or more, use positional ones (%1$@ %2$lld).
  * A language is written out only when every key is translated. Incomplete languages are left
    out so people get English. en-GB, en-CA and en-AU may be partial; gaps are filled from en.
  * A "source" that no longer matches the English counts as missing.
  * Broken placeholders, broken plurals or broken English are errors (exit status 1).

Usage
  python3 scripts/build_strings.py               validate and write the catalogs
  python3 scripts/build_strings.py --check       validate only
  python3 scripts/build_strings.py --require fr,de   also fail if these are not complete
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import content_lines  # noqa: E402  (comparison lines from Content/lines)

ROOT = Path(__file__).resolve().parent.parent

LANGUAGES = (
    "en en-GB en-CA en-AU fr fr-CA es es-MX pt-BR pt-PT zh-Hans zh-Hant ar bn ca cs da de el fi gu "
    "he hi hr hu id it ja kn ko ml mr ms nb nl or pa pl ro ru sk sl sv ta te th tr uk ur vi"
).split()
PARTIAL_OK = {"en-GB", "en-CA", "en-AU"}

# CLDR plural categories needed for whole numbers: (required, also allowed).
_OTHER = ({"other"}, set())
_ONE = ({"one", "other"}, {"zero"})
_ROMANCE = ({"one", "other"}, {"zero", "many"})
PLURALS = {
    **{code: _OTHER for code in "ja ko zh th vi id ms".split()},
    **{code: _ONE for code in "en de nl sv da nb fi el hu tr bn gu hi kn ml mr or pa ta te ur".split()},
    **{code: _ROMANCE for code in "fr es it pt ca".split()},
    "he": ({"one", "two", "other"}, {"zero", "many"}),
    "ar": ({"zero", "one", "two", "few", "many", "other"}, set()),
    "cs": ({"one", "few", "other"}, {"zero", "many"}),
    "sk": ({"one", "few", "other"}, {"zero", "many"}),
    "pl": ({"one", "few", "many", "other"}, {"zero"}),
    "ru": ({"one", "few", "many", "other"}, {"zero"}),
    "uk": ({"one", "few", "many", "other"}, {"zero"}),
    "hr": ({"one", "few", "other"}, {"zero"}),
    "ro": ({"one", "few", "other"}, {"zero"}),
    "sl": ({"one", "two", "few", "other"}, {"zero"}),
}
# Languages where "one" also covers numbers such as 0 or 21, so the number may not be dropped.
ONE_IS_NOT_ONLY_1 = set("ru uk hr sl fr pt bn gu hi kn mr pa".split())

SPECIFIER = re.compile(r"%%|%(?:(\d+)\$)?([-+ #0]*\d*(?:\.\d+)?)(lld|llu|ld|lu|d|u|f|@|s)")
APP_NAME = "${applicationName}"
# Keys inside "plural" that are not plural categories.
META = {"arg", "selectorOnly"}

SWIFT_ROOTS = ["App", "Shared", "Watch", "Widgets", "WatchWidgets", "FactumKit/Sources"]
KEY_USE = re.compile(
    r"(?:L10n\.string|TextKey|\bText|LocalizedStringResource\s*=|IntentDialog|shortTitle:)"
    r"\s*\(?\s*\"([a-z][A-Za-z0-9_]*(?:\.[A-Za-z0-9_]+)+)\""
)


class Report:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []

    def error(self, message: str) -> None:
        self.errors.append(message)

    def warn(self, message: str) -> None:
        self.warnings.append(message)


def load_json(path: Path, report: Report) -> dict:
    def reject_duplicates(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                report.error(f"{path.relative_to(ROOT)}: duplicate key {key!r}")
            result[key] = value
        return result

    try:
        data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=reject_duplicates)
    except (OSError, ValueError) as problem:
        report.error(f"{path.relative_to(ROOT)}: {problem}")
        return {}
    if not isinstance(data, dict):
        report.error(f"{path.relative_to(ROOT)}: top level must be an object")
        return {}
    return data


def signature(text: str) -> dict[int, str] | str:
    """{argument position: type}, or a description of what is wrong."""
    found = [m for m in SPECIFIER.finditer(text) if m.group(0) != "%%"]
    positional = [m for m in found if m.group(1)]
    if positional and len(positional) != len(found):
        return "mixes positional and plain placeholders"
    if len(found) > 1 and not positional:
        return "has several placeholders, so they must be positional (%1$@, %2$lld)"
    result: dict[int, str] = {}
    for index, match in enumerate(found, start=1):
        position = int(match.group(1) or index)
        kind = match.group(2) + match.group(3)
        if result.setdefault(position, kind) != kind:
            return f"uses argument {position} with two types"
    return result


def check_text(where: str, text: object, expected: dict[int, str], report: Report, optional: int | None = None) -> bool:
    if not isinstance(text, str) or not text.strip():
        report.error(f"{where}: empty or not a string")
        return False
    if "{n}" in text:
        report.error(f"{where}: still contains {{n}}; use a printf placeholder")
        return False
    got = signature(text)
    if isinstance(got, str):
        report.error(f"{where}: {got}")
        return False
    if got != expected:
        trimmed = {k: v for k, v in expected.items() if k != optional}
        if optional is None or got != trimmed:
            report.error(f"{where}: placeholders {got} do not match English {expected}")
            return False
    return True


def check_plural(
    where: str, plural: object, language: str, expected: dict[int, str], argument: int, report: Report,
    selector_only: bool = False,
) -> bool:
    if not isinstance(plural, dict):
        report.error(f"{where}: plural must be an object")
        return False
    base = language.split("-")[0]
    required, allowed = PLURALS[base]
    categories = set(plural) - META
    ok = True
    if missing := required - categories:
        report.error(f"{where}: missing plural categories {sorted(missing)}")
        ok = False
    if extra := categories - required - allowed:
        report.error(f"{where}: plural categories {sorted(extra)} are not used in {language}")
        ok = False
    for category in categories:
        may_drop = selector_only or category in {"zero", "two"} or (category == "one" and base not in ONE_IS_NOT_ONLY_1)
        ok &= check_text(f"{where} [{category}]", plural[category], expected, report, argument if may_drop else None)
    return ok


def load_source(report: Report) -> dict[str, dict]:
    """{area: {key: entry}} with entry['signature'] added."""
    areas: dict[str, dict] = {}
    seen: dict[str, str] = {}
    for path in sorted((ROOT / "Localization" / "en").glob("*.json")):
        area = path.stem
        entries = load_json(path, report)
        for key, entry in entries.items():
            where = f"en/{area}.json {key}"
            if key in seen:
                report.error(f"{where}: key already defined in {seen[key]}.json")
            seen[key] = area
            if not isinstance(entry, dict) or not str(entry.get("comment", "")).strip():
                report.error(f"{where}: needs an object with 'en' and a non empty 'comment'")
                entry = entries[key] = {"en": str(entry), "comment": ""}
            if area == "shortcuts":
                phrases = entry.get("en")
                if not isinstance(phrases, list) or not phrases:
                    report.error(f"{where}: 'en' must be a list of phrases")
                    continue
                for phrase in phrases:
                    if phrase.count(APP_NAME) != 1:
                        report.error(f"{where}: every phrase needs {APP_NAME} exactly once")
                continue
            english = entry.get("en")
            plural = entry.get("plural")
            if plural is not None:
                argument = plural.get("arg", 1)
                selector_only = bool(plural.get("selectorOnly"))
                expected = signature(plural.get("other", ""))
                if selector_only and not isinstance(expected, str):
                    expected.setdefault(argument, "lld")
                if isinstance(expected, str) or expected.get(argument) not in {"lld", "ld", "d"}:
                    report.error(f"{where}: plural 'other' needs a %lld at argument {argument}")
                    expected = {}
                entry["signature"] = expected
                entry["argument"] = argument
                entry["selector_only"] = selector_only
                check_plural(where, plural, "en", expected, argument, report, selector_only)
                if english is not None:
                    check_text(where, english, expected, report, argument if selector_only else None)
            else:
                expected = signature(english or "")
                if isinstance(expected, str):
                    report.error(f"{where}: {expected}")
                    expected = {}
                entry["signature"] = expected
                check_text(where, english, expected, report)
        areas[area] = entries
    return areas


def load_translation(language: str, source: dict[str, dict], report: Report) -> tuple[dict, list[str]]:
    """({area: {key: value}}, keys that are missing or stale). value is str, list or plural dict."""
    result: dict[str, dict] = {}
    missing: list[str] = []
    folder = ROOT / "Localization" / language
    for path in sorted(folder.glob("*.json")) if folder.is_dir() else []:
        if path.stem not in source:
            report.warn(f"{language}/{path.name}: there is no English area with this name")
    problems: list[str] = []
    overlay = content_lines.translations(language, problems)
    for problem in problems:
        report.error(problem)
    # Comparison rows this language does not need. The app never deals an untranslated one.
    optional = content_lines.optional_keys(language)
    for area, entries in source.items():
        path = folder / f"{area}.json"
        translations = load_json(path, report) if path.is_file() else {}
        translations.update(overlay.get(area, {}))
        for key in translations.keys() - entries.keys():
            report.warn(f"{language}/{area}.json: {key} is not an English key any more")
        result[area] = {}
        for key, english in entries.items():
            where = f"{language}/{area}.json {key}"
            if key not in translations:
                if key not in optional:
                    missing.append(key)
                continue
            item = translations[key]
            value, plural, origin = item, None, None
            if isinstance(item, dict):
                value, plural, origin = item.get("value"), item.get("plural"), item.get("source")
            reference = english.get("en")
            if origin is not None and origin != reference:
                missing.append(key)
                continue
            if area == "shortcuts":
                if not isinstance(value, list) or not value or any(
                    not isinstance(p, str) or p.count(APP_NAME) != 1 for p in value
                ):
                    report.error(f"{where}: needs a list of phrases, each with {APP_NAME} exactly once")
                    missing.append(key)
                    continue
            elif "plural" in english:
                if plural is None or not check_plural(
                    where, plural, language, english["signature"], english["argument"], report, english["selector_only"]
                ):
                    if plural is None:
                        report.error(f"{where}: English is plural, so the translation needs 'plural'")
                    missing.append(key)
                    continue
                value = plural
            else:
                if not check_text(where, value, english["signature"], report):
                    missing.append(key)
                    continue
            result[area][key] = value
    return result, missing


def unit(value: str) -> dict:
    return {"stringUnit": {"state": "translated", "value": value}}


def plural_localization(forms: dict[str, str], argument: int, expected: dict[int, str]) -> dict:
    cases = {k: v for k, v in forms.items() if k not in META}
    # xcstringstool rejects a plain plural variation whose text leaves the number out, so those
    # ("flight" under a number drawn separately) need a substitution too.
    if len(expected) <= 1 and all(SPECIFIER.search(v) for v in cases.values()):
        return {"variations": {"plural": {k: unit(v) for k, v in sorted(cases.items())}}}
    # Several arguments: the plural goes into a substitution and refers to its own number as %arg.
    own = re.compile(rf"%(?:{argument}\$)?(?:lld|ld|d)")
    return {
        "stringUnit": {"state": "translated", "value": "%#@count@"},
        "substitutions": {
            "count": {
                "argNum": argument,
                "formatSpecifier": "lld",
                "variations": {"plural": {k: unit(own.sub("%arg", v)) for k, v in sorted(cases.items())}},
            }
        },
    }


def catalog(strings: dict) -> str:
    data = {"sourceLanguage": "en", "strings": dict(sorted(strings.items())), "version": "1.0"}
    # No indentation: with every language the pretty-printed catalog is near GitHub's 100 MB limit.
    return json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"


def english_value(area: str, entry: dict):
    if "plural" in entry:
        return entry["plural"]
    return entry["en"]


def build(source: dict, translations: dict[str, dict]) -> dict[str, str]:
    localizable: dict = {}
    shortcuts: dict = {}
    info: dict = {}
    for area, entries in source.items():
        for key, entry in entries.items():
            values = {"en": english_value(area, entry)}
            for language, translated in translations.items():
                values[language] = translated[area].get(key, values["en"])
            if area == "shortcuts":
                shortcuts[entry["en"][0]] = {
                    "comment": entry["comment"],
                    "localizations": {
                        lang: {"stringSet": {"state": "translated", "values": v}} for lang, v in sorted(values.items())
                    },
                }
                continue
            localizations = {
                lang: plural_localization(v, entry["argument"], entry["signature"]) if isinstance(v, dict) else unit(v)
                for lang, v in sorted(values.items())
            }
            target = info if area == "permissions" else localizable
            target[key] = {"comment": entry["comment"], "extractionState": "manual", "localizations": localizations}
    outputs = {"Shared/Resources/Localizable.xcstrings": catalog(localizable)}
    if shortcuts:
        outputs["App/Resources/AppShortcuts.xcstrings"] = catalog(shortcuts)
    if info:
        outputs["App/Resources/InfoPlist.xcstrings"] = catalog(info)
        outputs["Watch/Resources/InfoPlist.xcstrings"] = catalog(info)
    return outputs


def check_code(source: dict, report: Report) -> None:
    """Keys used in Swift must exist, and the two places that repeat English must agree."""
    keys = {k for area, entries in source.items() if area not in {"permissions", "shortcuts"} for k in entries}
    for root in SWIFT_ROOTS:
        for path in sorted((ROOT / root).rglob("*.swift")):
            lines = path.read_text(encoding="utf-8").splitlines()
            code = "\n".join(line for line in lines if not line.lstrip().startswith("//"))
            for match in KEY_USE.finditer(code):
                if match.group(1) not in keys:
                    report.error(f"{path.relative_to(ROOT)}: string key {match.group(1)!r} is not in Localization/en")
    project = ROOT / "project.yml"
    if project.is_file():
        text = project.read_text(encoding="utf-8")
        for key, entry in source.get("permissions", {}).items():
            if key.endswith("UsageDescription") and entry["en"] not in text:
                report.error(f"project.yml: the English text for {key} differs from en/permissions.json")
    provider = ROOT / "App" / "Intents" / "FactumShortcuts.swift"
    if provider.is_file():
        swift = provider.read_text(encoding="utf-8")
        for key, entry in source.get("shortcuts", {}).items():
            for phrase in entry.get("en", []):
                if f'"{phrase.replace(APP_NAME, chr(92) + "(.applicationName)")}"' not in swift:
                    report.error(f"FactumShortcuts.swift: missing phrase for {key}: {phrase!r}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="validate only, write nothing")
    parser.add_argument("--require", default="", help="comma separated languages that must be complete")
    parser.add_argument("--verbose", action="store_true", help="list missing keys per language")
    arguments = parser.parse_args()

    report = Report()
    source = load_source(report)
    if not source:
        report.error("Localization/en has no JSON files")
    total = sum(len(entries) for entries in source.values())

    folder = ROOT / "Localization"
    for path in sorted(folder.iterdir()) if folder.is_dir() else []:
        if path.is_dir() and path.name not in LANGUAGES:
            report.error(f"Localization/{path.name}: not one of the supported language codes")

    included: dict[str, dict] = {}
    skipped: dict[str, list[str]] = {}
    if not report.errors:
        for language in LANGUAGES[1:]:
            translated, missing = load_translation(language, source, report)
            if language in PARTIAL_OK or not missing:
                included[language] = translated
            else:
                skipped[language] = missing
        check_code(source, report)

    for language in filter(None, arguments.require.split(",")):
        if language != "en" and language not in included:
            report.error(f"required language {language} is not complete")

    for message in report.warnings:
        print(f"warning: {message}")
    for message in report.errors:
        print(f"error: {message}", file=sys.stderr)

    print(f"{total} English keys. Included: {', '.join(['en', *included])}")
    needed = {k: total - len(content_lines.optional_keys(k)) for k in skipped}
    started = {k: v for k, v in skipped.items() if len(v) < needed[k]}
    for language, missing in started.items():
        print(f"left out {language}: {needed[language] - len(missing)} of {needed[language]} needed keys done")
        if arguments.verbose:
            print("  missing: " + ", ".join(missing))
    if len(skipped) > len(started):
        print(f"not started: {', '.join(k for k in skipped if k not in started)}")

    if report.errors:
        print(f"{len(report.errors)} error(s); no catalogs written", file=sys.stderr)
        return 1
    if not arguments.check:
        for relative, content in build(source, included).items():
            target = ROOT / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(content, encoding="utf-8")
            print(f"wrote {relative}")
        if content_lines.write_line_languages(list(LANGUAGES)):
            print(f"wrote {content_lines.LINE_LANGUAGES.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
