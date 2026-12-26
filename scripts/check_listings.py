#!/usr/bin/env python3
"""Check brief/data/store-listings.csv and STORE/ against the App Store rules we can test.

Exit code 1 on any failure. What it cannot test is printed at the end.
"""
import csv
import itertools
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOCALES = """en-US en-GB en-CA en-AU ja ko de fr-FR fr-CA it es-ES es-MX pt-BR pt-PT nl sv no da fi zh-Hant ar ca
zh-Hans hr cs el he hi hu id ms pl ro ru sk th tr uk vi bn gu kn ml mr or pa sl ta te ur""".split()
US_INDEXED = "es-MX zh-Hans zh-Hant ar fr-FR pt-BR ru vi ko".split()
PAIRS = [("en-US", "en-GB"), ("en-US", "en-CA"), ("en-US", "en-AU"), ("en-GB", "en-AU"),
         ("fr-FR", "fr-CA"), ("es-ES", "es-MX"), ("pt-PT", "pt-BR")]
KEPT_NAMES = {"hi": "Factum: कदम गिनें Step Counter", "pa": "Factum: ਕਦਮ ਗਿਣੋ Step Counter"}
# Scripts written without spaces, or with compounds: compared by shared character runs.
# (regex of a script, run length that counts as a repeated word)
RUNS = {"ja": [(r"[一-鿿]", 2), (r"[぀-ヿ]", 4)], "zh-Hans": [(r"[一-鿿]", 2)],
        "zh-Hant": [(r"[一-鿿]", 2)], "ko": [(r"[가-힣]", 2)], "th": [(r"[฀-๿]", 4)]}
NATIVE_SCRIPT = {"zh-Hans": r"[一-鿿]", "zh-Hant": r"[一-鿿]", "ar": r"[؀-ۿ]",
                 "ru": r"[Ѐ-ӿ]", "ko": r"[가-힣]"}
# "app", "free", category names (several languages), competitor and Apple trademarks.
BANNED_WORDS = """app apps free gratis gratuit gratuito grátis kostenlos ilmainen zadarmo zdarma darmowy
health fitness sport sports lifestyle santé salud saúde salute gesundheit gezondheid hälsa helse sundhed
terveys sağlık zdrowie zdraví zdravie zdravje zdravlje egészség kesehatan kesihatan υγεία здоровье
здоров'я спорт olahraga sukan deporte esporte strava fitbit garmin nike adidas runkeeper mapmyrun
stepsapp pacer komoot apple iphone wrapped""".split()
BANNED_SUBSTRINGS = ["健康", "运动健身", "健身", "フィットネス", "アプリ", "無料", "免费", "免費", "건강",
                     "무료", "앱", "피트니스", "स्वास्थ्य", "صحة", "رياضة", "ورزش", "สุขภาพ", "sức khỏe",
                     "מאמן כושר", "wrapped"]
ENGLISH_PLURALS = """walks runs steps stairs routes flights floors miles kilometres kilometers trackers
counters landmarks hikes trails pedometers widgets maps climbs feats marathons distances""".split()

errors = []


def fail(where, message):
    errors.append(f"{where}: {message}")


def norm(text):
    """Lower case; accents dropped for Latin and Greek letters only (vowel signs stay elsewhere)."""
    out, base = [], ""
    for ch in unicodedata.normalize("NFD", text.casefold()):
        if not unicodedata.combining(ch):
            base = ch
            out.append(ch)
        elif not (unicodedata.name(base, "").startswith(("LATIN", "GREEK"))):
            out.append(ch)
    return unicodedata.normalize("NFC", "".join(out))


def words(text):
    return [w for w in re.split(r"[\s,:&\-–—/()・、，。.+]+", norm(text)) if w]


def same_word(a, b):
    """Equal, or one is the other plus a short ending (run/running, Lauf/laufen)."""
    if a == b:
        return True
    short, long = sorted((a, b), key=len)
    extra = len(long) - len(short)
    if len(short) < 3 or not long.startswith(short):
        return False
    return extra <= 2 or long[len(short):] in ("ing", "ning", "ging", "ner", "ger")


def runs(text, locale):
    found = set()
    for script, size in RUNS[locale]:
        for part in re.findall(f"(?:{script})+", text):
            found |= {part[i:i + size] for i in range(len(part) - size + 1)}
    return found


def check_row(row):
    loc, name, subtitle, keywords = row[0], row[3], row[4], row[5]
    if not 2 <= len(name) <= 30:
        fail(loc, f"name is {len(name)} characters")
    if not 1 <= len(subtitle) <= 30:
        fail(loc, f"subtitle is {len(subtitle)} characters")
    size = len(keywords.encode("utf-8"))
    if size > 100 or len(keywords) > 100:
        fail(loc, f"keywords are {len(keywords)} characters, {size} bytes")
    for field in (name, subtitle, keywords):
        if field != unicodedata.normalize("NFC", field) or field != field.strip() or "  " in field:
            fail(loc, f"untidy spacing or not NFC: {field}")
    terms = keywords.split(",")
    for term in terms:
        if term != term.strip() or not term:
            fail(loc, f"space or empty entry around a comma: {term!r}")
        if len(term) <= 2:
            fail(loc, f"keyword must be longer than two characters: {term}")
    if re.search(r"[，、;#@]", keywords):
        fail(loc, "keywords must be separated by plain commas, without # or @")

    fields = [("name", words(name)), ("subtitle", words(subtitle))]
    fields += [(f"keyword {t}", words(t)) for t in terms]
    for (fa, wa), (fb, wb) in itertools.combinations(fields, 2):
        for a in wa:
            for b in wb:
                if same_word(a, b):
                    fail(loc, f"repeated word: {a} ({fa}) and {b} ({fb})")
    if loc in RUNS:
        parts = [name, subtitle] + terms
        for a, b in itertools.combinations(parts, 2):
            shared = runs(a, loc) & runs(b, loc)
            if shared:
                fail(loc, f"repeated characters {sorted(shared)} in {a!r} and {b!r}")

    everything = f"{name} {subtitle} {keywords}"
    banned = {norm(w) for w in BANNED_WORDS}
    for word in words(everything):
        if word in banned:
            fail(loc, f"banned word: {word}")
        if word in ENGLISH_PLURALS:
            fail(loc, f"English plural: {word}")
        # In an English listing any other final s is suspect too.
        if loc.startswith("en-") and word.endswith("s") and word not in ("gps", "fitness"):
            fail(loc, f"looks like a plural: {word}")
    for part in BANNED_SUBSTRINGS:
        if part in norm(everything) or part in everything.casefold():
            fail(loc, f"banned text: {part}")


def section(text, title):
    match = re.search(rf"^## {re.escape(title)}\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return match.group(1).strip() if match else None


def check_store_file(row):
    loc = row[0]
    path = ROOT / "STORE" / f"{loc}.md"
    if not path.exists():
        return fail(loc, "STORE file missing")
    text = path.read_text(encoding="utf-8")
    for title, value in (("Name", row[3]), ("Subtitle", row[4]), ("Keywords", row[5])):
        if section(text, title) != value:
            fail(loc, f"STORE {title} differs from the CSV")
    promo = section(text, "Promotional text") or ""
    if not 1 <= len(promo) <= 170:
        fail(loc, f"promotional text is {len(promo)} characters")
    description = section(text, "Description") or ""
    if not 1 <= len(description) <= 4000:
        fail(loc, f"description is {len(description)} characters")
    headlines = re.findall(r"^\d\. (.+)$", section(text, "Screenshot headlines") or "", re.M)
    if len(headlines) != 3:
        fail(loc, f"{len(headlines)} screenshot headlines")
    if not loc.startswith("en-") and "NEEDS NATIVE REVIEW" not in text:
        fail(loc, "not marked NEEDS NATIVE REVIEW")
    if "wrapped" in text.casefold():
        fail(loc, "uses a banned word")


def check_events_and_pages(rows):
    path = ROOT / "STORE" / "events-and-pages.md"
    if not path.exists():
        return fail("events", "STORE/events-and-pages.md missing")
    text = path.read_text(encoding="utf-8")
    events = [[c.strip() for c in line.strip("|").split("|")]
              for line in text.splitlines() if "factum://" in line and line.startswith("|")]
    if len(events) != 12:
        fail("events", f"{len(events)} events, expected 12")
    for _, name, short, long, link in events:
        for label, value, limit in (("name", name, 30), ("short", short, 50), ("long", long, 120)):
            if len(value) > limit:
                fail("events", f"{label} is {len(value)} characters: {value}")
        if link not in {f"factum://{d}" for d in ("today", "go", "recap", "collection")}:
            fail("events", f"unknown deep link {link}")
    pages = [line.split(":", 1)[1].strip().split(",")
             for line in text.splitlines() if line.startswith("- Keywords:")]
    if len(pages) != 3:
        fail("pages", f"{len(pages)} pages, expected 3")
    allowed = set(rows["en-US"][5].split(","))
    used = list(itertools.chain.from_iterable(pages))
    for word in used:
        if word not in allowed:
            fail("pages", f"not in the en-US keyword field: {word}")
    if len(used) != len(set(used)):
        fail("pages", "a keyword is on more than one page")
    for promo in re.findall(r"^- Promotional text: (.+)$", text, re.M):
        if len(promo) > 170:
            fail("pages", f"promotional text is {len(promo)} characters")


def main():
    with open(ROOT / "brief/data/store-listings.csv", encoding="utf-8-sig", newline="") as handle:
        table = list(csv.reader(handle))[1:]
    rows = {row[0]: row for row in table}
    if len(table) != 50 or sorted(rows) != sorted(LOCALES):
        fail("csv", f"{len(table)} rows; expected the 50 known locales")
    for row in table:
        check_row(row)
        check_store_file(row)
    for loc, name in KEPT_NAMES.items():
        if rows[loc][3] != name:
            fail(loc, "the chosen Hindi/Punjabi name was changed")
    for a, b in PAIRS:
        first, second = set(rows[a][5].split(",")), set(rows[b][5].split(","))
        overlap = len(first & second) / len(first | second)
        if rows[a][4] == rows[b][4] or overlap > 0.75:
            fail(b, f"too close to {a}: subtitle same or {overlap:.0%} of keywords shared")
    for loc in US_INDEXED:
        visible = f"{rows[loc][3]} {rows[loc][4]}"
        if loc in NATIVE_SCRIPT and not re.search(NATIVE_SCRIPT[loc], visible):
            fail(loc, "name and subtitle have no native script")
    check_events_and_pages(rows)

    for error in errors:
        print("FAIL", error)
    print(f"{len(table)} listings checked, {len(errors)} failures.")
    print("Keyword bytes (limit 100): " + " ".join(
        f"{loc}={len(rows[loc][5].encode())}" for loc in rows))
    print("""Not checked automatically:
- Word splitting for ja, zh-Hans, zh-Hant, ko and th: repeated character runs stand in for words.
- Inflections and compounds that change the stem or sit inside a longer word, in any language.
- Plurals outside English (several languages keep natural plural search words).
- Native wording of es-MX, fr-FR, pt-BR and vi name and subtitle (Latin script).
- Trademarks and category words beyond the lists in this script.
- How App Store Connect counts Indian, Thai and other combining characters.""")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
