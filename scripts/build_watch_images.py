#!/usr/bin/env python3
"""Pre-render the Watch photos: watchOS has no Metal, so the film grade is baked in.

    python3 scripts/build_watch_images.py          write Watch/Photos/watch-<file>
    python3 scripts/build_watch_images.py --check  fail if a photo has no watch copy

Reads photos.json and Shared/Photos. The grade constants are read from
FactumDesign/Effects/FilmGrade.swift, so there is one grade. Needs Pillow (only to write).
The output is committed: CI and Xcode do not run this script. Run it again when a photo changes.
"""

from __future__ import annotations

import io
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "FactumKit/Sources/FactumContent/Resources/photos.json"
FILM_GRADE = ROOT / "FactumKit/Sources/FactumDesign/Effects/FilmGrade.swift"
SOURCE = ROOT / "Shared/Photos"
OUTPUT = ROOT / "Watch/Photos"
# The largest Watch screen in pixels (49 mm). Photos keep their shape, so focal points and
# landmark drawings stay where photos.json says they are.
SCREEN = (422, 514)
JPEG_QUALITY = 72


def grade_constants() -> dict[str, float]:
    text = FILM_GRADE.read_text(encoding="utf-8")
    values = {}
    for name in ("saturation", "highlightKnee", "highlightSlope", "contrast"):
        match = re.search(rf"static let {name} = (-?[\d.]+)", text)
        if not match:
            sys.exit(f"FilmGrade.swift: no constant {name}")
        values[name] = float(match.group(1))
    tint = re.search(r"shadowTint = \(red: (-?[\d.]+), green: (-?[\d.]+), blue: (-?[\d.]+)\)", text)
    if not tint:
        sys.exit("FilmGrade.swift: no shadowTint")
    values["tintRed"], values["tintGreen"], values["tintBlue"] = map(float, tint.groups())
    return values


def grade_function(constants: dict[str, float]):
    """The same sums as `FilmGrade.apply`."""

    def smoothstep(edge0: float, edge1: float, x: float) -> float:
        t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
        return t * t * (3 - 2 * t)

    def apply(red: float, green: float, blue: float):
        luma = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        shadow = 1 - smoothstep(0.0, 0.6, luma)
        tints = (constants["tintRed"], constants["tintGreen"], constants["tintBlue"])
        result = []
        for channel, tint in zip((red, green, blue), tints):
            value = luma + (channel - luma) * constants["saturation"]
            value = (value - 0.45) * constants["contrast"] + 0.45
            value += tint * shadow
            knee = constants["highlightKnee"]
            if value > knee:
                value = knee + (value - knee) * constants["highlightSlope"]
            result.append(min(max(value, 0.0), 1.0))
        return tuple(result)

    return apply


def photos() -> list[dict]:
    return json.loads(MANIFEST.read_text(encoding="utf-8"))["photos"]


def main() -> int:
    if "--check" in sys.argv[1:]:
        missing = [p["file"] for p in photos() if not (OUTPUT / f"watch-{p['file']}").is_file()]
        for name in missing:
            print(f"Watch/Photos/watch-{name} is missing: run scripts/build_watch_images.py", file=sys.stderr)
        return 1 if missing else 0

    from PIL import Image, ImageCms, ImageFilter

    lut = ImageFilter.Color3DLUT.generate(33, grade_function(grade_constants()))
    OUTPUT.mkdir(parents=True, exist_ok=True)
    total = 0
    for photo in photos():
        image = Image.open(SOURCE / photo["file"])
        profile = image.info.get("icc_profile")
        alpha = image.convert("RGBA").getchannel("A") if photo.get("isCutout") else None
        image = image.convert("RGB")
        if profile:
            image = ImageCms.profileToProfile(
                image, ImageCms.ImageCmsProfile(io.BytesIO(profile)), ImageCms.createProfile("sRGB")
            )
        width, height = image.size
        if alpha is None:
            scale = min(1.0, max(SCREEN[0] / width, SCREEN[1] / height))
        else:
            scale = min(1.0, SCREEN[0] / width)  # Shown whole, not filled.
        size = (round(width * scale), round(height * scale))
        image = image.resize(size, Image.Resampling.LANCZOS).filter(lut)
        target = OUTPUT / f"watch-{photo['file']}"
        # A fresh save carries no EXIF, so no camera or location data.
        clean = Image.new("RGB", size)
        clean.paste(image)
        if alpha is None:
            clean.save(target, "JPEG", quality=JPEG_QUALITY, optimize=True)
        else:
            clean.putalpha(alpha.resize(size, Image.Resampling.LANCZOS))
            clean.save(target, "PNG", optimize=True)
        total += target.stat().st_size
        print(f"{target.relative_to(ROOT)}  {size[0]}x{size[1]}  {target.stat().st_size // 1024} KB")
    print(f"total {total // 1024} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
