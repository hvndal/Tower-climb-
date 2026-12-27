#!/usr/bin/env python3
"""Small helpers for the build workflow.

  ci.py simulator [large|small|watch|NAME]
                                print the UDID of a simulator, creating it if needed
  ci.py screenshots DIR         give exported test attachments readable names
  ci.py results BUNDLE DIR      export a result bundle's attachments and name them
  ci.py watch PRODUCTS OUTDIR   install the built watch app on a simulator and screenshot it
  ci.py words                   fail on words the app must never show
  ci.py summary LOGDIR          GitHub annotations and a compact error summary
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path


# First choice first. "small" is the smallest screen the newest iOS still runs on.
PREFERRED = {
    "large": ("iOS", ["iPhone 17 Pro Max", "iPhone 18 Pro Max", "iPhone 16 Pro Max"]),
    "small": ("iOS", ["iPhone SE (3rd generation)", "iPhone 13 mini", "iPhone 12 mini", "iPhone 16e", "iPhone 17e"]),
    "watch": ("watchOS", ["Apple Watch Series 11 (46mm)", "Apple Watch Series 10 (46mm)"]),
}


def simctl(*arguments: str) -> str:
    return subprocess.check_output(["xcrun", "simctl", *arguments], text=True)


def version_of(runtime_id: str, platform: str) -> tuple[int, ...] | None:
    match = re.search(rf"SimRuntime\.{platform}-([\d-]+)$", runtime_id)
    return tuple(int(part) for part in match.group(1).split("-")) if match else None


def find_simulator(wanted: str) -> str | None:
    """The UDID of a device for a size class or an exact name, on the newest runtime."""
    platform, names = PREFERRED.get(wanted, ("iOS", [wanted]))
    family = "iPhone" if platform == "iOS" else "Apple Watch"

    devices = json.loads(simctl("list", "-j", "devices", "available"))["devices"]
    existing = [
        (version, device["name"], device["udid"])
        for runtime, listed in devices.items()
        if (version := version_of(runtime, platform))
        for device in listed
        if device["name"].startswith(family)
    ]
    runtimes = [
        (version, runtime)
        for runtime in json.loads(simctl("list", "-j", "runtimes"))["runtimes"]
        if runtime.get("isAvailable", True) and (version := version_of(runtime["identifier"], platform))
    ]
    newest, runtime = max(runtimes, key=lambda item: item[0], default=((), None))

    for name in names:
        for version, device, udid in existing:
            if device == name and version == newest:
                print(f"using {name}, {platform} {'.'.join(map(str, version))}", file=sys.stderr)
                return udid
        for kind in (runtime or {}).get("supportedDeviceTypes", []):
            if kind["name"] == name:
                udid = simctl("create", name, kind["identifier"], runtime["identifier"]).strip()
                print(f"created {name}, {platform} {runtime.get('version')}", file=sys.stderr)
                return udid

    if not existing:
        return None
    version, device, udid = max(existing)
    print(f"::warning::no {wanted} simulator, using {device}", file=sys.stderr)
    return udid


def simulator(wanted: str) -> int:
    udid = find_simulator(wanted)
    if not udid:
        print(f"no simulator available for {wanted}", file=sys.stderr)
        return 1
    print(udid)
    return 0


# "en-default-08-today_0_1B2C...-....png" as xcresulttool names it.
ATTACHMENT_SUFFIX = re.compile(r"_\d+_[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}(?=\.\w+$|$)")


UNSAFE = re.compile(r'["<>:|*?\\\r\n]')


def screenshots(folder: str) -> int:
    root = Path(folder)
    manifest = root / "manifest.json"
    if not manifest.is_file():
        print("no attachment manifest")
        return 0
    count = 0
    for test in json.loads(manifest.read_text()):
        for item in test.get("attachments", []):
            source = root / item.get("exportedFileName", "")
            wanted = item.get("suggestedHumanReadableName")
            if not (source.is_file() and wanted):
                continue
            # upload-artifact refuses a whole folder over one name with any of these in it.
            target = root / UNSAFE.sub("-", ATTACHMENT_SUFFIX.sub("", Path(wanted).name))
            number = 2
            while target.exists():
                target = target.with_name(f"{target.stem}-{number}{target.suffix}")
                number += 1
            source.rename(target)
            count += 1
    print(f"{count} attachments in {folder}")
    return 0


def results(bundle: str, folder: str) -> int:
    if not Path(bundle).is_dir():
        print(f"no result bundle at {bundle}")
        return 0
    subprocess.check_call(
        ["xcrun", "xcresulttool", "export", "attachments", "--path", bundle, "--output-path", folder])
    return screenshots(folder)


def watch(products: str, output: str) -> int:
    """The watch app has no UI tests, so it is launched in demo mode and photographed."""
    apps = sorted(Path(products).glob("*-watchsimulator/FactumWatch.app"))
    if not apps:
        print(f"no FactumWatch.app under {products}", file=sys.stderr)
        return 1
    udid = find_simulator("watch")
    if not udid:
        print("no watch simulator", file=sys.stderr)
        return 1
    folder = Path(output)
    folder.mkdir(parents=True, exist_ok=True)
    simctl("bootstatus", udid, "-b")
    simctl("install", udid, str(apps[0]))
    simctl("launch", udid, "tech.mander.factum.watchkitapp", "-factum.demo", "-factum.skipOnboarding")
    # The first launch is slow and the reveal takes a few seconds.
    for name, delay in (("watch-first", 6), ("watch-rest", 14)):
        time.sleep(delay)
        simctl("io", udid, "screenshot", str(folder / f"{name}.png"))
    return 0


# "Wrapped" is someone else's trademark. "You did a Colosseum." is the retired headline: the
# pattern wants a capital after the article, so "You did a canal boat's climb" stays allowed.
BANNED = (re.compile(r"\bWrapped\b"), re.compile(r"\bYou did an? [A-Z]"))
NOT_SHOWN = {"comment", "note", "_comment", "source"}


def shown_texts(value, path=""):
    """Every string a JSON file can put on screen."""
    if isinstance(value, str):
        yield path, value
    elif isinstance(value, dict):
        for key, child in value.items():
            if key not in NOT_SHOWN:
                yield from shown_texts(child, f"{path}.{key}" if path else key)
    elif isinstance(value, list):
        for index, child in enumerate(value):
            yield from shown_texts(child, f"{path}[{index}]")


def words() -> int:
    root = Path(__file__).resolve().parent.parent
    files = [
        *root.glob("Localization/*/*.json"),
        *root.glob("Content/lines/*/*.json"),
        *root.glob("FactumKit/Sources/FactumContent/Resources/*.json"),
    ]
    bad = 0
    for file in sorted(files):
        for path, text in shown_texts(json.loads(file.read_text(encoding="utf-8"))):
            if any(pattern.search(text) for pattern in BANNED):
                bad += 1
                print(f"::error file={file.relative_to(root)}::banned words at {path}: {escape(text)}")
    print(f"checked {len(files)} files for banned words, {bad} found")
    return 1 if bad else 0


COMPILER = re.compile(r"^(?P<file>[^\s:][^:]*):(?P<line>\d+):(?:(?P<col>\d+):)? (?:fatal )?(?P<severity>error|warning): (?P<message>.*)$")
SWIFT_TESTING = re.compile(r"(?:✘|recorded an issue).*?(?: at (?P<file>[^\s:]+\.swift):(?P<line>\d+):(?P<col>\d+)): (?P<message>.*)$")
GENERIC = re.compile(r"(?:^|: |\s)(?P<severity>error|warning): (?P<message>.+)$")
FAILED = re.compile(r"^\*\* (?:BUILD|TEST) FAILED \*\*|^Testing failed:|^Failing tests:")


def escape(text: str) -> str:
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def parse(line: str):
    """(severity, file, line, column, message) or None."""
    if match := COMPILER.match(line):
        return match["severity"], match["file"], match["line"], match["col"], match["message"]
    if match := SWIFT_TESTING.search(line):
        return "error", match["file"], match["line"], match["col"], match["message"]
    if match := GENERIC.search(line):
        return match["severity"], None, None, None, match["message"]
    return None


def summary(folder: str) -> int:
    workspace = os.environ.get("GITHUB_WORKSPACE", str(Path.cwd()))
    found: dict[tuple, str] = {}
    failed_logs = []
    for log in sorted(Path(folder).glob("*.log")):
        for line in log.read_text(errors="replace").splitlines():
            if FAILED.search(line):
                failed_logs.append(log.stem)
            if item := parse(line.strip()):
                severity, file, number, column, message = item
                if file:
                    file = file.removeprefix(workspace + "/")
                found.setdefault((severity, file, number, column, message), log.stem)

    errors = [(key, log) for key, log in found.items() if key[0] == "error"]
    warnings = [(key, log) for key, log in found.items() if key[0] == "warning"]

    for (_, file, number, column, message), log in errors[:30]:
        where = ""
        if file and not file.startswith("/"):
            where = f" file={file},line={number}" + (f",col={column}" if column else "")
        print(f"::error{where}::{escape(f'[{log}] {message}')}")

    def show(title, items, limit):
        print(f"\n===== {title}: {len(items)} =====")
        for (_, file, number, _, message), log in items[:limit]:
            place = f"{file}:{number}: " if file else ""
            print(f"[{log}] {place}{message}")
        if len(items) > limit:
            print(f"... and {len(items) - limit} more, see the logs artifact")

    show("WARNINGS", warnings, 40)
    show("ERRORS", errors, 60)
    if failed_logs:
        print("failed: " + ", ".join(sorted(set(failed_logs))))
    return 0


if __name__ == "__main__":
    command, rest = (sys.argv[1] if len(sys.argv) > 1 else ""), sys.argv[2:]
    if command == "simulator":
        sys.exit(simulator(rest[0] if rest else "iPhone 17"))
    if command == "screenshots" and rest:
        sys.exit(screenshots(rest[0]))
    if command == "results" and len(rest) == 2:
        sys.exit(results(*rest))
    if command == "watch" and len(rest) == 2:
        sys.exit(watch(rest[0], rest[1]))
    if command == "words":
        sys.exit(words())
    if command == "summary" and rest:
        sys.exit(summary(rest[0]))
    print(__doc__, file=sys.stderr)
    sys.exit(2)
