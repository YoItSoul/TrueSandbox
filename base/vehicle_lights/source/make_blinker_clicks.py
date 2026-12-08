"""Builds the blinker's clicks, assets/sounds/blinker_tick.wav and blinker_tock.wav: the relay
behind a dashboard that clicks once as the blinker comes on and again, a little lower, as it
goes off.

Each click is made from noise, with no recording: a few milliseconds of bright noise that dies
away fast, rung through a short, damped tone, like a small plastic relay.

    python make_blinker_clicks.py

Plain Python, no libraries.
"""

import math
import random
import struct
import wave
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 44100
SECONDS = 0.06
LOUDNESS = 0.5  # peak, out of 1
CLICKS = {"blinker_tick": 2400.0, "blinker_tock": 1700.0}  # the relay's ring, in hertz


def click(ring: float, seed: int) -> list[float]:
    random.seed(seed)
    samples = []
    low = 0.0
    for index in range(int(SECONDS * RATE)):
        t = index / RATE
        noise = random.uniform(-1.0, 1.0)
        low += 0.3 * (noise - low)
        snap = (noise - low) * math.exp(-t / 0.002)
        tone = math.sin(2 * math.pi * ring * t) * math.exp(-t / 0.008)
        samples.append(0.6 * snap + 0.4 * tone)
    peak = max(abs(sample) for sample in samples)
    return [sample / peak * LOUDNESS for sample in samples]


def save(name: str, samples: list[float]) -> None:
    SOUNDS.mkdir(parents=True, exist_ok=True)
    with wave.open(str(SOUNDS / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(sample * 32767)) for sample in samples))


for seed, (name, ring) in enumerate(CLICKS.items()):
    save(name, click(ring, seed))
    print("Wrote", SOUNDS / (name + ".wav"))
