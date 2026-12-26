#!/usr/bin/env python3
"""Small helpers for the build workflow.

  ci.py simulator [NAME]        print the UDID of an available iPhone simulator
  ci.py screenshots DIR         give exported test attachments readable names
  ci.py summary LOGDIR          GitHub annotations and a compact error summary
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path


def simulator(name: str) -> int:
    listing = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
    found = []
    for runtime, devices in listing["devices"].items():
        match = re.search(r"SimRuntime\.iOS-([\d-]+)$", runtime)
        if not match:
            continue
        version = tuple(int(part) for part in match.group(1).split("-"))
        for device in devices:
            if device["name"].startswith("iPhone"):
                found.append((device["name"] == name, version, device["name"], device["udid"]))
    if not found:
        print("no iPhone simulator available", file=sys.stderr)
        return 1
    exact, version, chosen, udid = max(found)
    print(f"using {chosen}, iOS {'.'.join(map(str, version))}", file=sys.stderr)
    print(udid)
    return 0


def screenshots(folder: str) -> int:
    root = Path(folder)
    manifest = root / "manifest.json"
    if not manifest.is_file():
        print("no attachment manifest")
        return 0
    for test in json.loads(manifest.read_text()):
        for item in test.get("attachments", []):
            source = root / item.get("exportedFileName", "")
            wanted = item.get("suggestedHumanReadableName")
            if source.is_file() and wanted:
                target = root / Path(wanted).name
                if not target.exists():
                    source.rename(target)
    return 0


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
    if command == "summary" and rest:
        sys.exit(summary(rest[0]))
    print(__doc__, file=sys.stderr)
    sys.exit(2)
