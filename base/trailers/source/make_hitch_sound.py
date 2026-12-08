"""Builds assets/sounds/hitch.wav: a coupler dropping onto a hitch ball, a short metal clank.
The server plays it a little higher for unhitching. Made here, with no recording.

    python source/make_hitch_sound.py

Plain Python, no libraries.
"""

import math
import random
import struct
import wave
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 22050
SECONDS = 0.45
LOUDNESS = 0.6  # peak, out of 1
# A struck steel part rings at a few unrelated pitches, each fading at its own speed.
RINGS = [(420.0, 1.0, 9.0), (1130.0, 0.6, 14.0), (2470.0, 0.35, 22.0), (3810.0, 0.2, 30.0)]

random.seed(7)
samples = []
for index in range(int(SECONDS * RATE)):
    t = index / RATE
    ring = sum(level * math.exp(-fade * t) * math.sin(2 * math.pi * hertz * t) for hertz, level, fade in RINGS)
    knock = random.uniform(-1, 1) * math.exp(-t * 90) * 1.2
    samples.append(math.tanh(ring * 0.7 + knock))
peak = max(abs(sample) for sample in samples)
SOUNDS.mkdir(parents=True, exist_ok=True)
with wave.open(str(SOUNDS / "hitch.wav"), "wb") as file:
    file.setnchannels(1)
    file.setsampwidth(2)
    file.setframerate(RATE)
    file.writeframes(b"".join(struct.pack("<h", int(sample / peak * LOUDNESS * 32767)) for sample in samples))
print("Wrote", SOUNDS / "hitch.wav")
