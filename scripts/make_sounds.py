#!/usr/bin/env python3
"""Writes the app's short sounds. They are synthesised here, so there is nothing to license."""
import math, struct, wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "FactumKit/Sources/FactumDesign/Resources"

def tone(freq, seconds, volume=0.5, attack=0.006, decay=5.0, glide=1.0):
    phase, out = 0.0, []
    total = int(RATE * seconds)
    for i in range(total):
        t = i / RATE
        phase += 2 * math.pi * freq * (1 + (glide - 1) * i / total) / RATE
        env = min(1, t / attack) * math.exp(-decay * t / seconds) * min(1, (total - i) / 200)
        out.append(volume * env * (math.sin(phase) + 0.25 * math.sin(2 * phase) + 0.08 * math.sin(3 * phase)) / 1.33)
    return out

def mix(*parts):
    """(start seconds, samples) pairs."""
    size = max(int(at * RATE) + len(s) for at, s in parts)
    out = [0.0] * size
    for at, samples in parts:
        for i, v in enumerate(samples):
            out[int(at * RATE) + i] += v
    return out

SOUNDS = {
    "start": mix((0, tone(523.25, 0.12)), (0.09, tone(783.99, 0.28))),
    "soon": mix((0, tone(880, 0.10, 0.4)), (0.14, tone(880, 0.10, 0.4))),
    "hit": mix((0, tone(659.25, 0.35)), (0.08, tone(987.77, 0.45)), (0.16, tone(1318.5, 0.6, 0.45))),
    "finish": mix((0, tone(523.25, 0.3)), (0.13, tone(659.25, 0.3)), (0.26, tone(783.99, 0.3)), (0.39, tone(1046.5, 0.8))),
    "reveal": mix((0, tone(196, 0.5, 0.55, 0.01, 4, 0.9)), (0.04, tone(1174.7, 0.55, 0.22))),
}

if __name__ == "__main__":
    for name, samples in SOUNDS.items():
        with wave.open(str(OUT / f"factum-{name}.wav"), "wb") as f:
            f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
            f.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in samples))
